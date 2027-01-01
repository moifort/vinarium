import { gunzipSync, gzipSync } from 'node:zlib'
import { sortBy } from 'lodash-es'
import { kindOf, shownPrice, wineDetails } from '~/domain/beverage/business-rules'
import { BeverageCommand } from '~/domain/beverage/command'
import * as repository from '~/domain/beverage/infrastructure/repository'
import type {
  Beverage,
  BeverageId,
  BeverageKind,
  BeverageListMode,
  BeverageSort,
  BeverageStatusFilter,
  BeverageStoredSort,
  BeverageSubtype,
  BeverageType,
  LibrarySnapshot,
  SortOrder,
  WineColor,
} from '~/domain/beverage/types'
import { CellarQuery } from '~/domain/cellar/query'
import * as CommentQuery from '~/domain/comment/query'
import { GiftQuery } from '~/domain/gift/query'
import { HouseholdQuery } from '~/domain/household/query'
import { RecommendationQuery } from '~/domain/recommendation/query'
import type { UserId } from '~/domain/shared/types'
import { TastingQuery } from '~/domain/tasting/query'
import { createLogger } from '~/system/logger'
import { memoizedPerRequest } from '~/system/request-cache'
import { sharedRebuilds } from '~/system/shared-rebuild'

// Firestore caps a document at 1 MiB; skip persisting an oversized projection.
const MAX_PROJECTION_BYTES = 900_000
// Raised whenever LibrarySnapshot changes shape, so cached projections rebuild.
export const LIBRARY_PROJECTION_SHAPE = 2
const logger = createLogger('beverage')
const ISO_DATE = /^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(?:\.\d+)?Z$/

const packLibrary = (snapshot: LibrarySnapshot): string =>
  gzipSync(Buffer.from(JSON.stringify(snapshot), 'utf8')).toString('base64')

const unpackLibrary = (payload: string): LibrarySnapshot =>
  JSON.parse(gunzipSync(Buffer.from(payload, 'base64')).toString('utf8'), (_key, value) =>
    typeof value === 'string' && ISO_DATE.test(value) ? new Date(value) : value,
  ) as LibrarySnapshot

// Coalesce concurrent cold-cache rebuilds for the same (scopeKey, userId) on
// one instance: WinesScreen opens 5 parallel WineList requests at once, so
// coalescing ensures even a cold miss after a mutation runs only one rebuild.
const sharedLibraryRebuild = sharedRebuilds<LibrarySnapshot>()

export type BeverageListCriteria = {
  mode: BeverageListMode
  status: BeverageStatusFilter
  sort: BeverageSort
  order: SortOrder
  limit: number
  after?: BeverageId
  color?: WineColor
  beverageType?: BeverageType
  subtype?: BeverageSubtype
  kind?: BeverageKind
  unknownLast?: boolean
}

// What Firestore answers on its own: a sort stored on the wine, and the facets
// its search index names.
type StoredListCriteria = Omit<BeverageListCriteria, 'kind' | 'unknownLast' | 'sort'> & {
  sort: BeverageStoredSort
}

// Timestamp sorts live directly on every beverage document and have composite
// indexes with `searchIndex` for cursor-paginated facet views. Optional sort
// fields (`vintage`, `region`, `color`, `price`) are stored under `_sort.*`
// (explicit `null` when absent) so `pageVisibleTo` paginates all six sorts.
const TIME_SORTS: readonly BeverageStoredSort[] = ['createdAt', 'updatedAt']

const matchesFacets = (
  beverage: Beverage,
  {
    color,
    beverageType,
    subtype,
    kind,
  }: Pick<BeverageListCriteria, 'color' | 'beverageType' | 'subtype' | 'kind'>,
) =>
  (!color || (beverage.beverageType === 'wine' && beverage.wine.color === color)) &&
  (!beverageType || beverage.beverageType === beverageType) &&
  (!subtype || beverage.subtype === subtype) &&
  (!kind || kindOf(beverage) === kind)

