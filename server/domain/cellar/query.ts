import { gunzipSync, gzipSync } from 'node:zlib'
import { keyBy, sortBy, uniq } from 'lodash-es'
import { sameWineKey } from '~/domain/beverage/business-rules'
import { BeverageQuery } from '~/domain/beverage/query'
import type { Beverage, BeverageId } from '~/domain/beverage/types'
import {
  cuveeMatches,
  cuveeSearchTerm,
  cuveesOf,
  effectiveCellarId,
  firstFreeSlot,
  nextRank,
} from '~/domain/cellar/business-rules'
import { CellarCommand } from '~/domain/cellar/command'
import * as repository from '~/domain/cellar/infrastructure/repository'
import {
  CellarCol,
  CellarCols,
  CellarId,
  CellarRow,
  CellarRows,
  CellarZones,
} from '~/domain/cellar/primitives'
import {
  type Cellar,
  type CellarBottle,
  type CellarBottleOwner,
  type CellarBottleView,
  type CellarId as CellarIdType,
  type CellarViewSnapshot,
  DEFAULT_CELLAR_SIZE,
  type OwnedBeverage,
  type PlacedBottleWithWine,
  type StoredCellar,
} from '~/domain/cellar/types'
import { HouseholdQuery } from '~/domain/household/query'
import type { CellarScope, HouseholdId } from '~/domain/household/types'
import type { UserId } from '~/domain/shared/types'
import { TastingQuery } from '~/domain/tasting/query'
import { isInRequestCache, memoizedPerRequest } from '~/system/request-cache'

// Firestore caps a document at 1 MiB; skip persisting an oversized projection.
const MAX_PROJECTION_BYTES = 900_000
// Raised whenever CellarViewSnapshot changes shape, so cached projections rebuild.
export const CELLAR_PROJECTION_SHAPE = 1
const ISO_DATE = /^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(?:\.\d+)?Z$/

const packSnapshot = (snapshot: CellarViewSnapshot): string =>
  gzipSync(Buffer.from(JSON.stringify(snapshot), 'utf8')).toString('base64')

const unpackSnapshot = (payload: string): CellarViewSnapshot =>
  JSON.parse(gunzipSync(Buffer.from(payload, 'base64')).toString('utf8'), (_key, value) =>
    typeof value === 'string' && ISO_DATE.test(value) ? new Date(value) : value,
  ) as CellarViewSnapshot

// Coalesce concurrent cold-cache rebuilds for the same (scopeKey, userId) on
// one instance so parallel cellar requests share a single Firestore scan.
const inFlightRebuilds = new Map<string, Promise<CellarViewSnapshot>>()
const projectedCacheKey = (userId: UserId) => `cellar:projected:${userId}`

// A placed bottle projected with its grid labels — the shared cellar view shape,
// used by the queries below and by the placement mutations.
// Generic so a bottle whose cellar is resolved keeps saying so.
export const bottleView = <B extends CellarBottle>(bottle: B): B & CellarBottleView => ({
  ...bottle,
  rowLabel: CellarRow.toLabel(bottle.row),
  colLabel: CellarCol.toLabel(bottle.col),
  hasSlot: !bottle.slotless,
})

// A bottle's owner as seen by the viewer: their own bottles carry no name (the UI
// omits the badge), a housemate's bottle carries theirs.
const ownerOf = (bottle: CellarBottle, viewerId: UserId, scope: CellarScope): CellarBottleOwner => {
  const isMine = bottle.userId === viewerId
  return {
    userId: bottle.userId,
    displayName: isMine ? undefined : scope.displayNames.get(bottle.userId),
    isMine,
  }
}

