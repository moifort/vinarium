import { gunzipSync, gzipSync } from 'node:zlib'
import { groupBy, keyBy, maxBy, sortBy } from 'lodash-es'
import {
  labelFamily,
  readyToDrink as isReadyToDrink,
  sameWineKey,
  urgentToDrink,
  wineDetails,
} from '~/domain/beverage/business-rules'
import { Notes } from '~/domain/beverage/primitives'
import { BeverageQuery } from '~/domain/beverage/query'
import type { Beverage, BeverageId, Notes as NotesType } from '~/domain/beverage/types'
import { CellarQuery, slotCount } from '~/domain/cellar/query'
import type { Cellar, PlacedBottleWithWine } from '~/domain/cellar/types'
import { commentIdOf, legacyCommentId } from '~/domain/comment/primitives'
import * as CommentQuery from '~/domain/comment/query'
import { DashboardCommand } from '~/domain/dashboard/command'
import * as repository from '~/domain/dashboard/infrastructure/repository'
import type {
  CellarStatistics,
  DashboardShelfWine,
  DashboardView,
  LastBottle,
  ReadyToDrinkWine,
  RebuyWine,
  SubtypeCount,
} from '~/domain/dashboard/types'
import { HouseholdQuery } from '~/domain/household/query'
import { JournalQuery } from '~/domain/journal/query'
import type { JournalEventView } from '~/domain/journal/types'
import type { UserId, Year } from '~/domain/shared/types'
import { TastingQuery } from '~/domain/tasting/query'
import type { TastingNote } from '~/domain/tasting/types'
import { withoutAccents } from '~/utils/slug'

// Dashboard sections are a glanceable preview, not a full list — cap each one.
const DASHBOARD_SECTION_LIMIT = 5
// Keep enough history for clients that group movements by wine and direction.
const DASHBOARD_HISTORY_LIMIT = 20
// The viewer's latest wines, of which the ones scanned without a bottle placed
// join the recent activity as a scan.
const DASHBOARD_SCAN_LIMIT = 5
// Firestore caps a document at 1 MiB; skip persisting an oversized projection.
const MAX_PROJECTION_BYTES = 900_000
// Raised whenever DashboardView gains a field, so cached projections rebuild.
export const DASHBOARD_PROJECTION_SHAPE = 13
const ISO_DATE = /^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(?:\.\d+)?Z$/

const pack = (view: DashboardView): string =>
  gzipSync(Buffer.from(JSON.stringify(view), 'utf8')).toString('base64')

const unpack = (payload: string): DashboardView =>
  JSON.parse(gunzipSync(Buffer.from(payload, 'base64')).toString('utf8'), (_key, value) =>
    typeof value === 'string' && ISO_DATE.test(value) ? new Date(value) : value,
  ) as DashboardView

const subtypeCounts = (
  bottles: PlacedBottleWithWine[],
  type: 'spirit' | 'beer',
): SubtypeCount[] => {
  const kinds = bottles.flatMap(({ wine }) =>
    wine.beverageType === type && wine.subtype && wine.subtype !== 'other' ? [wine.subtype] : [],
  )
  return Object.values(groupBy(kinds)).map((same) => ({
    subtype: same[0] as SubtypeCount['subtype'],
    count: same.length,
  }))
}