const sortKeyOf = (beverage: Beverage, sort: BeverageStoredSort): number | string | null => {
  if (sort === 'createdAt') return beverage.createdAt.getTime()
  if (sort === 'updatedAt') return beverage.updatedAt.getTime()
  const details = wineDetails(beverage)
  if (sort === 'vintage') return details?.vintage ?? null
  if (sort === 'region') return beverage.region ?? null
  if (sort === 'color') return details?.color ?? null
  return beverage.purchase?.price ?? null
}

// Mirror Firestore's exact sort order: `null` ranks before all non-null values
// in ascending order (after in descending), with document id as tie-break.
const compareBySort = (
  a: Beverage,
  b: Beverage,
  sort: BeverageStoredSort,
  order: SortOrder,
): number => {
  const left = sortKeyOf(a, sort)
  const right = sortKeyOf(b, sort)
  let primary = 0
  if (left !== right) {
    if (left === null) primary = -1
    else if (right === null) primary = 1
    else primary = left < right ? -1 : 1
  }
  const delta = primary !== 0 ? primary : a.id < b.id ? -1 : a.id > b.id ? 1 : 0
  return order === 'desc' ? -delta : delta
}

export namespace BeverageQuery {
  export const findAll = async (userId: UserId) => repository.findAllByUser(userId)

  // Every bottle standing in a cellar, whoever owns it. For a scheduled pass only,
  // never behind a request of the app.
  export const allInCellars = async () => repository.findAllInCellars()

  // The wines the viewer may see in their library and search: their own full
  // library, plus any household member's wine currently placed in the shared
  // cellar. A housemate's out-of-cellar wines (consumed, wishlist) stay private.
  // Memoized so the list, search and count paths share one merge per request.
  // Reads the whole library: reserved for the views that must see every wine.
  export const allVisibleTo = (userId: UserId): Promise<Beverage[]> =>
    memoizedPerRequest(`beverages:visible:${userId}`, async () => {
      const [own, housemateWines] = await Promise.all([
        repository.findAllByUser(userId),
        housematesCellarWines(userId),
      ])
      return [...own, ...housemateWines]
    })

  // The housemates' wines placed in the shared cellar — bounded by the grid,
  // never by their libraries. Empty for a solo viewer, at no read.
  const housematesCellarWines = (userId: UserId): Promise<Beverage[]> =>
    memoizedPerRequest(`beverages:housemates-cellar:${userId}`, async () => {
      const scope = await HouseholdQuery.cellarScope(userId)
      if (scope.memberIds.length === 1) return []
      const housemates = scope.memberIds.filter((id) => id !== userId)
      const housemateSet = new Set(housemates)
      const placedByHousemates = (await CellarQuery.householdPlacements(userId))
        .filter((bottle) => housemateSet.has(bottle.userId))
        .map((bottle) => bottle.beverageId)
      return repository.findManyByBeverageIdsForUsers(housemates, placedByHousemates)
    })

  // The owner's beverages carrying at least one of the given search terms. The
  // search domain decides what a term is, the beverage domain owns the lookup.
  export const bySearchTerms = async (ownerId: UserId, terms: string[]) =>
    repository.findBySearchTerms(ownerId, terms)

  export const byId = async (userId: UserId, id: BeverageId) => {
    const beverage = await repository.findBy(userId, id)
    if (!beverage) return 'not-found' as const
    return beverage
  }

  // A beverage the viewer is allowed to see: their own, or a household member's
  // (so a shared-cellar bottle opens its wine detail). Anything else is not-found.
  export const byIdForViewer = async (viewerId: UserId, id: BeverageId) => {
    const beverage = await repository.findById(id)
    if (!beverage) return 'not-found' as const
    if (beverage.userId === viewerId) return beverage
    const scope = await HouseholdQuery.cellarScope(viewerId)
    return scope.memberIds.includes(beverage.userId) ? beverage : ('not-found' as const)
  }

