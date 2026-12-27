import type { QueryDocumentSnapshot, WriteBatch } from 'firebase-admin/firestore'
import { uniqBy } from 'lodash-es'
import type { BeverageId } from '~/domain/beverage/types'
import type {
  CellarBottle,
  CellarId,
  CellarProjection,
  CellarStamp,
  OwnedBeverage,
  StoredCellar,
} from '~/domain/cellar/types'
import type { UserId } from '~/domain/shared/types'
import { db } from '~/system/firebase'
import {
  evictFromRequestCache,
  evictPrefixFromRequestCache,
  isInRequestCache,
  memoizedPerRequest,
} from '~/system/request-cache'
import {
  compositeId,
  deleteAllOwnedBy,
  findUnderIdOrLegacy,
  genericDataConverter,
  transactionally,
} from '~/utils/firestore'

const cellar = () => db().collection('cellar').withConverter(genericDataConverter<CellarBottle>())

// Named for what it held before a household could own several cellars: one grid
// per scope. The primary cellar is still the document keyed by the scope; the
// others live beside it under random ids (see StoredCellar).
const configs = () =>
  db().collection('cellar-configs').withConverter(genericDataConverter<StoredCellar>())

const projections = () =>
  db().collection('cellar-projections').withConverter(genericDataConverter<CellarProjection>())

const stamps = () =>
  db().collection('cellar-stamps').withConverter(genericDataConverter<CellarStamp>())

export const projectionId = (scopeKey: string, userId: UserId) => compositeId(scopeKey, userId)

// Read the viewer's cached cellar view and its scope's change stamp in one
// round trip (two keyed doc reads).
export const findProjectionAndStamp = async (
  scopeKey: string,
  userId: UserId,
): Promise<{ projection?: CellarProjection; stamp?: CellarStamp }> => {
  const [projSnap, stampSnap] = await db().getAll(
    projections().doc(projectionId(scopeKey, userId)),
    stamps().doc(scopeKey),
  )
  return {
    projection: projSnap.data() as CellarProjection | undefined,
    stamp: stampSnap.data() as CellarStamp | undefined,
  }
}

export const saveProjection = async (projection: CellarProjection): Promise<void> => {
  await projections().doc(projectionId(projection.scopeKey, projection.userId)).set(projection)
}

export const saveStamp = async (stamp: CellarStamp): Promise<void> => {
  await stamps().doc(stamp.scopeKey).set(stamp)
}

export const removeProjectionsForUser = async (
  userId: UserId,
  soloScopeKey: string,
): Promise<void> => {
  await deleteAllOwnedBy(projections(), userId, [stamps().doc(soloScopeKey)])
}

const configCacheKey = (id: string) => `cellar:config:${id}`
const secondaryCacheKey = (scopeKey: string) => `cellar:secondary:${scopeKey}`

// One cellar by id — for a primary cellar, its scope key `hh_<householdId>` or
// `usr_<userId>`. Memoized: every placement and cellarInfo read resolves it.
export const findConfig = (id: string): Promise<StoredCellar | undefined> =>
  memoizedPerRequest(configCacheKey(id), async () => {
    const doc = await configs().doc(id).get()
    return doc.data()
  })

// The cellars of a scope beyond its primary one. Memoized like the primary.
export const findSecondary = (scopeKey: string): Promise<{ id: string; cellar: StoredCellar }[]> =>
  memoizedPerRequest(secondaryCacheKey(scopeKey), async () => {
    const snap = await configs().where('scopeKey', '==', scopeKey).get()
    return snap.docs.map((doc) => ({ id: doc.id, cellar: doc.data() }))
  })

export const saveConfig = async (
  id: string,
  cellar: StoredCellar,
  batch?: WriteBatch,
): Promise<StoredCellar> => {
  const ref = configs().doc(id)
  if (batch) batch.set(ref, cellar)
  else await ref.set(cellar)
  // Drop the memoized cellars so a read later in the same request sees the write
  // rather than a pre-write miss cached by configureFor's existence check.
  evictFromRequestCache(configCacheKey(id))
  evictPrefixFromRequestCache('cellar:projected:')
  evictPrefixFromRequestCache('cellar:list:')
  if (cellar.scopeKey) evictFromRequestCache(secondaryCacheKey(cellar.scopeKey))
  return cellar
}

