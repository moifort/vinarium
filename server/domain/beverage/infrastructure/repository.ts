import type { WriteBatch } from 'firebase-admin/firestore'
import { uniq } from 'lodash-es'
import type { Beverage, BeverageId, BeverageSort, SortOrder } from '~/domain/beverage/types'
import type { UserId } from '~/domain/shared/types'
import { db } from '~/system/firebase'
import { evictFromRequestCache, memoizedPerRequest } from '~/system/request-cache'
import { deleteInBatches, genericDataConverter } from '~/utils/firestore'

const beverages = () => db().collection('beverages').withConverter(genericDataConverter<Beverage>())

// The beverage document field each sort option maps to. Price lives under the
// purchase sub-object; vintage and color are wine details (nested under `wine`).
const sortField = (sort: BeverageSort) =>
  sort === 'price'
    ? 'purchase.price'
    : sort === 'vintage'
      ? 'wine.vintage'
      : sort === 'color'
        ? 'wine.color'
        : sort

// `cursor` is the wine the page resumed after, when it still exists: a caller
// merging other owners' wines into the page places them relative to it.
export type BeveragePage = { beverages: Beverage[]; hasMore: boolean; cursor?: Beverage }
export type PageArgs = { limit: number; after?: BeverageId; sort: BeverageSort; order: SortOrder }

const allCacheKey = (userId: UserId) => `beverages:all:${userId}`
const DOC_MAP_KEY = 'beverages:docMap'

// Per-request map of in-flight and resolved beverage reads by id. Overlapping
// sections in one request (dashboard bottles + journal + lastExit + favorites,
// or cellar bottles + journal) share one keyed read per unique wine instead of
// fetching the same document two or three times.
const docMap = () =>
  memoizedPerRequest(DOC_MAP_KEY, () => new Map<BeverageId, Promise<Beverage | null>>())

const rememberDocs = (docs: Beverage[]) => {
  const map = docMap()
  for (const doc of docs) map.set(doc.id, Promise.resolve(doc))
}

export const findAllByUser = (userId: UserId): Promise<Beverage[]> =>
  memoizedPerRequest(allCacheKey(userId), async () => {
    const snap = await beverages().where('userId', '==', userId).orderBy('createdAt', 'desc').get()
    const docs = snap.docs.map((doc) => doc.data())
    rememberDocs(docs)
    return docs
  })

// Replace the search terms of one wine. A targeted update, never a full write:
// the caller recomputes the tokens, it does not hold the rest of the document.
export const saveSearchIndex = async (id: BeverageId, tokens: string[]): Promise<void> => {
  await beverages().doc(id).update({ searchIndex: tokens })
  docMap().delete(id)
}

// The owner's wines holding at least one of the terms. Firestore allows a single
// array clause per query, so this is the only condition it carries: everything
// else (the other words, the facets, the housemate visibility rule) is settled
// in memory on the few documents that come back.
export const findBySearchTerms = async (ownerId: UserId, terms: string[]): Promise<Beverage[]> => {
  if (terms.length === 0) return []
  const snap = await beverages()
    .where('userId', '==', ownerId)
    .where('searchIndex', 'array-contains-any', terms)
    .get()
  const docs = snap.docs.map((doc) => doc.data())
  rememberDocs(docs)
  return docs
}

export const findBy = async (userId: UserId, id: BeverageId): Promise<Beverage | null> => {
  const data = await findById(id)
  return data && data.userId === userId ? data : null
}

// Fetch a beverage without the owner guard — the caller authorizes the viewer
// (owner or a household member) before exposing it.
export const findById = (id: BeverageId): Promise<Beverage | null> => {
  const map = docMap()
  const cached = map.get(id)
  if (cached) return cached
  const loading = beverages()
    .doc(id)
    .get()
    .then((doc) => doc.data() ?? null)
  map.set(id, loading)
  return loading
}

