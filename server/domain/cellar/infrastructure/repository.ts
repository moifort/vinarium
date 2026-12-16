import { FieldPath, type WriteBatch } from 'firebase-admin/firestore'
import { chunk, uniqBy } from 'lodash-es'
import type { BeverageId } from '~/domain/beverage/types'
import type { CellarBottle, CellarId, OwnedBeverage, StoredCellar } from '~/domain/cellar/types'
import type { UserId } from '~/domain/shared/types'
import { db } from '~/system/firebase'
import {
  evictFromRequestCache,
  evictPrefixFromRequestCache,
  isInRequestCache,
  memoizedPerRequest,
} from '~/system/request-cache'
import { deleteInBatches, genericDataConverter } from '~/utils/firestore'

const IN_QUERY_LIMIT = 30

const cellar = () => db().collection('cellar').withConverter(genericDataConverter<CellarBottle>())

// Named for what it held before a household could own several cellars: one grid
// per scope. The primary cellar is still the document keyed by the scope; the
// others live beside it under random ids (see StoredCellar).
const configs = () =>
  db().collection('cellar-configs').withConverter(genericDataConverter<StoredCellar>())

const configCacheKey = (id: string) => `cellar:config:${id}`
const secondaryCacheKey = (scopeKey: string) => `cellar:secondary:${scopeKey}`

// One cellar by id — for a primary cellar, its scope key `hh_<householdId>` or
// `usr_<userId>`. Memoized: every placement and cellarInfo read resolves it.
export const findConfig = (id: string): Promise<StoredCellar | null> =>
  memoizedPerRequest(configCacheKey(id), async () => {
    const doc = await configs().doc(id).get()
    return doc.data() ?? null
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
  if (cellar.scopeKey) evictFromRequestCache(secondaryCacheKey(cellar.scopeKey))
  return cellar
}

// Delete a cellar by id. A no-op if the doc is already gone (idempotent).
export const removeConfig = async (id: string, scopeKey?: string): Promise<void> => {
  await configs().doc(id).delete()
  evictFromRequestCache(configCacheKey(id))
  if (scopeKey) evictFromRequestCache(secondaryCacheKey(scopeKey))
}

const docId = (userId: UserId, beverageId: BeverageId) => `${userId}_${beverageId}`
const allCacheKey = (userId: UserId) => `cellar:all:${userId}`
// A household shares one grid, so its reads are keyed by the whole member set.
// Sorted so the key is stable regardless of member order; a solo scope ([userId])
// collapses to the same key as allCacheKey(userId), sharing that request's cache.
const allUsersCacheKey = (memberIds: UserId[]) => `cellar:all:${[...memberIds].sort().join(',')}`
const DOC_MAP_KEY = 'cellar:docMap'
const ALL_LOADED_USERS_KEY = 'cellar:allLoadedUsers'

const docMap = () =>
  memoizedPerRequest(DOC_MAP_KEY, () => new Map<string, Promise<CellarBottle | null>>())

// Owners whose entire cellar placement set has already been scanned in this
// request: any wine owned by one of them that is absent from `docMap` is known
// not to be placed, costing 0 reads on follow-up loader batches.
const allLoadedUsers = () => memoizedPerRequest(ALL_LOADED_USERS_KEY, () => new Set<UserId>())

const rememberBottles = (bottles: CellarBottle[]) => {
  const map = docMap()
  for (const bottle of bottles)
    map.set(docId(bottle.userId, bottle.beverageId), Promise.resolve(bottle))
}

export const isAllLoadedForUsers = (memberIds: UserId[]): boolean =>
  isInRequestCache(allUsersCacheKey(memberIds))

export const findAllByUser = (userId: UserId): Promise<CellarBottle[]> =>
  memoizedPerRequest(allCacheKey(userId), async () => {
    const snap = await cellar().where('userId', '==', userId).orderBy('createdAt', 'desc').get()
    const bottles = snap.docs.map((doc) => doc.data())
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
    const bottles = snap.docs.map((doc) => doc.data())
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
  const bottles = snap.docs.map((doc) => doc.data())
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

const findCursorSnapshot = async (memberIds: UserId[], after: BeverageId) => {
  if (memberIds.length === 1) {
    const snap = await cellar().doc(docId(memberIds[0], after)).get()
    return snap.exists ? snap : undefined
  }
  const refs = memberIds.map((userId) => cellar().doc(docId(userId, after)))
  const snaps = await db().getAll(...refs)
  return snaps.find((snap) => snap.exists)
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
): Promise<CellarBottle | null> => {
  const refs = memberIds.map((userId) => cellar().doc(docId(userId, beverageId)))
  const snaps = await db().getAll(...refs)
  const found = snaps.map((snap) => snap.data()).find((b): b is CellarBottle => b !== undefined)
  if (found) rememberBottles([found])
  return found ?? null
}

// Bottles for a page of wines read at each wine's owner slot. Reuses the
// per-request doc cache (so searchBeverages, status: IN_CELLAR, and loaders
// never read the same placement twice). For a single missing wine uses a keyed
// doc read; for a batch uses `FieldPath.documentId() in` chunks of 30 so
// Firestore only bills bottles that are actually placed in the cellar.
export const findManyByExactIds = async (wines: OwnedBeverage[]): Promise<CellarBottle[]> => {
  const unique = uniqBy(wines, (wine) => docId(wine.userId, wine.id))
  if (unique.length === 0) return []
  const map = docMap()
  const loadedOwners = allLoadedUsers()
  const missing = unique.filter((wine) => {
    const key = docId(wine.userId, wine.id)
    if (map.has(key)) return false
    if (loadedOwners.has(wine.userId)) {
      map.set(key, Promise.resolve(null))
      return false
    }
    return true
  })
  if (missing.length === 1) {
    const key = docId(missing[0].userId, missing[0].id)
    map.set(
      key,
      cellar()
        .doc(key)
        .get()
        .then((doc) => doc.data() ?? null),
    )
  } else if (missing.length > 1) {
    const missingKeys = missing.map((wine) => docId(wine.userId, wine.id))
    const batch = Promise.all(
      chunk(missingKeys, IN_QUERY_LIMIT).map((slice) =>
        cellar().where(FieldPath.documentId(), 'in', slice).get(),
      ),
    ).then((snaps) => {
      const found = new Map<string, CellarBottle>()
      for (const snap of snaps) {
        for (const doc of snap.docs) {
          const data = doc.data()
          found.set(docId(data.userId, data.beverageId), data)
        }
      }
      return found
    })
    for (const key of missingKeys) {
      map.set(
        key,
        batch.then((found) => found.get(key) ?? null),
      )
    }
  }
  const resolved = await Promise.all(
    unique.map((wine) => map.get(docId(wine.userId, wine.id)) ?? Promise.resolve(null)),
  )
  return resolved.filter((bottle): bottle is CellarBottle => bottle !== null)
}

// Every write drops the memoized bottle scans, counts, and per-doc cache so a
// read after a write in the same request always sees fresh state.
const evictBottleCaches = (key?: string) => {
  evictPrefixFromRequestCache('cellar:all:')
  evictPrefixFromRequestCache('cellar:counts:')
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
  const key = docId(userId, beverageId)
  const ref = cellar().doc(key)
  if (batch) batch.delete(ref)
  else await ref.delete()
  evictBottleCaches(key)
}

export const removeAllByUser = async (userId: UserId): Promise<void> => {
  const snap = await cellar().where('userId', '==', userId).select().get()
  await deleteInBatches(snap.docs.map((doc) => doc.ref))
  evictBottleCaches()
}