  // Which of these ids name a wine of another account, and whether the viewer sees
  // that wine (a housemate's). An id nobody holds, or the viewer's own, is absent.
  export const heldByOthers = async (viewerId: UserId, ids: BeverageId[]) => {
    const others = (await repository.findManyByIds(ids)).filter(({ userId }) => userId !== viewerId)
    if (others.length === 0) return new Map<BeverageId, { visible: boolean }>()
    const { memberIds } = await HouseholdQuery.cellarScope(viewerId)
    return new Map(
      others.map(({ id, userId }) => [id, { visible: memberIds.includes(userId) }] as const),
    )
  }

  // The viewer's latest added wines, newest first: one bounded query.
  export const latestAdded = (userId: UserId, limit: number) =>
    repository.findLatestByUser(userId, limit)

  // Batch-load a page of shared-cellar wines owned by any household member.
  export const byBeverageIdsForUsers = async (memberIds: UserId[], beverageIds: BeverageId[]) =>
    repository.findManyByBeverageIdsForUsers(memberIds, beverageIds)

  // Read model of the wine list: every wine the viewer may see. Two keyed reads
  // (projection + scope stamp) when fresh, otherwise reads the library once,
  // stores it gzipped, and hydrates every per-request satellite
  // cache (`cellar`, `tasting`, `gift`, `recommendation`, `comments`) so
  // `WineListFields` resolves at 0 extra Firestore reads.
  export const projectedLibrary = (
    userId: UserId,
    now: Date = new Date(),
  ): Promise<LibrarySnapshot> =>
    memoizedPerRequest(`beverages:library-projected:${userId}`, async () => {
      const scopeKey = await CellarQuery.configKey(userId)
      const { projection, stamp } = await repository.findProjectionAndStamp(scopeKey, userId)
      const fresh =
        projection &&
        projection.shape === LIBRARY_PROJECTION_SHAPE &&
        (!stamp || projection.builtAt.getTime() > stamp.changedAt.getTime())
      if (fresh) {
        const snapshot = unpackLibrary(projection.payload)
        hydrateLibraryForRequest(userId, snapshot)
        return snapshot
      }
      const rebuildKey = repository.projectionId(scopeKey, userId)
      // Taken BEFORE the first read of the rebuild so a concurrent mutation
      // stamping at or after this instant invalidates our write.
      const builtAt = now
      const build = async (): Promise<LibrarySnapshot> => {
        const [visible, cellars, placements, tastings, gifts, recommendations] = await Promise.all([
          allVisibleTo(userId),
          CellarQuery.cellars(userId),
          CellarQuery.householdPlacements(userId),
          TastingQuery.all(userId),
          GiftQuery.all(userId),
          RecommendationQuery.all(userId),
        ])
        const visibleIds = visible.map(({ id }) => id)
        const comments = visibleIds.length === 0 ? [] : await CommentQuery.byBeverageIds(visibleIds)
        const visibleSet = new Set(visibleIds)
        const snapshot: LibrarySnapshot = {
          beverages: visible,
          cellars,
          placements: placements.filter((b) => visibleSet.has(b.beverageId)),
          tastings: tastings.filter((t) => visibleSet.has(t.beverageId)),
          gifts: gifts.filter((g) => visibleSet.has(g.beverageId)),
          recommendations: recommendations.filter((r) => visibleSet.has(r.beverageId)),
          comments,
        }
        const payload = packLibrary(snapshot)
        if (Buffer.byteLength(payload, 'utf8') <= MAX_PROJECTION_BYTES) {
          await BeverageCommand.saveProjection({
            userId,
            scopeKey,
            builtAt,
            shape: LIBRARY_PROJECTION_SHAPE,
            payload,
          })
        } else {
          // Every page by kind or by rating then reads the whole library again.
          logger.warn('library projection too large to keep', { beverages: visible.length })
        }
        return snapshot
      }
      const snapshot = await sharedLibraryRebuild(
        rebuildKey,
        { builtAt, changedAt: stamp?.changedAt },
        build,
      )
      hydrateLibraryForRequest(userId, snapshot)
      return snapshot
    })