// Changes a cellar as it is stored now, in one transaction: a housemate may be
// renaming it while it is resized.
export const reviseConfig = async (
  id: string,
  change: (stored: StoredCellar | undefined) => StoredCellar,
): Promise<StoredCellar> => {
  const ref = configs().doc(id)
  const revised = await transactionally(async (tx) => {
    const changed = change((await tx.get(ref)).data())
    tx.set(ref, changed)
    return changed
  })
  evictFromRequestCache(configCacheKey(id))
  evictPrefixFromRequestCache('cellar:projected:')
  evictPrefixFromRequestCache('cellar:list:')
  if (revised.scopeKey) evictFromRequestCache(secondaryCacheKey(revised.scopeKey))
  return revised
}

// Delete a cellar by id. A no-op if the doc is already gone (idempotent).
export const removeConfig = async (id: string, scopeKey?: string): Promise<void> => {
  await configs().doc(id).delete()
  evictFromRequestCache(configCacheKey(id))
  evictPrefixFromRequestCache('cellar:projected:')
  evictPrefixFromRequestCache('cellar:list:')
  if (scopeKey) evictFromRequestCache(secondaryCacheKey(scopeKey))
}

const docId = (userId: UserId, beverageId: BeverageId) => compositeId(userId, beverageId)
// Read where the current id holds nothing, and removed with it, until the
// migration that moves the bottles has run in production.
const legacyDocId = (userId: UserId, beverageId: BeverageId) => `${userId}_${beverageId}`
const pairOf = (userId: UserId, beverageId: BeverageId) => ({
  id: docId(userId, beverageId),
  legacyId: legacyDocId(userId, beverageId),
})

// A bottle placed again before the migration moved it answers once, as placed
// last: under its current id.
const latestPerBottle = (docs: QueryDocumentSnapshot<CellarBottle>[]): CellarBottle[] => {
  const byKey = new Map<string, CellarBottle>()
  for (const doc of docs) {
    const bottle = doc.data()
    const key = docId(bottle.userId, bottle.beverageId)
    if (!byKey.has(key) || doc.id === key) byKey.set(key, bottle)
  }
  return [...byKey.values()]
}
const allCacheKey = (userId: UserId) => `cellar:all:${userId}`
// A household shares one grid, so its reads are keyed by the whole member set.
// Sorted so the key is stable regardless of member order; a solo scope ([userId])
// collapses to the same key as allCacheKey(userId), sharing that request's cache.
const allUsersCacheKey = (memberIds: UserId[]) => `cellar:all:${[...memberIds].sort().join(',')}`
const DOC_MAP_KEY = 'cellar:docMap'
const ALL_LOADED_USERS_KEY = 'cellar:allLoadedUsers'

const docMap = () =>
  memoizedPerRequest(DOC_MAP_KEY, () => new Map<string, Promise<CellarBottle | undefined>>())

// Owners whose entire cellar placement set has already been scanned in this
// request: any wine owned by one of them that is absent from `docMap` is known
// not to be placed, costing 0 reads on follow-up loader batches.
const allLoadedUsers = () => memoizedPerRequest(ALL_LOADED_USERS_KEY, () => new Set<UserId>())

const rememberBottles = (bottles: CellarBottle[]) => {
  const map = docMap()
  for (const bottle of bottles)
    map.set(docId(bottle.userId, bottle.beverageId), Promise.resolve(bottle))
}

/** Hydrate the per-request bottle doc map from a fresh cellar projection so
 *  nested `Beverage.cellar` lookups on projected bottles cost 0 extra reads. */
export const rememberProjectedBottles = (bottles: CellarBottle[]) => {
  rememberBottles(bottles)
}

/** Hydrate the per-request bottle doc map for an explicit set of wines,
 *  marking unplaced ones as `undefined` so `loaders.cellar` costs 0 reads. */
export const rememberKnownPlacements = (
  wines: readonly OwnedBeverage[],
  bottles: readonly CellarBottle[],
) => {
  const byKey = new Map(bottles.map((b) => [docId(b.userId, b.beverageId), b]))
  const map = docMap()
  for (const wine of wines) {
    const key = docId(wine.userId, wine.id)
    map.set(key, Promise.resolve(byKey.get(key)))
  }
}

