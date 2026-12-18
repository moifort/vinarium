import { gunzipSync, gzipSync } from 'node:zlib'
import { groupBy, keyBy, sortBy } from 'lodash-es'
import {
  readyToDrink as isReadyToDrink,
  labelFamily,
  sameWineKey,
  urgentToDrink,
  wineDetails,
} from '~/domain/beverage/business-rules'
import { BeverageQuery } from '~/domain/beverage/query'
import type { Beverage, BeverageId } from '~/domain/beverage/types'
import { CellarQuery } from '~/domain/cellar/query'
import type { Cellar, PlacedBottleWithWine } from '~/domain/cellar/types'
import { DashboardCommand } from '~/domain/dashboard/command'
import * as repository from '~/domain/dashboard/infrastructure/repository'
import { HouseholdQuery } from '~/domain/household/query'
import { JournalQuery } from '~/domain/journal/query'
import type { UserId, Year } from '~/domain/shared/types'
import { TastingQuery } from '~/domain/tasting/query'
import type { TastingNote } from '~/domain/tasting/types'
import type {
  CellarStatistics,
  DashboardView,
  FavoriteWine,
  LastBottle,
  ReadyToDrinkWine,
} from './types'

// Dashboard sections are a glanceable preview, not a full list — cap each one.
const DASHBOARD_SECTION_LIMIT = 5
// Firestore caps a document at 1 MiB; skip persisting an oversized projection.
const MAX_PROJECTION_BYTES = 900_000
// Raised whenever DashboardView gains a field, so cached projections rebuild.
export const DASHBOARD_PROJECTION_SHAPE = 3
const ISO_DATE = /^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(?:\.\d+)?Z$/

const pack = (view: DashboardView): string =>
  gzipSync(Buffer.from(JSON.stringify(view), 'utf8')).toString('base64')

const unpack = (payload: string): DashboardView =>
  JSON.parse(gunzipSync(Buffer.from(payload, 'base64')).toString('utf8'), (_key, value) =>
    typeof value === 'string' && ISO_DATE.test(value) ? new Date(value) : value,
  ) as DashboardView

// Keep empty cellars selectable. Placements already carry their effective cellar
// and beverage, including bottles owned by other members of the household.
const cellarStatistics = (
  cellars: Cellar[],
  bottles: PlacedBottleWithWine[],
): CellarStatistics[] => {
  const placed = groupBy(bottles, (bottle) => bottle.cellarId)
  return cellars.map(({ id }) => {
    const contents = placed[id] ?? []
    const counts = { red: 0, white: 0, rose: 0, sparkling: 0, unclassified: 0 }
    const years = new Map<Year, number>()
    for (const { wine } of contents) {
      if (wine.beverageType !== 'wine') continue
      const { color, vintage } = wineDetails(wine) ?? {}
      if (wine.subtype === 'sparkling') counts.sparkling++
      else if (color === 'rosé') counts.rose++
      else if (color === 'red' || color === 'white') counts[color]++
      else counts.unclassified++
      if (vintage != null) years.set(vintage, (years.get(vintage) ?? 0) + 1)
    }
    const vintages = Array.from(years, ([year, count]) => ({ year, count }))
    return { cellarId: id, occupied: contents.length, ...counts, vintages }
  })
}

export namespace DashboardQuery {
  // The dashboard read model: two keyed reads (projection + scope stamp) when
  // fresh, otherwise computes the full view once, stores it compactly and
  // returns it. Fresh when built in the same calendar year (drinking windows
  // depend on the year) and not older than the scope's latest change stamp.
  export const projected = async (
    userId: UserId,
    now: Date = new Date(),
  ): Promise<DashboardView> => {
    const scopeKey = await CellarQuery.configKey(userId)
    const currentYear = now.getFullYear()
    const { projection, stamp } = await repository.findProjectionAndStamp(scopeKey, userId)
    if (
      projection &&
      projection.year === currentYear &&
      projection.shape === DASHBOARD_PROJECTION_SHAPE &&
      (!stamp || projection.builtAt.getTime() >= stamp.changedAt.getTime())
    ) {
      return unpack(projection.payload)
    }
    // Taken BEFORE the first read of the rebuild so a concurrent mutation
    // stamping after this instant wins over our write.
    const builtAt = now
    const fresh = await view(userId, now)
    const payload = pack(fresh)
    if (Buffer.byteLength(payload, 'utf8') <= MAX_PROJECTION_BYTES) {
      await DashboardCommand.saveProjection({
        userId,
        scopeKey,
        year: currentYear,
        builtAt,
        shape: DASHBOARD_PROJECTION_SHAPE,
        payload,
      })
    }
    return fresh
  }

