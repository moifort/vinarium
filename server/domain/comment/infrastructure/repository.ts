import type { WriteBatch } from 'firebase-admin/firestore'
import type { BeverageId } from '~/domain/beverage/types'
import type { Comment, CommentId } from '~/domain/comment/types'
import type { UserId } from '~/domain/shared/types'
import { db } from '~/system/firebase'
import { deleteInBatches, genericDataConverter } from '~/utils/firestore'

// One document per comment, keyed by its own id: a bottle carries several, from
// several people, so the `${userId}_${beverageId}` layout of the other
// satellites does not apply.
const comments = () => db().collection('comments').withConverter(genericDataConverter<Comment>())

// Firestore caps an `in` filter at 30 values; a page of wines exceeds that.
const IN_CHUNK = 30

export const findBy = async (id: CommentId): Promise<Comment | null> => {
  const doc = await comments().doc(id).get()
  return doc.data() ?? null
}

// Keyed on the bottle alone, never on the viewer: a housemate's bottle in the
// shared cellar shows everyone's comments, and whether the viewer may see that
// bottle at all was settled upstream.
export const findManyByBeverageIds = async (beverageIds: BeverageId[]): Promise<Comment[]> => {
  if (beverageIds.length === 0) return []
  const chunks: BeverageId[][] = []
  for (let i = 0; i < beverageIds.length; i += IN_CHUNK)
    chunks.push(beverageIds.slice(i, i + IN_CHUNK))
  const snaps = await Promise.all(
    chunks.map((chunk) => comments().where('beverageId', 'in', chunk).get()),
  )
  return snaps.flatMap((snap) => snap.docs.map((doc) => doc.data()))
}

export const findAllByUser = async (userId: UserId): Promise<Comment[]> => {
  const snap = await comments().where('userId', '==', userId).get()
  return snap.docs.map((doc) => doc.data())
}

export const save = async (comment: Comment, batch?: WriteBatch): Promise<Comment> => {
  const ref = comments().doc(comment.id)
  if (batch) batch.set(ref, comment)
  else await ref.set(comment)
  return comment
}

export const remove = async (id: CommentId, batch?: WriteBatch): Promise<void> => {
  const ref = comments().doc(id)
  if (batch) batch.delete(ref)
  else await ref.delete()
}

export const removeAllByBeverage = async (
  beverageId: BeverageId,
  batch?: WriteBatch,
): Promise<void> => {
  const snap = await comments().where('beverageId', '==', beverageId).select().get()
  if (batch) for (const doc of snap.docs) batch.delete(doc.ref)
  else await deleteInBatches(snap.docs.map((doc) => doc.ref))
}

export const removeAllByUser = async (userId: UserId): Promise<void> => {
  const snap = await comments().where('userId', '==', userId).select().get()
  await deleteInBatches(snap.docs.map((doc) => doc.ref))
}