  const hydrateLibraryForRequest = (userId: UserId, snapshot: LibrarySnapshot) => {
    const ids = snapshot.beverages.map(({ id }) => id)
    CellarQuery.rememberForRequest(
      userId,
      snapshot.beverages,
      snapshot.placements,
      snapshot.cellars,
    )
    TastingQuery.rememberForRequest(userId, ids, snapshot.tastings)
    GiftQuery.rememberForRequest(userId, ids, snapshot.gifts)
    RecommendationQuery.rememberForRequest(userId, ids, snapshot.recommendations)
    CommentQuery.rememberForRequest(ids, snapshot.comments)
  }

  // Serves the unpaginated subset views (`mode !== 'all' || status !== 'all'`)
  // from the gzipped `LibraryProjection` read model (3 docReads, 0 queries on a
  // warm hit) while keeping bounded paginated `mode === 'all' && status === 'all'`
  // queries on cursor-paginated Firestore reads.
  export const projectedList = async (userId: UserId, criteria: BeverageListCriteria) => {
    const { mode, status, kind, unknownLast, sort, ...stored } = criteria
    if (mode === 'all' && status === 'all') {
      return kind || unknownLast || sort === 'rating'
        ? projectedPage(userId, criteria)
        : list(userId, { ...stored, mode, status, sort })
    }
    const snapshot = await projectedLibrary(userId)
    const ofMode =
      mode === 'favorites'
        ? new Set(snapshot.tastings.filter((t) => t.favorite === true).map((t) => t.beverageId))
        : mode === 'recommended'
          ? new Set(snapshot.recommendations.map((r) => r.beverageId))
          : mode === 'gifted'
            ? new Set(
                snapshot.gifts.filter((g) => g.received !== undefined).map((g) => g.beverageId),
              )
            : undefined
    const ofStatus =
      status === 'in-cellar'
        ? new Set(snapshot.placements.map((p) => p.beverageId))
        : status === 'consumed'
          ? new Set(
              snapshot.tastings
                .filter((t) => t.consumedDate !== undefined)
                .map((t) => t.beverageId),
            )
          : undefined
    const allowed =
      ofMode && ofStatus
        ? new Set([...ofMode].filter((id) => ofStatus.has(id)))
        : (ofMode ?? ofStatus)
    const candidates = allowed
      ? snapshot.beverages.filter((beverage) => allowed.has(beverage.id))
      : snapshot.beverages
    const items = sortBy(
      candidates.filter((beverage) => matchesFacets(beverage, criteria)),
      (beverage) => -beverage.createdAt.getTime(),
    )
    return { items, hasMore: false, totalCount: items.length }
  }

  // One page of the whole library by kind, by rating, or with the unknown values
  // last: what Firestore cannot order, since the stars live on the viewer's
  // tasting notes and the kind is worked out. A cursor that no longer exists
  // restarts from the top, as in `pageVisibleTo`.
  const projectedPage = async (userId: UserId, criteria: BeverageListCriteria) => {
    const { sort, order, limit, after } = criteria
    const { beverages, tastings, recommendations } = await projectedLibrary(userId)
    const notes = new Map(tastings.map((note) => [note.beverageId, note]))
    const advised = new Set(recommendations.map(({ beverageId }) => beverageId))
    const valueOf = (beverage: Beverage) => {
      if (sort === 'rating') return notes.get(beverage.id)?.rating ?? null
      // A price the app never shows is an unknown one: last with the others.
      if (sort === 'price') return shownPrice(beverage) ?? null
      return sortKeyOf(beverage, sort)
    }
    // Among the unrated: tasted and waiting for stars, not tasted yet, heard of.
    const waiting = ({ id }: Beverage) =>
      notes.get(id)?.consumedDate !== undefined ? 0 : advised.has(id) ? 2 : 1
    const unknownLast = sort === 'rating' || criteria.unknownLast === true
    const direction = order === 'desc' ? -1 : 1
    const compare = (a: Beverage, b: Beverage) => {
      const [left, right] = [valueOf(a), valueOf(b)]
      if (left === null || right === null) {
        if (left !== right) return (left === null ? 1 : -1) * (unknownLast ? 1 : -direction)
        return sort === 'rating' ? waiting(a) - waiting(b) : 0
      }
      if (typeof left === 'string' && typeof right === 'string') {
        return direction * left.localeCompare(right)
      }
      return left === right ? 0 : left < right ? -direction : direction
    }
    const ordered = beverages
      .filter((beverage) => matchesFacets(beverage, criteria))
      .sort((a, b) => compare(a, b) || compareBySort(a, b, 'updatedAt', 'desc'))
    const start = after ? ordered.findIndex(({ id }) => id === after) + 1 : 0
    const items = ordered.slice(start, start + limit)
    return { items, hasMore: ordered.length > start + limit, totalCount: items.length }
  }

