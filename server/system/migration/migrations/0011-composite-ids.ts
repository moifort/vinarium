import type { DocumentData, Firestore } from 'firebase-admin/firestore'
import { chunk } from 'lodash-es'
import { MigrationName, MigrationVersion } from '~/system/migration/primitives'
import type { Migration } from '~/system/migration/types'
import { compositeId } from '~/utils/firestore'

// Document ids made of several parts took `_` between them; they now take `~`,
// through `compositeId` (stack 0.7.0, composite-ids). Each document whose id is
// the old form of its own fields moves to the new one, in a transaction of its
// own: read both ids, write the new one, delete the old. A document whose id is
// anything else (a scan cached before languages, under the bare hash) is left
// where it is.
//
// When both exist, the document under the new id was written since the deploy,
// through the repositories' fallback reads, so it already holds the old one's
// value: it stands. A counter keeps the higher of the two, so a month spent on
// both sides of the deploy never hands its scans out again.
//
// Idempotent: a second run finds no document under an old id. Cost: one read
// per document of the collections below, then about three reads and two writes
// per document moved.

type Moved = {
  collection: string
  partsOf: (data: DocumentData) => readonly unknown[]
  /** Fields that count something: the higher of the two copies is kept. */
  counters?: readonly string[]
  /** What the document says of its own id, rewritten with it. */
  idField?: string
}

const MOVED: readonly Moved[] = [
  { collection: 'cellar', partsOf: (data) => [data.userId, data.beverageId] },
  { collection: 'tasting', partsOf: (data) => [data.userId, data.beverageId] },
  { collection: 'gift', partsOf: (data) => [data.userId, data.beverageId] },
  {
    collection: 'recommendation',
    partsOf: (data) => [data.userId, data.beverageId],
  },
  {
    collection: 'comments',
    partsOf: (data) => [data.userId, data.beverageId],
    idField: 'id',
  },
  {
    collection: 'ai-quotas',
    partsOf: (data) => [data.userId, data.month],
    counters: ['scans'],
  },
  {
    collection: 'scan-detections',
    partsOf: (data) => [data.userId, data.day],
    counters: ['detections'],
  },
  {
    collection: 'scan-cache',
    partsOf: (data) => [data.imageHash, data.language],
  },
  {
    collection: 'scan-enrichment-cache',
    partsOf: (data) => [data.key, data.language],
  },
  {
    collection: 'dashboard-projections',
    partsOf: (data) => [data.scopeKey, data.userId],
  },
]

// Transactions run side by side, a few at a time: one after another would take
// minutes on the scan cache, all at once would contend on Firestore.
const CONCURRENCY = 20

const isPart = (part: unknown): part is string => typeof part === 'string' && part.length > 0

const merged = (stored: DocumentData, moving: DocumentData, counters: readonly string[]) => {
  const result = { ...stored }
  for (const field of counters) {
    const highest = Math.max(Number(stored[field] ?? 0), Number(moving[field] ?? 0))
    result[field] = highest
  }
  return result
}

const moveCollection = async (db: Firestore, moved: Moved): Promise<number> => {
  const snap = await db.collection(moved.collection).get()
  const moves = snap.docs.flatMap((doc) => {
    const parts = moved.partsOf(doc.data())
    if (!parts.every(isPart)) return []
    if (doc.id !== parts.join('_')) return []
    return [
      {
        from: doc.ref,
        to: db.collection(moved.collection).doc(compositeId(...parts)),
      },
    ]
  })
  let count = 0
  for (const slice of chunk(moves, CONCURRENCY)) {
    const results = await Promise.all(
      slice.map(({ from, to }) =>
        db.runTransaction(async (tx) => {
          const old = await tx.get(from)
          const current = await tx.get(to)
          const data = old.data()
          if (!data) return false
          const written = {
            ...data,
            ...(moved.idField ? { [moved.idField]: to.id } : {}),
          }
          const stored = current.data()
          if (!stored) tx.set(to, written)
          else if (moved.counters) tx.set(to, merged(stored, written, moved.counters))
          tx.delete(from)
          return true
        }),
      ),
    )
    count += results.filter(Boolean).length
  }
  return count
}

export const migration0011: Migration = {
  version: MigrationVersion(11),
  name: MigrationName('composite-ids'),
  migrate: async ({ db }) => {
    let transformed = 0
    for (const moved of MOVED) transformed += await moveCollection(db, moved)
    return { ok: true, transformed }
  },
}