// `zones` defaults to 1 for cellars written before the field existed.
const toCellar = (id: string, stored: StoredCellar | undefined, isPrimary: boolean): Cellar => ({
  id: CellarId(id),
  layout: stored?.layout ?? 'grid',
  rows: stored?.rows ?? CellarRows(DEFAULT_CELLAR_SIZE.rows),
  cols: stored?.cols ?? CellarCols(DEFAULT_CELLAR_SIZE.cols),
  zones: stored?.zones ?? CellarZones(DEFAULT_CELLAR_SIZE.zones),
  ...(stored?.name ? { name: stored.name } : {}),
  isPrimary,
  isConfigured: stored !== undefined,
})

// How many slots a cellar has: none when it is open.
export const slotCount = ({ layout, rows, cols }: Cellar) => (layout === 'open' ? 0 : rows * cols)

export namespace CellarQuery {
  // A solo user's own primary cellar id. Deterministic, no membership read.
  export const soloConfigKey = (userId: UserId) => `usr_${userId}`

  // A household's shared primary cellar id. Deterministic, no membership read.
  export const householdConfigKey = (householdId: HouseholdId) => `hh_${householdId}`

  // The primary cellar's id, which is also the key every other cellar of the
  // household records: the whole household shares it, a solo user has their own.
  // Resolve this before opening a batch — it reads the membership doc.
  export const configKey = async (userId: UserId) => {
    const membership = await HouseholdQuery.membershipOf(userId)
    return membership ? householdConfigKey(membership.householdId) : soloConfigKey(userId)
  }

  // Every cellar of the viewer's household, the primary first, then the others in
  // the order they were created. The primary always exists, at the default size
  // until onboarding sets it. Both reads are memoized by the repository, and
  // evicted by its writes, so each placement and each bottle shown resolves its
  // cellar for free and a write is seen by the reads that follow it.
  // Speculatively starts the solo reads alongside the membership probe so solo
  // accounts finish in a single Firestore round trip at the exact same read count.
  export const cellars = (userId: UserId): Promise<Cellar[]> =>
    memoizedPerRequest(`cellar:list:${userId}`, async () => {
      const soloKey = soloConfigKey(userId)
      const noop = () => {}
      const soloPrimary = repository.findConfig(soloKey)
      const soloOthers = repository.findSecondary(soloKey)
      soloPrimary.catch(noop)
      soloOthers.catch(noop)
      const membership = await HouseholdQuery.membershipOf(userId)
      const key = membership ? householdConfigKey(membership.householdId) : soloKey
      const [primary, others] =
        key === soloKey
          ? await Promise.all([soloPrimary, soloOthers])
          : await Promise.all([repository.findConfig(key), repository.findSecondary(key)])
      const ordered = sortBy(others, ({ cellar }) => cellar.createdAt?.getTime() ?? 0)
      return [
        toCellar(key, primary, true),
        ...ordered.map(({ id, cellar }) => toCellar(id, cellar, false)),
      ]
    })

  /** Hydrate the per-request cellar list and placement map from a fresh read
   *  model so nested `Beverage.cellar` (including `cellarId`) costs 0 reads. */
  export const rememberForRequest = (
    userId: UserId,
    wines: readonly OwnedBeverage[],
    bottles: readonly CellarBottle[],
    knownCellars: readonly Cellar[],
  ) => {
    repository.rememberKnownPlacements(wines, bottles)
    memoizedPerRequest(`cellar:list:${userId}`, () => Promise.resolve([...knownCellars]))
  }

  // The cellar a caller designates, or the primary one when they name none — what
  // every client did before there could be several.
  export const byId = async (userId: UserId, cellarId?: CellarIdType) => {
    const all = await cellars(userId)
    const cellar = cellarId === undefined ? all[0] : all.find(({ id }) => id === cellarId)
    return cellar ?? ('not-found' as const)
  }

  // The cellar a bottle stands in, from the viewer's household (see
  // effectiveCellarId).
  export const holding = async (userId: UserId, bottle: CellarBottle) => {
    const all = await cellars(userId)
    const id = effectiveCellarId(bottle, new Set(all.map(({ id }) => id)), all[0].id)
    return all.find((cellar) => cellar.id === id) ?? all[0]
  }