export const isAllLoadedForUsers = (memberIds: UserId[]): boolean =>
  isInRequestCache(allUsersCacheKey(memberIds))

export const findAllByUser = (userId: UserId): Promise<CellarBottle[]> =>
  memoizedPerRequest(allCacheKey(userId), async () => {
    const snap = await cellar().where('userId', '==', userId).orderBy('createdAt', 'desc').get()
    const bottles = latestPerBottle(snap.docs)
    rememberBottles(bottles)
    allLoadedUsers().add(userId)
    return bottles
  })

// --- Household-scoped reads -------------------------------------------------
// Each spans a household's members and degenerates to a lone user ([userId])
// when solo, so callers always route through these with cellarScope().

export const findAllByUsers = (memberIds: UserId[]): Promise<CellarBottle[]> =>
  memoizedPerRequest(allUsersCacheKey(memberIds), async () => {
    const snap = await cellar().where('userId', 'in', memberIds).get()
    const bottles = latestPerBottle(snap.docs)
    rememberBottles(bottles)
    const loaded = allLoadedUsers()
    for (const id of memberIds) loaded.add(id)
    return bottles
  })

// Every bottle standing at `(row, col)` across the household's cellars — at
// most MAX_CELLARS docs (typically 0 or 1), backed by the (userId, row, col)
// composite index, never a full cellar scan.
export const findByPositionForUsers = async (
  memberIds: UserId[],
  row: CellarBottle['row'],
  col: CellarBottle['col'],
): Promise<CellarBottle[]> => {
  const snap = await cellar()
    .where('userId', 'in', memberIds)
    .where('row', '==', row)
    .where('col', '==', col)
    .get()
  const bottles = latestPerBottle(snap.docs)
  rememberBottles(bottles)
  return bottles
}

// Aggregation queries: Firestore counts server-side without returning documents.
export const countByUsers = async (memberIds: UserId[]): Promise<number> => {
  const snap = await cellar().where('userId', 'in', memberIds).count().get()
  return snap.data().count
}

export const countByCellarForUsers = async (
  memberIds: UserId[],
  cellarId: CellarId,
): Promise<number> => {
  const snap = await cellar()
    .where('userId', 'in', memberIds)
    .where('cellarId', '==', cellarId)
    .count()
    .get()
  return snap.data().count
}

// Every bottle naming one cellar, a read per bottle: what an open cellar ranks its
// next bottle from.
export const findByCellarForUsers = async (
  memberIds: UserId[],
  cellarId: CellarId,
): Promise<CellarBottle[]> => {
  const snap = await cellar()
    .where('userId', 'in', memberIds)
    .where('cellarId', '==', cellarId)
    .get()
  const bottles = latestPerBottle(snap.docs)
  rememberBottles(bottles)
  return bottles
}

const findCursorSnapshot = async (memberIds: UserId[], after: BeverageId) => {
  const found = await findUnderIdOrLegacy(
    cellar(),
    memberIds.map((userId) => pairOf(userId, after)),
  )
  return found.values().next().value
}

// One page of cellar bottles in grid order (row then col) across the household,
// backed by the (userId, row, col) composite index — O(page) reads.
export const findBottlesPageForUsers = async (
  memberIds: UserId[],
  { limit, after }: { limit: number; after?: BeverageId },
): Promise<{ bottles: CellarBottle[]; hasMore: boolean }> => {
  let query = cellar().where('userId', 'in', memberIds).orderBy('row', 'asc').orderBy('col', 'asc')
  if (after) {
    const cursor = await findCursorSnapshot(memberIds, after)
    if (cursor) query = query.startAfter(cursor)
  }
  const snap = await query.limit(limit + 1).get()
  const bottles = snap.docs.map((doc) => doc.data())
  rememberBottles(bottles)
  const hasMore = bottles.length > limit
  return { bottles: hasMore ? bottles.slice(0, limit) : bottles, hasMore }
}