// Keep empty cellars selectable. Placements already carry their effective cellar
// and beverage, including bottles owned by other members of the household.
const cellarStatistics = (
  cellars: Cellar[],
  bottles: PlacedBottleWithWine[],
): CellarStatistics[] => {
  const placed = groupBy(bottles, (bottle) => bottle.cellarId)
  return cellars.map(({ id, layout }) => {
    const contents = placed[id] ?? []
    const besideSlots = layout === 'open' ? 0 : contents.filter(({ hasSlot }) => !hasSlot).length
    const counts = {
      red: 0,
      white: 0,
      rose: 0,
      sparkling: 0,
      unclassified: 0,
      spirits: 0,
      beers: 0,
      others: 0,
    }
    const years = new Map<Year, number>()
    for (const { wine } of contents) {
      if (wine.beverageType !== 'wine') {
        if (wine.beverageType === 'spirit') counts.spirits++
        else if (wine.beverageType === 'beer') counts.beers++
        else counts.others++
        continue
      }
      const { color, vintage } = wineDetails(wine) ?? {}
      if (wine.subtype === 'sparkling') counts.sparkling++
      else if (color === 'rosé') counts.rose++
      else if (color === 'red' || color === 'white') counts[color]++
      else counts.unclassified++
      if (vintage != null) years.set(vintage, (years.get(vintage) ?? 0) + 1)
    }
    const vintages = Array.from(years, ([year, count]) => ({ year, count }))
    const lastAddedAt = maxBy(contents, ({ createdAt }) => createdAt.getTime())?.createdAt
    return {
      cellarId: id,
      occupied: contents.length - besideSlots,
      besideSlots,
      ...counts,
      spiritTypes: subtypeCounts(contents, 'spirit'),
      beerTypes: subtypeCounts(contents, 'beer'),
      vintages,
      ...(lastAddedAt && { lastAddedAt }),
    }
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
    // Reuse the first page for both lists. Sharing a cellar shares what it holds: its
    // bottles, their value and every movement span the whole household. Favorites
    // stay personal — they are filtered by the viewer's own tasting notes.
    const pages = TastingQuery.dashboardPages(userId, 'favorite', DASHBOARD_SECTION_LIMIT)
    const shelvesWork = Promise.all([
      TastingQuery.favoriteCount(userId),
      pages.next().then(({ value }) => value ?? []),
      TastingQuery.consumed(userId, DASHBOARD_SECTION_LIMIT),
      HouseholdQuery.cellarScope(userId),
    ]).then(async ([favoriteCount, tastings, recent, scope]) => {
      const ids = new Set([...tastings, ...recent].map(({ beverageId }) => beverageId))
      const wines =
        ids.size === 0 ? [] : await BeverageQuery.byBeverageIdsForUsers(scope.memberIds, [...ids])
      return { favoriteCount, tastings, recent, wines }
    })

    const [allBottles, historyPage, lastExit, shelves, cellars, latestWines] = await Promise.all([
      CellarQuery.householdBottlesWithWine(userId),
      JournalQuery.page(userId, { limit: DASHBOARD_HISTORY_LIMIT, offset: 0 }),
      JournalQuery.latestExit(userId),
      shelvesWork,
      CellarQuery.cellars(userId),
      BeverageQuery.latestAdded(userId, DASHBOARD_SCAN_LIMIT),
    ])

    const currentYear = now.getFullYear()
    const { favoriteCount, tastings: favoriteTastings, wines: shelfWines } = shelves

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
    // The owner's note rides along so a build released before comments opens
    // the sheet with it: one query for the whole shelf.
    const ownerNotes = await ownerNotesOf(topReadyBottles.map((b) => b.wine))
    const readyToDrink = topReadyBottles.map((b) =>
      toReadyToDrinkWine(b, currentYear, favoriteIds, bottlesByWine, ownerNotes),
    )

    const sortedBottles = sortBy(allBottles, (bottle) => -new Date(bottle.createdAt).getTime())
    const lastBottle = toLastBottle(sortedBottles[0])

    const placed = new Set(allBottles.map(({ beverageId }) => beverageId))
    const visible = keyBy(
      shelfWines.filter((wine) => wine.userId === userId || placed.has(wine.id)),
      'id',
    )
    const shelf = (notes: TastingNote[]) => buildShelf(notes, visible, bottlesByWine)

    return {
      rebuy: await rebuyList(userId, allBottles, shelves, pages),
      cellarStatistics: cellarStatistics(cellars, allBottles),
      bottleCount: allBottles.length,
      // Every cellar of the household counts: the bottles above span them all. An open
      // one has no slot to add.
      capacity: cellars.reduce((sum, cellar) => sum + slotCount(cellar), 0),
      totalValue,
      readyToDrink,
      readyToDrinkCount: allReadyBottles.length,
      favoriteCount,
      favorites: shelf(favoriteTastings),
      recentTastings: shelf(shelves.recent),
      lastBottle,
      lastExit,
      history: recentActivity(userId, historyPage.items, latestWines, allBottles),
    }
  }

  // The moves, with the latest wines scanned and never placed slotted in by date.
  // A wine with a bottle in a cellar or a move on the page is told by its move.
  const recentActivity = (
    userId: UserId,
    moves: JournalEventView[],
    latestWines: Beverage[],
    allBottles: PlacedBottleWithWine[],
  ): JournalEventView[] => {
    const told = new Set([
      ...moves.map(({ beverageId }) => beverageId),
      ...allBottles.map(({ beverageId }) => beverageId),
    ])
    const scans = latestWines
      .filter(({ id }) => !told.has(id))
      .map((wine) => JournalQuery.scanOf(wine, userId))
    return sortBy([...moves, ...scans], ({ date }) => -date.getTime())
  }

  const ownerNotesOf = async (wines: Beverage[]) => {
    if (wines.length === 0) return new Map<BeverageId, NotesType>()
    const noteIds = new Set(
      wines.map((wine) =>
        legacyCommentId({ kind: 'bottle', beverageId: wine.id, ownerId: wine.userId }),
      ),
    )
    const comments = await CommentQuery.byBeverageIds(wines.map((wine) => wine.id))
    return new Map(
      comments
        .filter((comment) => noteIds.has(commentIdOf(comment.userId, comment.beverageId)))
        .map((comment) => [comment.beverageId, Notes(comment.text)]),
    )
  }

  const toReadyToDrinkWine = (
    bottle: PlacedBottleWithWine,
    currentYear: number,
    favoriteIds: Set<BeverageId>,
    bottlesByWine: Record<string, PlacedBottleWithWine[]>,
    ownerNotes: Map<BeverageId, NotesType>,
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
      notes: ownerNotes.get(bottle.wine.id),
      isFavorite: favoriteIds.has(bottle.wine.id),
      cellarId: bottle.cellarId,
      position: `${bottle.rowLabel}${bottle.colLabel}`,
      hasSlot: bottle.hasSlot,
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
      hasSlot: bottle.hasSlot,
      date: bottle.createdAt,
    }
  }

  const buildShelf = (
    tastings: TastingNote[],
    visible: Record<string, Beverage>,
    bottlesByWine: Record<string, PlacedBottleWithWine[]>,
  ): DashboardShelfWine[] => {
    return tastings
      .map((tasting): DashboardShelfWine | undefined => {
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
          isFavorite: tasting.favorite === true,
          tastingDate: tasting.consumedDate,
          rating: tasting.rating,
          cellarId: placedBottle?.cellarId,
          position: placedBottle && `${placedBottle.rowLabel}${placedBottle.colLabel}`,
          hasSlot: placedBottle?.hasSlot,
          drinkUntil: details?.drinkWindow?.until,
          stock: identical.length,
        }
      })
      .filter((wine): wine is DashboardShelfWine => wine !== undefined)
  }
}