  export const cellarOf = async (userId: UserId, bottle: CellarBottle) =>
    (await holding(userId, bottle)).id

  // The primary cellar's grid, as it was the only one before.
  export const config = async (userId: UserId) => {
    const { rows, cols, zones } = (await cellars(userId))[0]
    return { rows, cols, zones }
  }

  // A cellar's dimensions and how many of its slots are filled (server-side count,
  // never a bottle scan).
  export const info = async (userId: UserId, cellarId?: CellarIdType) => {
    const cellar = await byId(userId, cellarId)
    if (cellar === 'not-found') return 'not-found' as const
    return withUsage(cellar, await placedCount(userId, cellar.id))
  }

  // Per-cellar bottle counts computed via Firestore server-side `.count()`
  // aggregations (0 bottle documents read). Reuses the in-memory bottle scan if
  // it already ran in this request. Primary count is `total - sum(secondaries)`
  // so legacy or stray bottles without a matching cellarId are always included.
  const countsByCellar = (userId: UserId): Promise<Map<CellarIdType, number>> =>
    memoizedPerRequest(`cellar:counts:${userId}`, async () => {
      if (isInRequestCache(projectedCacheKey(userId))) {
        const snapshot = await projected(userId)
        const counts = new Map<CellarIdType, number>(snapshot.cellars.map((c) => [c.id, 0]))
        for (const bottle of snapshot.bottles)
          counts.set(bottle.cellarId, (counts.get(bottle.cellarId) ?? 0) + 1)
        return counts
      }
      const [all, scope] = await Promise.all([cellars(userId), HouseholdQuery.cellarScope(userId)])
      if (repository.isAllLoadedForUsers(scope.memberIds)) {
        const bottles = await placedBottles(userId)
        const counts = new Map<CellarIdType, number>(all.map((c) => [c.id, 0]))
        for (const bottle of bottles)
          counts.set(bottle.cellarId, (counts.get(bottle.cellarId) ?? 0) + 1)
        return counts
      }
      const secondaries = all.slice(1)
      const [total, ...secondaryCounts] = await Promise.all([
        repository.countByUsers(scope.memberIds),
        ...secondaries.map((c) => repository.countByCellarForUsers(scope.memberIds, c.id)),
      ])
      const counts = new Map<CellarIdType, number>()
      let secondarySum = 0
      secondaries.forEach((c, index) => {
        const n = secondaryCounts[index] ?? 0
        counts.set(c.id, n)
        secondarySum += n
      })
      counts.set(all[0].id, Math.max(0, total - secondarySum))
      return counts
    })

  // How many bottles stand in one cellar of the household, via server-side
  // aggregation (0 bottle documents read).
  export const placedCount = async (userId: UserId, cellarId: CellarIdType) =>
    (await countsByCellar(userId)).get(cellarId) ?? 0

  // Targeted check for a single secondary cellar's bottle count (1 aggregate read).
  export const secondaryCount = async (userId: UserId, cellarId: CellarIdType) => {
    const scope = await HouseholdQuery.cellarScope(userId)
    return repository.countByCellarForUsers(scope.memberIds, cellarId)
  }

  // The rank a bottle entering an open cellar takes.
  export const nextRankIn = async (userId: UserId, cellarId: CellarIdType) => {
    const scope = await HouseholdQuery.cellarScope(userId)
    const { row, col } = nextRank(await repository.findByCellarForUsers(scope.memberIds, cellarId))
    return { row: CellarRow(row), col: CellarCol(col) }
  }

  // The bottle standing at `(row, col)` in one cellar, if any (a slotless one stands
  // in no slot) — targeted query on the (userId, row, col) index instead of scanning
  // the entire cellar.
  export const occupantAt = async (
    userId: UserId,
    cellarId: CellarIdType,
    row: CellarBottle['row'],
    col: CellarBottle['col'],
  ): Promise<(CellarBottle & { cellarId: CellarIdType }) | undefined> => {
    const [all, scope] = await Promise.all([cellars(userId), HouseholdQuery.cellarScope(userId)])
    const candidates = await repository.findByPositionForUsers(scope.memberIds, row, col)
    const ids = new Set(all.map(({ id }) => id))
    for (const bottle of candidates) {
      if (bottle.slotless) continue
      const effective = effectiveCellarId(bottle, ids, all[0].id)
      if (effective === cellarId) return { ...bottle, cellarId: effective }
    }
    return undefined
  }