  export const view = async (userId: UserId, now: Date = new Date()): Promise<DashboardView> => {
    // Every read here is bounded: the placed bottles (with their wines by id), a
    // page of the journal, the single latest exit, the server-side favorite count
    // and at most 5 favorite notes — never a scan of the whole library, journal,
    // or favorites list. Sharing a cellar shares what the cellar holds: its
    // bottles, their value and every movement span the whole household. Favorites
    // stay personal — they are filtered by the viewer's own tasting notes.
    const favoritesWork = Promise.all([
      TastingQuery.favoriteCount(userId),
      TastingQuery.topFavorites(userId, DASHBOARD_SECTION_LIMIT),
      HouseholdQuery.cellarScope(userId),
    ]).then(async ([favoriteCount, tastings, scope]) => {
      const wines =
        tastings.length === 0
          ? []
          : await BeverageQuery.byBeverageIdsForUsers(
              scope.memberIds,
              tastings.map(({ beverageId }) => beverageId),
            )
      return { favoriteCount, tastings, wines }
    })

    const [allBottles, historyPage, lastExit, favoriteData, cellars] = await Promise.all([
      CellarQuery.householdBottlesWithWine(userId),
      JournalQuery.page(userId, { limit: DASHBOARD_SECTION_LIMIT, offset: 0 }),
      JournalQuery.latestExit(userId),
      favoritesWork,
      CellarQuery.cellars(userId),
    ])

    const currentYear = now.getFullYear()
    const { favoriteCount, tastings: favoriteTastings, wines: favoriteWines } = favoriteData

    const totalValue = allBottles.reduce((sum, b) => sum + (b.wine.purchase?.price ?? 0), 0)

    // The placed bottles grouped by wine, for each shelf's stock and a
    // favorite's slot: one pass over what is already loaded.
    const bottlesByWine = groupBy(allBottles, (b) => sameWineKey(b.wine))
    const allReadyBottles = sortBy(
      allBottles.filter((b) => isReadyToDrink(wineDetails(b.wine)?.drinkWindow ?? {}, currentYear)),
      (b) => (urgentToDrink(wineDetails(b.wine)?.drinkWindow ?? {}, currentYear) ? 0 : 1),
      (b) => wineDetails(b.wine)?.drinkWindow?.until ?? Number.POSITIVE_INFINITY,
    )
    const topReadyBottles = allReadyBottles.slice(0, DASHBOARD_SECTION_LIMIT)

    // Resolve `isFavorite` for the top 5 ready bottles only. When the user has
    // at most 5 favorites total, `favoriteTastings` already holds all of them
    // (0 extra reads). Beyond that, probe only the unchecked ready bottles.
    const favoriteIds = new Set(favoriteTastings.map(({ beverageId }) => beverageId))
    if (favoriteCount > favoriteTastings.length && topReadyBottles.length > 0) {
      const unchecked = topReadyBottles.map((b) => b.wine.id).filter((id) => !favoriteIds.has(id))
      if (unchecked.length > 0) {
        for (const note of await TastingQuery.byBeverageIds(userId, unchecked)) {
          if (note.favorite === true) favoriteIds.add(note.beverageId)
        }
      }
    }
    const readyToDrink = topReadyBottles.map((b) =>
      toReadyToDrinkWine(b, currentYear, favoriteIds, bottlesByWine),
    )

    const sortedBottles = sortBy(allBottles, (bottle) => -new Date(bottle.createdAt).getTime())
    const lastBottle = toLastBottle(sortedBottles[0])

    const favorites = buildFavorites(
      userId,
      favoriteTastings,
      favoriteWines,
      allBottles,
      bottlesByWine,
    )

    return {
      cellarStatistics: cellarStatistics(cellars, allBottles),
      bottleCount: allBottles.length,
      // Every cellar of the household counts: the bottles above span them all.
      capacity: cellars.reduce((sum, { rows, cols }) => sum + rows * cols, 0),
      totalValue,
      readyToDrink,
      readyToDrinkCount: allReadyBottles.length,
      favoriteCount,
      favorites,
      lastBottle,
      lastExit,
      history: historyPage.items,
    }
  }