  // A page of the beverage list, filtered and sorted per view.
  export const list = async (userId: UserId, criteria: StoredListCriteria) => {
    const { mode, status, color, beverageType, subtype } = criteria
    const activeFacetCount =
      Number(color !== undefined) +
      Number(beverageType !== undefined) +
      Number(subtype !== undefined)
    const facetActive = activeFacetCount > 0

    if (!facetActive && mode === 'all' && status === 'all') {
      return pageVisibleTo(userId, criteria)
    }

    // Single-facet views on timestamp sorts paginate directly in Firestore via
    // `(userId, searchIndex CONTAINS, createdAt|updatedAt DESC)` — O(page)
    // instead of loading every red wine in the cellar.
    if (
      activeFacetCount === 1 &&
      mode === 'all' &&
      status === 'all' &&
      TIME_SORTS.includes(criteria.sort)
    ) {
      return pageFacetVisibleTo(userId, criteria)
    }

    // Multi-facet or satellite-scoped views: read from the targeted satellite
    // or narrowest facet index rather than scanning the full library.
    const subset = await subsetOf(userId, mode, status)
    const candidates =
      subset === undefined
        ? await facetCandidates(userId, criteria)
        : await visibleAmong(userId, [...subset])
    const items = sortBy(
      candidates.filter((beverage) => matchesFacets(beverage, criteria)),
      (beverage) => -beverage.createdAt.getTime(),
    )
    return { items, hasMore: false, totalCount: items.length }
  }

  // One page of the viewer's library merged with the housemates' cellar wines.
  // Firestore pages the viewer's own wines (a bounded limit+1 read, resumed after
  // the cursor whoever owns it); the housemates' wines — a handful bounded by the
  // grid — are placed around them in memory, in the same order Firestore uses
  // (sort value, then id). A cursor that no longer exists restarts from the top,
  // as Firestore does.
  const pageVisibleTo = async (userId: UserId, criteria: StoredListCriteria) => {
    const { sort, order, limit } = criteria
    const [own, housemateWines] = await Promise.all([
      repository.findPage(userId, criteria),
      housematesCellarWines(userId),
    ])
    // Safety fallback during the brief deploy window before migration 0009 has
    // backfilled `_sort.*` on existing documents.
    if (
      !TIME_SORTS.includes(sort) &&
      !criteria.after &&
      own.beverages.length === 0 &&
      (await repository.hasAnyByUser(userId))
    ) {
      const items = await allVisibleTo(userId)
      return { items, hasMore: false, totalCount: items.length }
    }
    return mergePageWithHousemates(own, housemateWines, sort, order, limit)
  }