  const withWines = async (
    userId: UserId,
    scope: CellarScope,
    bottles: (CellarBottle & { cellarId: CellarIdType })[],
  ): Promise<PlacedBottleWithWine[]> => {
    if (bottles.length === 0) return []
    const wines = await BeverageQuery.byBeverageIdsForUsers(
      scope.memberIds,
      bottles.map(({ beverageId }) => beverageId),
    )
    const beverageMap = keyBy(wines, 'id')
    return bottles.map((bottle) => {
      const wine = beverageMap[bottle.beverageId]
      if (!wine) {
        const at = `${bottle.row},${bottle.col}`
        throw new Error(`Beverage ${bottle.beverageId} not found for bottle at ${at}`)
      }
      return { ...bottleView(bottle), wine, owner: ownerOf(bottle, userId, scope) }
    })
  }

  // Every bottle standing in any cellar of the household, joined with its wine and
  // tagged with its owner — what the dashboard sums, sorts and dates. The wines are
  // loaded by id (one read per bottle), never through a library scan: a placed
  // bottle's wine always belongs to a household member, so the keyed batch holds.
  export const householdBottlesWithWine = async (
    userId: UserId,
  ): Promise<PlacedBottleWithWine[]> => {
    const [scope, bottles] = await Promise.all([
      HouseholdQuery.cellarScope(userId),
      placedBottles(userId),
    ])
    return withWines(userId, scope, bottles)
  }

  // Every cuvée standing in the household's cellars, or in one of them, its
  // bottles located: what the cave screen shows, one card per wine. Filters to the
  // requested cellar before loading beverage documents (and queries only that cellar
  // directly for a secondary cellar), so opening one cellar never pays reads for the
  // others. A page follows the cuvée named by `after`; `search` keeps the cuvées
  // whose every word is found (see cuveeMatches).
  export const cuvees = async (
    userId: UserId,
    {
      cellarId,
      search,
      limit,
      after,
    }: { cellarId?: CellarIdType; search?: string; limit: number; after?: string },
  ) => {
    const [all, scope] = await Promise.all([cellars(userId), HouseholdQuery.cellarScope(userId)])
    const target = cellarId !== undefined ? all.find(({ id }) => id === cellarId) : undefined
    if (cellarId !== undefined && !target) return 'not-found' as const

    let scoped: (CellarBottle & { cellarId: CellarIdType })[]
    if (target && !target.isPrimary && !repository.isAllLoadedForUsers(scope.memberIds)) {
      const inCellar = await repository.findByCellarForUsers(scope.memberIds, target.id)
      scoped = inCellar.map((bottle) => ({ ...bottle, cellarId: target.id }))
    } else {
      const placed = await placedBottles(userId)
      scoped = target ? placed.filter((bottle) => bottle.cellarId === target.id) : placed
    }

    const bottles = await withWines(userId, scope, scoped)
    const names = new Map(all.flatMap(({ id, name }) => (name ? [[id, name as string]] : [])))
    const matching = cuveesOf(
      bottles,
      all.map(({ id }) => id),
    ).filter((cuvee) => !search || cuveeMatches(cuvee, search, names))
    const start = after ? matching.findIndex(({ key }) => key === after) + 1 : 0
    return { items: matching.slice(start, start + limit), hasMore: start + limit < matching.length }
  }

