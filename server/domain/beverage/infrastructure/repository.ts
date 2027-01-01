import type { FirestoreDataConverter, WriteBatch } from 'firebase-admin/firestore'
import { uniq } from 'lodash-es'
import { wineDetails } from '~/domain/beverage/business-rules'
import type {
  Beverage,
  BeverageId,
  BeverageStoredSort,
  LibraryProjection,
  LibraryStamp,
  SortOrder,
} from '~/domain/beverage/types'
import type { UserId } from '~/domain/shared/types'
import { db } from '~/system/firebase'
import { evictFromRequestCache, memoizedPerRequest } from '~/system/request-cache'
import { compositeId, deleteAllOwnedBy, genericDataConverter } from '~/utils/firestore'

// Storage-only sort keys written alongside every beverage so Firestore's
// `orderBy` keeps documents missing an optional field (`null` is indexed and
// ordered by Firestore, whereas absent/undefined fields are dropped). Stripped
// on read so domain types never carry `null` or internal storage fields.
export type BeverageSortKeys = {
  vintage: number | null
  region: string | null
  color: string | null
  price: number | null
}

export const sortKeysOf = (beverage: Beverage): BeverageSortKeys => {
  const details = wineDetails(beverage)
  return {
    vintage: details?.vintage ?? null,
    region: beverage.region ?? null,
    color: details?.color ?? null,
    price: beverage.purchase?.price ?? null,
  }
}

const baseConverter = genericDataConverter<Beverage>()
const beverageConverter: FirestoreDataConverter<Beverage> = {
  toFirestore: (beverage: Beverage) => ({
    ...baseConverter.toFirestore(beverage),
    _sort: sortKeysOf(beverage),
  }),
  fromFirestore: (snapshot) => {
    const raw = baseConverter.fromFirestore(snapshot) as Beverage & { _sort?: unknown }
    if ('_sort' in raw) {
      const { _sort: _ignored, ...clean } = raw
      return clean as Beverage
    }
    return raw
  },
}

const beverages = () => db().collection('beverages').withConverter(beverageConverter)

const projections = () =>
  db().collection('library-projections').withConverter(genericDataConverter<LibraryProjection>())

const stamps = () =>
  db().collection('library-stamps').withConverter(genericDataConverter<LibraryStamp>())

export const projectionId = (scopeKey: string, userId: UserId) => compositeId(scopeKey, userId)

export const findProjectionAndStamp = async (
  scopeKey: string,
  userId: UserId,
): Promise<{ projection?: LibraryProjection; stamp?: LibraryStamp }> => {
  const [projSnap, stampSnap] = await db().getAll(
    projections().doc(projectionId(scopeKey, userId)),
    stamps().doc(scopeKey),
  )
  return {
    projection: projSnap.data() as LibraryProjection | undefined,
    stamp: stampSnap.data() as LibraryStamp | undefined,
  }
}

export const saveProjection = async (projection: LibraryProjection): Promise<void> => {
  await projections().doc(projectionId(projection.scopeKey, projection.userId)).set(projection)
}

export const saveStamp = async (stamp: LibraryStamp): Promise<void> => {
  await stamps().doc(stamp.scopeKey).set(stamp)
}

export const removeProjectionsForUser = async (
  userId: UserId,
  soloScopeKey: string,
): Promise<void> => {
  await deleteAllOwnedBy(projections(), userId, [stamps().doc(soloScopeKey)])
}

// The Firestore field each sort option orders by. Optional fields route through
// `_sort.*` (which always holds a value or explicit `null`) so cursor pagination
// never drops beverages missing a vintage, region, color, or price.
const sortField = (sort: BeverageStoredSort) =>
  sort === 'price'
    ? '_sort.price'
    : sort === 'vintage'
      ? '_sort.vintage'
      : sort === 'color'
        ? '_sort.color'
        : sort === 'region'
          ? '_sort.region'
          : sort

// `cursor` is the wine the page resumed after, when it still exists: a caller
// merging other owners' wines into the page places them relative to it.
export type BeveragePage = { beverages: Beverage[]; hasMore: boolean; cursor?: Beverage }
export type PageArgs = {
  limit: number
  after?: BeverageId
  sort: BeverageStoredSort
  order: SortOrder
}

const allCacheKey = (userId: UserId) => `beverages:all:${userId}`
const DOC_MAP_KEY = 'beverages:docMap'

// Per-request map of in-flight and resolved beverage reads by id. Overlapping
// sections in one request (dashboard bottles + journal + lastExit + favorites,
// or cellar bottles + journal) share one keyed read per unique wine instead of
// fetching the same document two or three times.
const docMap = () =>
  memoizedPerRequest(DOC_MAP_KEY, () => new Map<BeverageId, Promise<Beverage | undefined>>())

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

