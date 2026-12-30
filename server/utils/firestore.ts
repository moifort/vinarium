import {
  type CollectionReference,
  type DocumentData,
  type DocumentReference,
  FieldPath,
  type FirestoreDataConverter,
  type QueryDocumentSnapshot,
  type Transaction,
  type WriteBatch,
} from 'firebase-admin/firestore'
import { chunk, uniq } from 'lodash-es'
import type { BeverageId } from '~/domain/beverage/types'
import type { UserId } from '~/domain/shared/types'
import { db } from '~/system/firebase'
import {
  evictFromRequestCache,
  isInRequestCache,
  memoizedManyPerRequest,
  memoizedPerRequest,
} from '~/system/request-cache'

// Generic Firestore converter that preserves type information when reading
// documents and recursively turns Timestamp instances back into JS Date.
// Pattern from https://github.com/moifort/price-it back/src/utils/firestore.ts
export const genericDataConverter = <T extends DocumentData>(): FirestoreDataConverter<T> => ({
  toFirestore: (data: T) => data,
  fromFirestore: (snapshot: QueryDocumentSnapshot) => toDate(snapshot.data()) as T,
})

const toDate = (value: unknown): unknown => {
  if (!value || typeof value !== 'object') return value
  const obj = value as Record<string, unknown>
  for (const key of Object.keys(obj)) {
    const v = obj[key] as { toDate?: () => Date } | unknown
    if (v && typeof v === 'object' && typeof (v as { toDate?: unknown }).toDate === 'function') {
      obj[key] = (v as { toDate: () => Date }).toDate()
    } else if (v && typeof v === 'object') {
      toDate(v)
    }
  }
  return obj
}

// Firestore rejects `undefined` field values outright. An absent domain field is
// meant to disappear from the document, which is exactly what dropping the key
// does on a full `set`.
//
// Recursive, because the shallow version was not enough: a series catalogue is
// an array of volumes, and a volume with no number (a novella) or no year (one
// not out yet) carries `undefined` INSIDE the array. Firestore then rejects the
// whole document, so one unnumbered volume silently cost an entire saga its
// catalogue.
export const withoutAbsentFields = <T extends DocumentData>(data: T): T => pruneUndefined(data) as T

const pruneUndefined = (value: unknown): unknown => {
  if (Array.isArray(value)) return value.map(pruneUndefined)
  // Dates and other class instances are values, not maps: recursing into them
  // would flatten a Timestamp into a plain object.
  if (value === null || typeof value !== 'object' || value instanceof Date) return value
  return Object.fromEntries(
    Object.entries(value as Record<string, unknown>)
      .filter(([, entry]) => entry !== undefined)
      .map(([key, entry]) => [key, pruneUndefined(entry)]),
  )
}

// Firestore batches accept at most 500 operations.
const BATCH_LIMIT = 400

// Persist many records with bounded write concurrency — individual sets, not a
// batch (the row count on an import/restore can exceed the 500-op batch cap).
export const bulkSave = async <T>(rows: T[], save: (row: T) => Promise<unknown>): Promise<void> => {
  for (const slice of chunk(rows, 50)) await Promise.all(slice.map((row) => save(row)))
}

export const deleteInBatches = async (refs: DocumentReference[]): Promise<void> => {
  for (const slice of chunk(refs, BATCH_LIMIT)) {
    const batch = db().batch()
    for (const ref of slice) batch.delete(ref)
    await batch.commit()
  }
}

/** Many documents written whole, a few hundred to a batch: one batch accepts
 *  500 writes at most, and a pass over every reader easily runs past them.
 *  Each batch lands whole or not at all; the batches one after another. */
export const setInBatches = async <T extends DocumentData>(
  writes: readonly { ref: DocumentReference<T>; data: T }[],
): Promise<void> => {
  for (const slice of chunk(writes, BATCH_LIMIT)) {
    const batch = db().batch()
    for (const { ref, data } of slice) batch.set(ref, withoutAbsentFields(data))
    await batch.commit()
  }
}

/** Every document of `collection` naming the reader in `userId`, and the
 *  documents in `also`, deleted in batches: what an account deletion takes. */
export const deleteAllOwnedBy = async <T extends DocumentData>(
  collection: CollectionReference<T>,
  userId: string,
  also: readonly DocumentReference[] = [],
): Promise<void> => {
  const snapshot = await collection.where('userId', '==', userId).get()
  await deleteInBatches([...also, ...snapshot.docs.map((doc) => doc.ref)])
}

// The separator of a document id made of several parts — a user and what
// they hold, a resource and its language. Choose parts that cannot carry it:
// generated ids, hashes and months are alphanumeric, and `slugify` folds every
// character but a-z, 0-9 and `-`. Only `/` is forbidden in a Firestore id.
const ID_SEPARATOR = '~'

/** The id of a document identified by several parts, in a fixed order. */
export const compositeId = (...parts: readonly string[]): string => parts.join(ID_SEPARATOR)

/** The documents under `ids`, in the order asked, undefined where none is
 *  stored: one round trip, and none for no id. */