  // Where every bottle of a wine stands, across the household's cellars: the
  // stock the wine's page shows. Empty once the bottle has left the cellar.
  // Checks this bottle's placement first (short-circuiting unplaced wines at no
  // scan cost), then narrows via `searchIndex` so opening one wine sheet reads
  // only that cuvée's bottles instead of scanning the entire household cellar.
  export const cuveeSlots = async (
    userId: UserId,
    beverageId: BeverageId,
    knownBeverage?: Beverage,
  ) => {
    const scope = await HouseholdQuery.cellarScope(userId)
    if (repository.isAllLoadedForUsers(scope.memberIds)) {
      const [all, bottles] = await Promise.all([cellars(userId), householdBottlesWithWine(userId)])
      const own = bottles.find((bottle) => bottle.beverageId === beverageId)
      if (!own) return []
      const cuvee = cuveesOf(
        bottles,
        all.map(({ id }) => id),
      ).find(({ slots }) => slots.some((slot) => slot.beverageId === beverageId))
      return cuvee?.slots ?? []
    }

    const ownPlacement = knownBeverage
      ? (
          await repository.findManyByExactIds([
            { id: knownBeverage.id, userId: knownBeverage.userId },
          ])
        )[0]
      : await repository.findByForUsers(scope.memberIds, beverageId)
    if (!ownPlacement) return []

    const target =
      knownBeverage ??
      (await BeverageQuery.byBeverageIdsForUsers([ownPlacement.userId], [beverageId]))[0]
    if (!target) return []

    const term = cuveeSearchTerm(target)
    const [all, candidates] = await Promise.all([
      cellars(userId),
      Promise.all(
        scope.memberIds.map((memberId) => BeverageQuery.bySearchTerms(memberId, [term])),
      ).then((lists) => lists.flat()),
    ])

    // Unindexed fixtures (e.g. direct test seeds without searchIndex) will not
    // surface the target itself under its own term; fall back to the full scan
    // rather than dropping sibling bottles.
    if (!candidates.some((wine) => wine.id === beverageId)) {
      const bottles = await householdBottlesWithWine(userId)
      const cuvee = cuveesOf(
        bottles,
        all.map(({ id }) => id),
      ).find(({ slots }) => slots.some((slot) => slot.beverageId === beverageId))
      return cuvee?.slots ?? []
    }

    const targetKey = sameWineKey(target)
    const matching = candidates.filter((wine) => sameWineKey(wine) === targetKey)
    const placements = await repository.findManyByExactIds(matching)
    const beverageById = keyBy(matching, 'id')
    const cellarIds = new Set(all.map(({ id }) => id))
    const placed: PlacedBottleWithWine[] = placements.flatMap((bottle) => {
      const wine = beverageById[bottle.beverageId]
      if (!wine) return []
      const cellarId = effectiveCellarId(bottle, cellarIds, all[0].id)
      return [
        { ...bottleView({ ...bottle, cellarId }), wine, owner: ownerOf(bottle, userId, scope) },
      ]
    })
    const cuvee = cuveesOf(
      placed,
      all.map(({ id }) => id),
    ).find(({ slots }) => slots.some((slot) => slot.beverageId === beverageId))
    return cuvee?.slots ?? []
  }

  // Every placed bottle in the viewer's household, whatever its cellar — the wine
  // list and search widen to a housemate's bottle through it. Degenerates to the
  // viewer's own bottles (same memoized scan) when solo.
  export const householdPlacements = async (userId: UserId) => {
    const scope = await HouseholdQuery.cellarScope(userId)
    return (await repository.findAllByUsers(scope.memberIds)).map(bottleView)
  }

  // Raw bottle records (no grid labels) — the read half of an account export.
  export const allRecords = async (userId: UserId) => repository.findAllByUser(userId)