  const pageFacetVisibleTo = async (userId: UserId, criteria: StoredListCriteria) => {
    const { sort, order, limit, color, beverageType, subtype } = criteria
    const term = subtype ? `subtype:${subtype}` : color ? `color:${color}` : `type:${beverageType}`
    const [own, housemateWines] = await Promise.all([
      repository.findPageByTerm(userId, term, criteria),
      housematesCellarWines(userId),
    ])
    // The facet term decides index membership; beverage fields still have the
    // last word in case an index term was stale.
    const ownFiltered: repository.BeveragePage = {
      ...own,
      beverages: own.beverages.filter((beverage) => matchesFacets(beverage, criteria)),
    }
    const housemateFiltered = housemateWines.filter((beverage) => matchesFacets(beverage, criteria))
    return mergePageWithHousemates(ownFiltered, housemateFiltered, sort, order, limit)
  }

  const mergePageWithHousemates = (
    own: repository.BeveragePage,
    housemateWines: Beverage[],
    sort: BeverageStoredSort,
    order: SortOrder,
    limit: number,
  ) => {
    if (housemateWines.length === 0) {
      return { items: own.beverages, hasMore: own.hasMore, totalCount: own.beverages.length }
    }
    const compare = (a: Beverage, b: Beverage) => compareBySort(a, b, sort, order)
    const cursor = own.cursor
    const merged = [
      ...own.beverages,
      ...housemateWines.filter((beverage) => !cursor || compare(beverage, cursor) > 0),
    ].sort(compare)
    const items = merged.slice(0, limit)
    return { items, hasMore: own.hasMore || merged.length > limit, totalCount: items.length }
  }

  // The wines a mode and a status single out, as ids read from the satellites —
  // the intersection when both apply, undefined when neither does.
  const subsetOf = async (userId: UserId, mode: BeverageListMode, status: BeverageStatusFilter) => {
    const [ofMode, ofStatus] = await Promise.all([
      idsOfMode(userId, mode),
      idsOfStatus(userId, status),
    ])
    if (!ofMode) return ofStatus
    if (!ofStatus) return ofMode
    return new Set([...ofMode].filter((id) => ofStatus.has(id)))
  }

  // Wines by id, kept when the viewer may see them: their own, or a housemate's
  // placed in the shared cellar.
  const visibleAmong = async (userId: UserId, beverageIds: BeverageId[]) => {
    const scope = await HouseholdQuery.cellarScope(userId)
    const wines = await repository.findManyByBeverageIdsForUsers(scope.memberIds, beverageIds)
    if (wines.every((wine) => wine.userId === userId)) return wines
    const placed = new Set(
      (await CellarQuery.householdPlacements(userId)).map(({ beverageId }) => beverageId),
    )
    return wines.filter((wine) => wine.userId === userId || placed.has(wine.id))
  }

  // A facet-only view: the viewer's wines carrying the most selective facet term,
  // plus the housemates' cellar wines; the other facets are settled by the caller.
  const facetCandidates = async (userId: UserId, criteria: StoredListCriteria) => {
    const { color, beverageType, subtype } = criteria
    const term = subtype ? `subtype:${subtype}` : color ? `color:${color}` : `type:${beverageType}`
    const [own, housemateWines] = await Promise.all([
      repository.findByTerm(userId, term),
      housematesCellarWines(userId),
    ])
    return [...own, ...housemateWines]
  }

  const idsOfMode = async (userId: UserId, mode: BeverageListMode) => {
    if (mode === 'favorites') {
      return new Set((await TastingQuery.favorites(userId)).map(({ beverageId }) => beverageId))
    }
    if (mode === 'recommended') {
      return new Set((await RecommendationQuery.all(userId)).map(({ beverageId }) => beverageId))
    }
    if (mode === 'gifted') {
      return new Set(
        (await GiftQuery.all(userId))
          .filter((gift) => gift.received !== undefined)
          .map(({ beverageId }) => beverageId),
      )
    }
    return undefined
  }

  const idsOfStatus = async (userId: UserId, status: BeverageStatusFilter) => {
    if (status === 'in-cellar') {
      return new Set(
        (await CellarQuery.householdPlacements(userId)).map(({ beverageId }) => beverageId),
      )
    }
    if (status === 'consumed') {
      return new Set((await TastingQuery.consumed(userId)).map(({ beverageId }) => beverageId))
    }
    return undefined
  }
}