// A wine's name may describe an appellation shared by several cuvées.
// Separate them and their colors without changing the existing stock counters.
const rebuyKey = (wine: Beverage) => {
  const details = wineDetails(wine)
  const normalize = (text: string) => withoutAccents(text).toLowerCase().replace(/\s+/g, ' ').trim()
  const label = normalize(details?.cuvee ?? '')
  const cuvee = label && !` ${normalize(wine.name)} `.includes(` ${label} `) ? label : undefined
  return JSON.stringify([sameWineKey(wine), details?.color, cuvee, wine.subtype === 'sparkling'])
}

const rebuyList = async (
  userId: UserId,
  bottles: PlacedBottleWithWine[],
  first: { favoriteCount: number; tastings: TastingNote[]; wines: Beverage[] },
  favorites: AsyncIterable<TastingNote[]>,
): Promise<RebuyWine[]> => {
  const seen = new Set(bottles.map(({ wine }) => rebuyKey(wine)))
  const list: RebuyWine[] = []
  const collect = (notes: TastingNote[], wines: Beverage[]) => {
    const byId = new Map(wines.map((wine) => [wine.id, wine]))
    for (const note of notes) {
      const wine = byId.get(note.beverageId)
      // A housemate's bottle stops being visible once removed from the cellar.
      if (!wine || wine.userId !== userId || wine.beverageType !== 'wine') continue
      const key = rebuyKey(wine)
      if (seen.has(key)) continue
      seen.add(key)
      const details = wineDetails(wine)
      list.push({
        id: wine.id,
        name: wine.name,
        producer: wine.producer,
        subtype: wine.subtype,
        color: details?.color,
        appellation: details?.appellation,
        cuvee: details?.cuvee,
        vintage: details?.vintage,
        rating: note.rating,
        isFavorite: note.favorite === true,
        estimatedPrice: wine.purchase?.price,
        labelFamily: labelFamily(wine),
        labelTraits: wine.labelTraits,
      })
      if (list.length === 3) return true
    }
    return false
  }
  if (collect(first.tastings, first.wines)) return list
  const placed = new Set(bottles.map(({ beverageId }) => beverageId))
  const load = async (notes: TastingNote[]) => {
    const ids = notes.map((n) => n.beverageId).filter((id) => !placed.has(id))
    return (
      ids.length > 0 && collect(notes, await BeverageQuery.byBeverageIdsForUsers([userId], ids))
    )
  }
  if (first.favoriteCount > first.tastings.length) {
    for await (const notes of favorites) {
      if (await load(notes)) return list
    }
  }
  // An in-cellar rating alone isn't a tasting. Favorites were already considered.
  for await (const page of TastingQuery.dashboardPages(userId, 'rated', 30)) {
    if (await load(page.filter((n) => !n.favorite && n.consumedDate))) break
  }
  return list
}