  // One page of a cellar's grid in (row, col) order, each bottle joined with its
  // wine and tagged with its owner. Uses Firestore cursor pagination (`limit+1`
  // reads on the `(userId, row, col)` or `(userId, cellarId, row, col)` index):
  // - Single cellar: all bottles belong to it, paged directly on `(userId, row, col)`.
  // - Secondary cellar: every bottle carries that exact `cellarId`, paged directly.
  // - Primary cellar with secondaries: paged directly when all primary bottles
  //   carry `primary.id` (verified via 1 count), falling back to full normalization
  //   only if stray bottles from a former household exist.
  export const bottlesPage = async (
    userId: UserId,
    { limit, after, cellarId }: { limit: number; after?: BeverageId; cellarId?: CellarIdType },
  ) => {
    const [all, scope] = await Promise.all([cellars(userId), HouseholdQuery.cellarScope(userId)])
    const cellar = cellarId === undefined ? all[0] : all.find(({ id }) => id === cellarId)
    if (!cellar) return 'not-found' as const

    let page: (CellarBottle & { cellarId: CellarIdType })[]
    let hasMore: boolean
    if (all.length === 1) {
      const result = await repository.findBottlesPageForUsers(scope.memberIds, { limit, after })
      page = result.bottles.map((bottle) => ({ ...bottle, cellarId: cellar.id }))
      hasMore = result.hasMore
    } else if (!cellar.isPrimary) {
      const result = await repository.findBottlesPageByCellarForUsers(scope.memberIds, cellar.id, {
        limit,
        after,
      })
      page = result.bottles.map((bottle) => ({ ...bottle, cellarId: cellar.id }))
      hasMore = result.hasMore
    } else {
      const [expected, tagged] = await Promise.all([
        placedCount(userId, cellar.id),
        repository.countByCellarForUsers(scope.memberIds, cellar.id),
      ])
      if (tagged === expected) {
        const result = await repository.findBottlesPageByCellarForUsers(
          scope.memberIds,
          cellar.id,
          { limit, after },
        )
        page = result.bottles.map((bottle) => ({ ...bottle, cellarId: cellar.id }))
        hasMore = result.hasMore
      } else {
        const placed = await placedBottles(userId)
        const inGrid = sortBy(
          placed.filter((bottle) => bottle.cellarId === cellar.id),
          ({ row }) => row,
          ({ col }) => col,
        )
        const start = after ? inGrid.findIndex(({ beverageId }) => beverageId === after) + 1 : 0
        page = inGrid.slice(start, start + limit)
        hasMore = start + limit < inGrid.length
      }
    }

    const wines = await BeverageQuery.byBeverageIdsForUsers(
      scope.memberIds,
      page.map(({ beverageId }) => beverageId),
    )
    const beverageMap = keyBy(wines, 'id')
    const items = page
      .filter(({ beverageId }) => beverageMap[beverageId])
      .map((bottle) => ({
        ...bottleView(bottle),
        wine: beverageMap[bottle.beverageId],
        owner: ownerOf(bottle, userId, scope),
      }))
    return { items, hasMore }
  }

  // Cellar placements for a page of wines, each read at its owner's exact slot —
  // the shared-cellar loader. A bottle lives under `${owner}_${beverageId}`, so a
  // housemate's wine resolves its placement with no household scan and no waste.
  export const placementsByOwnedBeverages = async (wines: OwnedBeverage[]) =>
    (await repository.findManyByExactIds(wines)).map(bottleView)

  // The household's bottles standing in one cellar, each carrying that cellar.
  // For a secondary cellar (whose bottles always carry `cellarId`), queries
  // only that cellar directly instead of scanning every household cellar.
  export const bottlesIn = async (userId: UserId, cellarId: CellarIdType) => {
    const [all, scope] = await Promise.all([cellars(userId), HouseholdQuery.cellarScope(userId)])
    const target = all.find(({ id }) => id === cellarId)
    if (target && !target.isPrimary && !repository.isAllLoadedForUsers(scope.memberIds)) {
      const inCellar = await repository.findByCellarForUsers(scope.memberIds, target.id)
      return inCellar.map((bottle) => ({ ...bottle, cellarId: target.id }))
    }
    return (await placedBottles(userId)).filter((bottle) => bottle.cellarId === cellarId)
  }