// Batch-load a page of beverages owned by any of the given members (a household's
// shared-cellar wines). The member set always comes from the household scope,
// never from client input, so this is a controlled widening of the owner guard.
// Deduplicates ids and reuses any read already in flight or resolved in this
// request so concurrent sections never bill or wait for the same wine twice.
export const findManyByBeverageIdsForUsers = async (
  memberIds: UserId[],
  beverageIds: BeverageId[],
): Promise<Beverage[]> => {
  const uniqueIds = uniq(beverageIds)
  if (uniqueIds.length === 0) return []
  const owners = new Set(memberIds)
  const map = docMap()
  const missing = uniqueIds.filter((id) => !map.has(id))
  if (missing.length > 0) {
    const refs = missing.map((id) => beverages().doc(id))
    const batch = db()
      .getAll(...refs)
      .then((snaps) => {
        const found = new Map<BeverageId, Beverage>()
        for (const snap of snaps) {
          const data = snap.data() as Beverage | undefined
          if (data) found.set(data.id, data)
        }
        return found
      })
    for (const id of missing)
      map.set(
        id,
        batch.then((found) => found.get(id) ?? null),
      )
  }
  const resolved = await Promise.all(uniqueIds.map((id) => map.get(id) ?? Promise.resolve(null)))
  return resolved.filter(
    (beverage): beverage is Beverage => beverage !== null && owners.has(beverage.userId),
  )
}

// One page of beverages ordered by the chosen field. Reads limit+1 docs to know
// if a next page exists, then trims. Nullable sort fields (vintage/region/color/
// price) drop beverages missing that field — expected Firestore orderBy behaviour.
// The cursor may be another member's wine: Firestore resumes after its position
// (sort value, then id), whoever owns it.
export const findPage = async (userId: UserId, args: PageArgs): Promise<BeveragePage> => {
  let query = beverages().where('userId', '==', userId).orderBy(sortField(args.sort), args.order)
  let cursor: Beverage | undefined
  if (args.after) {
    const snapshot = await beverages().doc(args.after).get()
    cursor = snapshot.data()
    if (cursor) docMap().set(cursor.id, Promise.resolve(cursor))
    if (snapshot.exists) query = query.startAfter(snapshot)
  }
  const snap = await query.limit(args.limit + 1).get()
  const docs = snap.docs.map((doc) => doc.data())
  rememberDocs(docs)
  const hasMore = docs.length > args.limit
  return { beverages: hasMore ? docs.slice(0, args.limit) : docs, hasMore, cursor }
}

// The owner's wines carrying one exact term — a facet such as `color:red`. The
// list filters by it at the storage, so a filtered view reads its matches only.
export const findByTerm = async (ownerId: UserId, term: string): Promise<Beverage[]> => {
  const snap = await beverages()
    .where('userId', '==', ownerId)
    .where('searchIndex', 'array-contains', term)
    .get()
  const docs = snap.docs.map((doc) => doc.data())
  rememberDocs(docs)
  return docs
}

export const save = async (beverage: Beverage, batch?: WriteBatch): Promise<Beverage> => {
  const ref = beverages().doc(beverage.id)
  if (batch) batch.set(ref, beverage)
  else await ref.set(beverage)
  docMap().delete(beverage.id)
  evictFromRequestCache(allCacheKey(beverage.userId))
  return beverage
}

export const remove = async (id: BeverageId, batch?: WriteBatch): Promise<void> => {
  const ref = beverages().doc(id)
  if (batch) batch.delete(ref)
  else await ref.delete()
  docMap().delete(id)
}

export const removeAllByUser = async (userId: UserId): Promise<void> => {
  const snap = await beverages().where('userId', '==', userId).get()
  await deleteInBatches(snap.docs.map((doc) => doc.ref))
  evictFromRequestCache(DOC_MAP_KEY)
  evictFromRequestCache(allCacheKey(userId))
}