export const readDocuments = async <T extends DocumentData>(
  collection: CollectionReference<T>,
  ids: readonly string[],
): Promise<(T | undefined)[]> => {
  if (ids.length === 0) return []
  const snapshots = await db().getAll(...ids.map((id) => collection.doc(id)))
  // Typed loosely by getAll, though each ref carries the converter.
  return snapshots.map((snapshot) => snapshot.data() as T | undefined)
}

const isStored = <T>(document: T | undefined): document is T => document !== undefined

/** The documents stored under `ids`, each asked once, in the order asked,
 *  those that do not exist left out. */
export const findDocuments = async <T extends DocumentData>(
  collection: CollectionReference<T>,
  ids: readonly string[],
): Promise<T[]> => (await readDocuments(collection, [...new Set(ids)])).filter(isStored)

/** `findDocuments`, each document memoized for the request under
 *  `cacheKeyOf(id)` from the moment it is asked: a document read here, or by
 *  a lookup of one under the same key, is not read again in the request. */
export const findDocumentsPerRequest = async <T extends DocumentData>(
  collection: CollectionReference<T>,
  ids: readonly string[],
  cacheKeyOf: (id: string) => string,
): Promise<T[]> =>
  (
    await memoizedManyPerRequest(ids, cacheKeyOf, (missing) => readDocuments(collection, missing))
  ).filter(isStored)

// Firestore caps an `in` clause at 30 values.
const IN_QUERY_LIMIT = 30

/** The documents stored under each pair's id or, until the migration that moved
 *  them has run, under its legacy id, keyed by the current id; the current one
 *  wins when both hold a document. One `in` query per thirty ids, billed for the
 *  documents found and one read for an empty answer: what the keyed reads it
 *  replaces cost. */
export const findUnderIdOrLegacy = async <T extends DocumentData>(
  collection: CollectionReference<T>,
  pairs: readonly { id: string; legacyId: string }[],
): Promise<Map<string, QueryDocumentSnapshot<T>>> => {
  const currentOf = new Map(
    pairs.flatMap(({ id, legacyId }) => [
      [id, id],
      [legacyId, id],
    ]),
  )
  const snaps = await Promise.all(
    chunk([...currentOf.keys()], IN_QUERY_LIMIT).map((slice) =>
      collection.where(FieldPath.documentId(), 'in', slice).get(),
    ),
  )
  const found = new Map<string, QueryDocumentSnapshot<T>>()
  for (const doc of snaps.flatMap((snap) => snap.docs)) {
    const id = currentOf.get(doc.id)
    if (id && (doc.id === id || !found.has(id))) found.set(id, doc)
  }
  return found
}