  export const suggestPosition = async (userId: UserId, cellarId?: CellarIdType) => {
    const cellar = await byId(userId, cellarId)
    if (cellar === 'not-found') return 'not-found' as const
    if (cellar.layout === 'open') return 'no-slots' as const
    const slot = firstFreeSlot(await bottlesIn(userId, cellar.id), cellar.rows, cellar.cols)
    if (!slot) return 'cellar-full' as const
    const row = CellarRow(slot.row)
    const col = CellarCol(slot.col)
    return {
      cellarId: cellar.id,
      row,
      col,
      rowLabel: CellarRow.toLabel(row),
      colLabel: CellarCol.toLabel(col),
    }
  }

  // Every bottle of the household with the cellar it actually stands in, written
  // onto it: past this point a bottle's `cellarId` is never stale nor absent.
  // Starts reading the bottles as soon as the scope resolves, in parallel with
  // loading the household's cellar configs — removes a sequential round trip.
  const placedBottles = async (userId: UserId) => {
    const [all, bottles] = await Promise.all([
      cellars(userId),
      HouseholdQuery.cellarScope(userId).then((scope) =>
        repository.findAllByUsers(scope.memberIds),
      ),
    ])
    const ids = new Set(all.map(({ id }) => id))
    return bottles.map((bottle) => ({
      ...bottle,
      cellarId: effectiveCellarId(bottle, ids, all[0].id),
    }))
  }

  // Read model for the cellar screens (`CellarOverview`, `CellarCuvees`,
  // `CellarGrid`, `CellarBottles`): two keyed reads (projection + scope stamp)
  // when fresh, otherwise computes the full cellar snapshot once, stores it
  // gzipped, and hydrates the per-request tasting & bottle caches so nested
  // `Beverage.consumption` / `Beverage.cellar` resolvers cost 0 extra reads.
  export const projected = (userId: UserId, now: Date = new Date()): Promise<CellarViewSnapshot> =>
    memoizedPerRequest(projectedCacheKey(userId), async () => {
      const scopeKey = await configKey(userId)
      const { projection, stamp } = await repository.findProjectionAndStamp(scopeKey, userId)
      const fresh =
        projection &&
        projection.shape === CELLAR_PROJECTION_SHAPE &&
        (!stamp || projection.builtAt.getTime() > stamp.changedAt.getTime())
      if (fresh) {
        const snapshot = unpackSnapshot(projection.payload)
        hydrateFromSnapshot(userId, snapshot)
        return snapshot
      }
      const rebuildKey = repository.projectionId(scopeKey, userId)
      const existing = inFlightRebuilds.get(rebuildKey)
      if (existing) {
        const snapshot = await existing
        hydrateFromSnapshot(userId, snapshot)
        return snapshot
      }
      // Taken BEFORE the first read of the rebuild so a concurrent mutation
      // stamping at or after this instant invalidates our write.
      const builtAt = now
      const pending = (async (): Promise<CellarViewSnapshot> => {
        const [all, bottles] = await Promise.all([
          cellars(userId),
          householdBottlesWithWine(userId),
        ])
        const beverageIds = uniq(bottles.map(({ beverageId }) => beverageId))
        const tastings =
          beverageIds.length === 0 ? [] : await TastingQuery.byBeverageIds(userId, beverageIds)
        const snapshot: CellarViewSnapshot = { cellars: all, bottles, tastings }
        const payload = packSnapshot(snapshot)
        if (Buffer.byteLength(payload, 'utf8') <= MAX_PROJECTION_BYTES) {
          await CellarCommand.saveProjection({
            userId,
            scopeKey,
            builtAt,
            shape: CELLAR_PROJECTION_SHAPE,
            payload,
          })
        }
        return snapshot
      })()
      inFlightRebuilds.set(rebuildKey, pending)
      try {
        const snapshot = await pending
        hydrateFromSnapshot(userId, snapshot)
        return snapshot
      } finally {
        if (inFlightRebuilds.get(rebuildKey) === pending) inFlightRebuilds.delete(rebuildKey)
      }
    })