// One page of a specific cellar's bottles in grid order (row then col), backed
// by the (userId, cellarId, row, col) composite index — O(page) reads.
export const findBottlesPageByCellarForUsers = async (
  memberIds: UserId[],
  cellarId: CellarId,
  { limit, after }: { limit: number; after?: BeverageId },
): Promise<{ bottles: CellarBottle[]; hasMore: boolean }> => {
  let query = cellar()
    .where('userId', 'in', memberIds)
    .where('cellarId', '==', cellarId)
    .orderBy('row', 'asc')
    .orderBy('col', 'asc')
  if (after) {
    const cursor = await findCursorSnapshot(memberIds, after)
    if (cursor) query = query.startAfter(cursor)
  }
  const snap = await query.limit(limit + 1).get()
  const bottles = snap.docs.map((doc) => doc.data())
  rememberBottles(bottles)
  const hasMore = bottles.length > limit
  return { bottles: hasMore ? bottles.slice(0, limit) : bottles, hasMore }
}

// The bottle holding a beverage, whichever member owns it — a getAll probe over
// the composed doc ids (one read per member), never a scan of the grid.
export const findByForUsers = async (
  memberIds: UserId[],
  beverageId: BeverageId,
): Promise<CellarBottle | undefined> => {
  const found = (
    await findUnderIdOrLegacy(
      cellar(),
      memberIds.map((userId) => pairOf(userId, beverageId)),
    )
  )
    .values()
    .next()
    .value?.data()
  if (found) rememberBottles([found])
  return found
}

// Bottles for a page of wines read at each wine's owner slot. Reuses the
// per-request doc cache (so searchBeverages, status: IN_CELLAR, and loaders
// never read the same placement twice). The missing wines go through
// `FieldPath.documentId() in` chunks of 30 so Firestore only bills bottles that
// are actually placed in the cellar.
export const findManyByExactIds = async (wines: OwnedBeverage[]): Promise<CellarBottle[]> => {
  const unique = uniqBy(wines, (wine) => docId(wine.userId, wine.id))
  if (unique.length === 0) return []
  const map = docMap()
  const loadedOwners = allLoadedUsers()
  const missing = unique.filter((wine) => {
    const key = docId(wine.userId, wine.id)
    if (map.has(key)) return false
    if (loadedOwners.has(wine.userId)) {
      map.set(key, Promise.resolve(undefined))
      return false
    }
    return true
  })
  if (missing.length > 0) {
    const batch = findUnderIdOrLegacy(
      cellar(),
      missing.map((wine) => pairOf(wine.userId, wine.id)),
    )
    for (const wine of missing) {
      const key = docId(wine.userId, wine.id)
      map.set(
        key,
        batch.then((found) => found.get(key)?.data()),
      )
    }
  }
  const resolved = await Promise.all(
    unique.map((wine) => map.get(docId(wine.userId, wine.id)) ?? Promise.resolve(undefined)),
  )
  return resolved.filter((bottle): bottle is CellarBottle => bottle !== undefined)
}

// Every write drops the memoized bottle scans, counts, and per-doc cache so a
// read after a write in the same request always sees fresh state.
const evictBottleCaches = (key?: string) => {
  evictPrefixFromRequestCache('cellar:all:')
  evictPrefixFromRequestCache('cellar:counts:')
  evictPrefixFromRequestCache('cellar:projected:')
  evictFromRequestCache(ALL_LOADED_USERS_KEY)
  if (key) docMap().delete(key)
  else evictFromRequestCache(DOC_MAP_KEY)
}

export const save = async (entry: CellarBottle, batch?: WriteBatch): Promise<CellarBottle> => {
  const key = docId(entry.userId, entry.beverageId)
  const ref = cellar().doc(key)
  if (batch) batch.set(ref, entry)
  else await ref.set(entry)
  evictBottleCaches(key)
  return entry
}

export const remove = async (
  userId: UserId,
  beverageId: BeverageId,
  batch?: WriteBatch,
): Promise<void> => {
  // Under the legacy id too, or a bottle the migration had not moved yet would
  // come back.
  const key = docId(userId, beverageId)
  for (const ref of [cellar().doc(key), cellar().doc(legacyDocId(userId, beverageId))]) {
    if (batch) batch.delete(ref)
    else await ref.delete()
  }
  evictBottleCaches(key)
}

export const removeAllByUser = async (userId: UserId): Promise<void> => {
  await deleteAllOwnedBy(cellar(), userId)
  evictBottleCaches()
}