// Repository for collections holding one record per (user, beverage) pair, stored
// under the deterministic doc id `compositeId(userId, beverageId)`: the shared
// shape of the tasting/gift/recommendation satellite collections.
export const userBeverageRecordRepository = <T extends { userId: UserId; beverageId: BeverageId }>(
  collectionName: string,
) => {
  const records = () => db().collection(collectionName).withConverter(genericDataConverter<T>())
  const docId = (userId: UserId, beverageId: BeverageId) => compositeId(userId, beverageId)
  // Read where the current id holds nothing, and removed with it, until the
  // migration that moves the documents has run in production.
  const legacyDocId = (userId: UserId, beverageId: BeverageId) => `${userId}_${beverageId}`
  const pairOf = (userId: UserId, beverageId: BeverageId) => ({
    id: docId(userId, beverageId),
    legacyId: legacyDocId(userId, beverageId),
  })
  const allCacheKey = (userId: UserId) => `${collectionName}:all:${userId}`
  const docMapKey = `${collectionName}:docMap`

  const docMap = () =>
    memoizedPerRequest(docMapKey, () => new Map<string, Promise<T | undefined>>())

  const remember = (items: T[]) => {
    const map = docMap()
    for (const item of items) map.set(docId(item.userId, item.beverageId), Promise.resolve(item))
  }

  // Record the exact result for a set of beverages, including absent entries as
  // `undefined`, so follow-up loaders in the same request resolve at 0 reads.
  const rememberKnown = (
    userId: UserId,
    beverageIds: readonly BeverageId[],
    items: readonly T[],
  ) => {
    const byBeverage = new Map(items.map((item) => [item.beverageId, item]))
    const map = docMap()
    for (const beverageId of beverageIds) {
      map.set(docId(userId, beverageId), Promise.resolve(byBeverage.get(beverageId)))
    }
  }

  /** The one place every write drops what the request remembers of a record. */
  const forget = (userId: UserId, beverageId: BeverageId) => {
    docMap().delete(docId(userId, beverageId))
    evictFromRequestCache(allCacheKey(userId))
  }

  const findAllByUser = (userId: UserId): Promise<T[]> =>
    memoizedPerRequest(allCacheKey(userId), async () => {
      const snap = await records().where('userId', '==', userId).get()
      // A record written again before the migration moved it answers once, as
      // written last: under its current id.
      const byKey = new Map<string, T>()
      for (const doc of snap.docs) {
        const item = doc.data()
        const key = docId(item.userId, item.beverageId)
        if (!byKey.has(key) || doc.id === key) byKey.set(key, item)
      }
      const items = [...byKey.values()]
      remember(items)
      return items
    })

  return {
    findAllByUser,
    remember,
    rememberKnown,
    findBy: (userId: UserId, beverageId: BeverageId): Promise<T | undefined> => {
      const key = docId(userId, beverageId)
      const map = docMap()
      const cached = map.get(key)
      if (cached) return cached
      const loading = findUnderIdOrLegacy(records(), [pairOf(userId, beverageId)]).then((found) =>
        found.get(key)?.data(),
      )
      map.set(key, loading)
      return loading
    },
    // Batch-load the records for a page of beverages. When the full scan already
    // ran in this request, reuse it (0 reads). Otherwise check the per-request
    // doc map (populated by earlier queries, favorites, search or loaders). The
    // missing ids go through `FieldPath.documentId() in` chunks, so Firestore
    // only bills documents that actually exist instead of 1 read per absent doc.
    findManyByBeverageIds: async (userId: UserId, beverageIds: BeverageId[]): Promise<T[]> => {
      const uniqueIds = uniq(beverageIds)
      if (uniqueIds.length === 0) return []
      if (isInRequestCache(allCacheKey(userId))) {
        const wanted = new Set(uniqueIds)
        return (await findAllByUser(userId)).filter((record) => wanted.has(record.beverageId))
      }
      const map = docMap()
      const missing = uniqueIds.filter((beverageId) => !map.has(docId(userId, beverageId)))
      if (missing.length > 0) {
        const batch = findUnderIdOrLegacy(
          records(),
          missing.map((beverageId) => pairOf(userId, beverageId)),
        )
        for (const beverageId of missing) {
          const key = docId(userId, beverageId)
          map.set(
            key,
            batch.then((found) => found.get(key)?.data()),
          )
        }
      }
      const resolved: Array<T | undefined> = await Promise.all(
        uniqueIds.map(
          (beverageId) => map.get(docId(userId, beverageId)) ?? Promise.resolve(undefined),
        ),
      )
      return resolved.filter((data): data is T => data !== undefined)
    },
    // Writes drop the memoized scan and per-doc cache so a read later in the
    // same request sees them. Search reindexing does exactly that: it rewrites
    // the wine's terms right after a satellite changed.
    save: async (record: T, batch?: WriteBatch): Promise<T> => {
      const ref = records().doc(docId(record.userId, record.beverageId))
      if (batch) batch.set(ref, record)
      else await ref.set(record)
      forget(record.userId, record.beverageId)
      return record
    },
    /** Changes the record as it is stored now, in one transaction: a `save` built on
     *  an earlier read puts back what another request changed in between. Firestore may
     *  replay `change`, so it only computes. */
    revise: async (
      userId: UserId,
      beverageId: BeverageId,
      change: (stored: T | undefined) => T,
    ): Promise<T> => {
      const { id, legacyId } = pairOf(userId, beverageId)
      const ref = records().doc(id)
      const revised = await transactionally(async (tx) => {
        const current = (await tx.get(ref)).data()
        const changed = change(current ?? (await tx.get(records().doc(legacyId))).data())
        tx.set(ref, changed)
        return changed
      })
      forget(userId, beverageId)
      return revised
    },
    // Under the legacy id too, or a record the migration had not moved yet
    // would come back.
    remove: async (userId: UserId, beverageId: BeverageId, batch?: WriteBatch): Promise<void> => {
      const { id, legacyId } = pairOf(userId, beverageId)
      for (const ref of [records().doc(id), records().doc(legacyId)]) {
        if (batch) batch.delete(ref)
        else await ref.delete()
      }
      forget(userId, beverageId)
    },
    removeAllByUser: async (userId: UserId): Promise<void> => {
      await deleteAllOwnedBy(records(), userId)
      evictFromRequestCache(docMapKey)
      evictFromRequestCache(allCacheKey(userId))
    },
  }
}

// Runs `enlist` against a fresh WriteBatch and commits it once: either every
// enlisted write lands or none does. Reads inside `enlist` see pre-batch state —
// batched writes are invisible until commit. Firestore caps a batch at 500
// writes; callers enlist a handful of documents, far below the cap.
export const atomically = async <T>(enlist: (batch: WriteBatch) => Promise<T>): Promise<T> => {
  const batch = db().batch()
  const result = await enlist(batch)
  await batch.commit()
  return result
}

// Read-then-write in one go, with the read protected against a concurrent writer.
// A batch cannot do this: its reads see pre-batch state, so two callers
// incrementing the same counter would both read the same value and one increment
// would be lost. Firestore retries the body on contention, so it must stay pure
// beyond its own reads and writes.
export const transactionally = <T>(run: (tx: Transaction) => Promise<T>): Promise<T> =>
  db().runTransaction(run)
