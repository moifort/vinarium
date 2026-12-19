import type { DocumentReference } from 'firebase-admin/firestore'
import { MigrationName, MigrationVersion } from '~/system/migration/primitives'
import type { Migration } from '~/system/migration/types'

// A bottle carried one note from its owner (`beverages.notes`) and one tasting
// note per person (`tasting.tastingNotes`). Both become comments of the bottle's
// thread, at the fixed ids the legacy fields keep mapping onto for builds
// released before the thread (`bottle_<beverage>`, `tasting_<user>_<beverage>`),
// and leave the documents they lived on.
//
// Idempotent: a comment already at that id (written since the deploy) is newer
// than the field and wins; the field is dropped either way, so a second run finds
// nothing to move.
export const migration0010: Migration = {
  version: MigrationVersion(10),
  name: MigrationName('notes-to-comments'),
  migrate: async ({ db }) => {
    const [beverageSnap, tastingSnap, commentSnap] = await Promise.all([
      db.collection('beverages').get(),
      db.collection('tasting').get(),
      db.collection('comments').get(),
    ])
    const existing = new Set(commentSnap.docs.map((doc) => doc.ref.id))
    const now = new Date()

    const writes: { ref: DocumentReference; data: Record<string, unknown> }[] = []

    const move = (
      ref: DocumentReference,
      rest: Record<string, unknown>,
      text: unknown,
      comment: { id: string; beverageId: unknown; userId: unknown; createdAt: unknown },
    ) => {
      writes.push({ ref, data: rest })
      const trimmed = typeof text === 'string' ? text.trim() : ''
      if (!trimmed || existing.has(comment.id)) return
      existing.add(comment.id)
      writes.push({
        ref: db.collection('comments').doc(comment.id),
        data: {
          id: comment.id,
          beverageId: comment.beverageId,
          userId: comment.userId,
          text: trimmed.slice(0, 5000),
          createdAt: comment.createdAt ?? now,
          updatedAt: comment.createdAt ?? now,
        },
      })
    }

    for (const doc of beverageSnap.docs) {
      const data = doc.data()
      if (!('notes' in data)) continue
      const { notes, ...rest } = data
      move(doc.ref, rest, notes, {
        id: `bottle_${doc.ref.id}`,
        beverageId: doc.ref.id,
        userId: data.userId,
        createdAt: data.createdAt,
      })
    }

    for (const doc of tastingSnap.docs) {
      const data = doc.data()
      if (!('tastingNotes' in data)) continue
      const { tastingNotes, ...rest } = data
      move(doc.ref, rest, tastingNotes, {
        id: `tasting_${data.userId}_${data.beverageId}`,
        beverageId: data.beverageId,
        userId: data.userId,
        createdAt: data.consumedDate,
      })
    }

    // Firestore caps a batch at 500 operations.
    for (let start = 0; start < writes.length; start += 500) {
      const batch = db.batch()
      for (const { ref, data } of writes.slice(start, start + 500)) batch.set(ref, data)
      await batch.commit()
    }
    return { ok: true, transformed: writes.length }
  },
}
