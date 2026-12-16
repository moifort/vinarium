import type { DocumentReference } from 'firebase-admin/firestore'
import { MigrationName, MigrationVersion } from '~/system/migration/primitives'
import type { Migration } from '~/system/migration/types'

const BATCH_LIMIT = 400

type SortKeys = {
  vintage: number | null
  region: string | null
  color: string | null
  price: number | null
}

const sortKeysFromRaw = (data: Record<string, unknown>): SortKeys => {
  const wine =
    data.beverageType === 'wine' ? (data.wine as Record<string, unknown> | undefined) : undefined
  const purchase = data.purchase as Record<string, unknown> | undefined
  return {
    vintage: typeof wine?.vintage === 'number' ? wine.vintage : null,
    region: typeof data.region === 'string' ? data.region : null,
    color: typeof wine?.color === 'string' ? wine.color : null,
    price: typeof purchase?.price === 'number' ? purchase.price : null,
  }
}

const sameSortKeys = (existing: unknown, expected: SortKeys): boolean => {
  if (!existing || typeof existing !== 'object') return false
  const current = existing as Record<string, unknown>
  return (
    current.vintage === expected.vintage &&
    current.region === expected.region &&
    current.color === expected.color &&
    current.price === expected.price
  )
}

// Backfills the two fields required for cursor-paginated Firestore queries:
// 1. `_sort` on every `beverages` doc (explicit `null` for absent vintage,
//    region, color, price so Firestore's `orderBy` never drops documents).
// 2. `cellarId` on legacy `cellar` docs written before multi-cellar support,
//    pointing at the owner's primary cellar (`hh_<householdId>` or `usr_<uid>`).
export const migration0009: Migration = {
  version: MigrationVersion(9),
  name: MigrationName('firestore-index-fields'),
  migrate: async ({ db }) => {
    const [beverageSnap, cellarSnap, memberSnap] = await Promise.all([
      db.collection('beverages').get(),
      db.collection('cellar').get(),
      db.collection('household-members').get(),
    ])

    const householdByUser = new Map<string, string>()
    for (const doc of memberSnap.docs) {
      const data = doc.data()
      if (typeof data.userId === 'string' && typeof data.householdId === 'string') {
        householdByUser.set(data.userId, data.householdId)
      }
    }

    const updates: Array<{ ref: DocumentReference; patch: Record<string, unknown> }> = []

    for (const doc of beverageSnap.docs) {
      const data = doc.data()
      const expected = sortKeysFromRaw(data)
      if (!sameSortKeys(data._sort, expected)) {
        updates.push({ ref: doc.ref, patch: { _sort: expected } })
      }
    }

    for (const doc of cellarSnap.docs) {
      const data = doc.data()
      if (typeof data.cellarId === 'string' && data.cellarId.length > 0) continue
      const userId = String(data.userId)
      const householdId = householdByUser.get(userId)
      const cellarId = householdId ? `hh_${householdId}` : `usr_${userId}`
      updates.push({ ref: doc.ref, patch: { cellarId } })
    }

    for (let start = 0; start < updates.length; start += BATCH_LIMIT) {
      const batch = db.batch()
      for (const { ref, patch } of updates.slice(start, start + BATCH_LIMIT)) {
        batch.update(ref, patch)
      }
      await batch.commit()
    }

    return { ok: true, transformed: updates.length }
  },
}