  const toReadyToDrinkWine = (
    bottle: PlacedBottleWithWine,
    currentYear: number,
    favoriteIds: Set<BeverageId>,
    bottlesByWine: Record<string, PlacedBottleWithWine[]>,
  ): ReadyToDrinkWine => {
    const details = wineDetails(bottle.wine)
    return {
      id: bottle.wine.id,
      name: bottle.wine.name,
      beverageType: bottle.wine.beverageType,
      subtype: bottle.wine.subtype,
      producer: bottle.wine.producer,
      color: details?.color,
      vintage: details?.vintage,
      appellation: details?.appellation,
      region: bottle.wine.region,
      country: bottle.wine.country,
      classification: details?.classification,
      labelFamily: labelFamily(bottle.wine),
      labelTraits: bottle.wine.labelTraits,
      notes: bottle.wine.notes,
      isFavorite: favoriteIds.has(bottle.wine.id),
      cellarId: bottle.cellarId,
      position: `${bottle.rowLabel}${bottle.colLabel}`,
      urgent: urgentToDrink(details?.drinkWindow ?? {}, currentYear),
      drinkFrom: details?.drinkWindow?.from,
      drinkUntil: details?.drinkWindow?.until,
      estimatedPrice: bottle.wine.purchase?.price,
      stock: bottlesByWine[sameWineKey(bottle.wine)]?.length ?? 1,
    }
  }

  const toLastBottle = (bottle?: PlacedBottleWithWine): LastBottle | undefined => {
    if (!bottle) return undefined
    const details = wineDetails(bottle.wine)
    return {
      wine: {
        id: bottle.wine.id,
        name: bottle.wine.name,
        beverageType: bottle.wine.beverageType,
        color: details?.color,
        vintage: details?.vintage,
      },
      cellarId: bottle.cellarId,
      position: `${bottle.rowLabel}${bottle.colLabel}`,
      date: bottle.createdAt,
    }
  }

  // Project the top favorite wines already fetched in parallel with the rest of
  // the dashboard, keeping only wines visible to the viewer (their own, or a
  // housemate's currently in the shared cellar).
  const buildFavorites = (
    userId: UserId,
    tastings: TastingNote[],
    wines: Beverage[],
    allBottles: PlacedBottleWithWine[],
    bottlesByWine: Record<string, PlacedBottleWithWine[]>,
  ): FavoriteWine[] => {
    const favorites = tastings.slice(0, DASHBOARD_SECTION_LIMIT)
    if (favorites.length === 0) return []
    const placed = new Set(allBottles.map(({ beverageId }) => beverageId))
    const visible = keyBy(
      wines.filter((wine) => wine.userId === userId || placed.has(wine.id)),
      'id',
    )
    return favorites
      .map((tasting): FavoriteWine | undefined => {
        const wine: Beverage | undefined = visible[tasting.beverageId]
        if (!wine) return undefined
        const details = wineDetails(wine)
        const identical = bottlesByWine[sameWineKey(wine)] ?? []
        const placedBottle =
          identical.find(({ beverageId }) => beverageId === wine.id) ?? identical[0]
        return {
          id: wine.id,
          name: wine.name,
          beverageType: wine.beverageType,
          subtype: wine.subtype,
          producer: wine.producer,
          color: details?.color,
          vintage: details?.vintage,
          appellation: details?.appellation,
          region: wine.region,
          country: wine.country,
          classification: details?.classification,
          labelFamily: labelFamily(wine),
          labelTraits: wine.labelTraits,
          estimatedPrice: wine.purchase?.price,
          tastingDate: tasting.consumedDate,
          rating: tasting.rating,
          cellarId: placedBottle?.cellarId,
          position: placedBottle && `${placedBottle.rowLabel}${placedBottle.colLabel}`,
          drinkUntil: details?.drinkWindow?.until,
          stock: identical.length,
        }
      })
      .filter((favorite): favorite is FavoriteWine => favorite !== undefined)
  }
}