// Every write of a wine drops all the request remembers of it.
const forget = (userId: UserId, id: BeverageId) => {
  docMap().delete(id)
  evictFromRequestCache(allCacheKey(userId))
}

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

export const findBy = async (userId: UserId, id: BeverageId): Promise<Beverage | undefined> => {
  const data = await findById(id)
  return data && data.userId === userId ? data : undefined
}

// Fetch a beverage without the owner guard — the caller authorizes the viewer
// (owner or a household member) before exposing it.
export const findById = (id: BeverageId): Promise<Beverage | undefined> => {
  const map = docMap()
  const cached = map.get(id)
  if (cached) return cached
  const loading = beverages()
    .doc(id)
    .get()
    .then((doc) => doc.data())
  map.set(id, loading)
  return loading
}

// Batch-load a page of beverages owned by any of the given members (a household's
// shared-cellar wines). The member set always comes from the household scope,
// never from client input, so this is a controlled widening of the owner guard.
export const findManyByBeverageIdsForUsers = async (
  memberIds: UserId[],
  beverageIds: BeverageId[],
): Promise<Beverage[]> => {
  const owners = new Set(memberIds)
  return (await findManyByIds(beverageIds)).filter(({ userId }) => owners.has(userId))
}

// The same without the owner guard: the caller settles what each wine's owner
// means before anything of it is shown or written. Deduplicates ids and reuses any
// read already in flight or resolved in this request so concurrent sections never
// bill or wait for the same wine twice.
export const findManyByIds = async (beverageIds: BeverageId[]): Promise<Beverage[]> => {
  const uniqueIds = uniq(beverageIds)
  if (uniqueIds.length === 0) return []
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
        batch.then((found) => found.get(id)),
      )
  }
  const resolved = await Promise.all(
    uniqueIds.map((id) => map.get(id) ?? Promise.resolve(undefined)),
  )
  return resolved.filter((beverage): beverage is Beverage => beverage !== undefined)
}

// One page of beverages ordered by the chosen field. Reads limit+1 docs to know
// if a next page exists, then trims. All six sort fields are present on every
// stored beverage (timestamps on the doc, optional fields as value-or-null under
// `_sort.*`). The cursor may be another member's wine: Firestore resumes after
// its position (sort value, then id), whoever owns it.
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

// The owner's latest added beverages, newest first: exactly `limit` docs.
export const findLatestByUser = async (userId: UserId, limit: number): Promise<Beverage[]> => {
  const snap = await beverages()
    .where('userId', '==', userId)
    .orderBy('createdAt', 'desc')
    .limit(limit)
    .get()
  const docs = snap.docs.map((doc) => doc.data())
  rememberDocs(docs)
  return docs
}

// One cursor-paginated page of an owner's beverages matching a single exact
// `searchIndex` term, ordered by `createdAt` or `updatedAt` — backed by the
// `(userId, searchIndex CONTAINS, createdAt|updatedAt DESC)` composite indexes.
export const findPageByTerm = async (
  ownerId: UserId,
  term: string,
  args: PageArgs,
): Promise<BeveragePage> => {
  let query = beverages()
    .where('userId', '==', ownerId)
    .where('searchIndex', 'array-contains', term)
    .orderBy(sortField(args.sort), args.order)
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

// Cheap 1-doc probe used only if a `_sort.*` page-1 query returns 0 docs (e.g.
// during the brief deploy window before migration 0009 has backfilled `_sort`).
export const hasAnyByUser = async (userId: UserId): Promise<boolean> => {
  const snap = await beverages().where('userId', '==', userId).select().limit(1).get()
  return snap.docs.length > 0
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

// Every bottle standing in a cellar, all accounts together: the nightly price pass.
export const findAllInCellars = async (): Promise<Beverage[]> => {
  const snap = await beverages().where('searchIndex', 'array-contains', 'incellar').get()
  return snap.docs.map((doc) => doc.data())
}

export const save = async (beverage: Beverage, batch?: WriteBatch): Promise<Beverage> => {
  const ref = beverages().doc(beverage.id)
  if (batch) batch.set(ref, beverage)
  else await ref.set(beverage)
  forget(beverage.userId, beverage.id)
  return beverage
}

export const remove = async (userId: UserId, id: BeverageId, batch?: WriteBatch): Promise<void> => {
  const ref = beverages().doc(id)
  if (batch) batch.delete(ref)
  else await ref.delete()
  forget(userId, id)
}

export const removeAllByUser = async (userId: UserId): Promise<void> => {
  await deleteAllOwnedBy(beverages(), userId)
  evictFromRequestCache(DOC_MAP_KEY)
  evictFromRequestCache(allCacheKey(userId))
}