  const hydrateFromSnapshot = (userId: UserId, snapshot: CellarViewSnapshot) => {
    repository.rememberProjectedBottles(snapshot.bottles)
    const beverageIds = uniq(snapshot.bottles.map(({ beverageId }) => beverageId))
    TastingQuery.rememberForRequest(userId, beverageIds, snapshot.tastings)
  }

  export const projectedCellars = async (userId: UserId): Promise<Cellar[]> =>
    (await projected(userId)).cellars

  export const projectedInfo = async (userId: UserId, cellarId?: CellarIdType) => {
    const snapshot = await projected(userId)
    const cellar =
      cellarId === undefined
        ? snapshot.cellars[0]
        : snapshot.cellars.find(({ id }) => id === cellarId)
    if (!cellar) return 'not-found' as const
    const placed = snapshot.bottles.filter((bottle) => bottle.cellarId === cellar.id).length
    return withUsage(cellar, placed)
  }

  export const projectedCuvees = async (
    userId: UserId,
    {
      cellarId,
      search,
      limit,
      after,
    }: { cellarId?: CellarIdType; search?: string; limit: number; after?: string },
  ) => {
    const snapshot = await projected(userId)
    const target =
      cellarId !== undefined ? snapshot.cellars.find(({ id }) => id === cellarId) : undefined
    if (cellarId !== undefined && !target) return 'not-found' as const
    const scoped = target
      ? snapshot.bottles.filter((bottle) => bottle.cellarId === target.id)
      : snapshot.bottles
    const names = new Map(
      snapshot.cellars.flatMap(({ id, name }) => (name ? [[id, name as string]] : [])),
    )
    const matching = cuveesOf(
      scoped,
      snapshot.cellars.map(({ id }) => id),
    ).filter((cuvee) => !search || cuveeMatches(cuvee, search, names))
    const start = after ? matching.findIndex(({ key }) => key === after) + 1 : 0
    return { items: matching.slice(start, start + limit), hasMore: start + limit < matching.length }
  }

  export const projectedBottlesPage = async (
    userId: UserId,
    { limit, after, cellarId }: { limit: number; after?: BeverageId; cellarId?: CellarIdType },
  ) => {
    const snapshot = await projected(userId)
    const cellar =
      cellarId === undefined
        ? snapshot.cellars[0]
        : snapshot.cellars.find(({ id }) => id === cellarId)
    if (!cellar) return 'not-found' as const
    const inGrid = sortBy(
      snapshot.bottles.filter((bottle) => bottle.cellarId === cellar.id),
      ({ row }) => row,
      ({ col }) => col,
    )
    const start = after ? inGrid.findIndex(({ beverageId }) => beverageId === after) + 1 : 0
    return {
      items: inGrid.slice(start, start + limit),
      hasMore: start + limit < inGrid.length,
    }
  }

  export const projectedSuggestPosition = async (userId: UserId, cellarId?: CellarIdType) => {
    const snapshot = await projected(userId)
    const cellar =
      cellarId === undefined
        ? snapshot.cellars[0]
        : snapshot.cellars.find(({ id }) => id === cellarId)
    if (!cellar) return 'not-found' as const
    if (cellar.layout === 'open') return 'no-slots' as const
    const inCellar = snapshot.bottles.filter((bottle) => bottle.cellarId === cellar.id)
    const slot = firstFreeSlot(inCellar, cellar.rows, cellar.cols)
    if (!slot) return 'cellar-full' as const
    const row = CellarRow(slot.row)
    const col = CellarCol(slot.col)
    return {
      cellarId: cellar.id,
      row,
      col,
      rowLabel: CellarRow.toLabel(row),
      colLabel: CellarCol.toLabel(col),
    }
  }

  const withUsage = (cellar: Cellar, placedCount: number) => ({
    ...cellar,
    capacity: slotCount(cellar),
    placedCount,
  })
}
