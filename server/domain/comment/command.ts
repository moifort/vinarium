import type { WriteBatch } from 'firebase-admin/firestore'
import type { BeverageId } from '~/domain/beverage/types'
import * as repository from '~/domain/comment/infrastructure/repository'
import { legacyCommentId, randomCommentId } from '~/domain/comment/primitives'
import type { Comment, CommentId, CommentText, LegacyNote } from '~/domain/comment/types'
import type { UserId } from '~/domain/shared/types'
import { bulkSave } from '~/utils/firestore'

/** A new message at the foot of the bottle's thread. Whether the author may see
 *  the bottle is the caller's to settle (see the use case). */
export const post = async (
  userId: UserId,
  beverageId: BeverageId,
  text: CommentText,
  batch?: WriteBatch,
) => {
  const now = new Date()
  return await repository.save(
    {
      id: randomCommentId(),
      beverageId,
      userId,
      text,
      createdAt: now,
      updatedAt: now,
    },
    batch,
  )
}

// Someone else's comment answers the same as a missing one: whether it exists
// is none of the caller's business.
const ownComment = async (userId: UserId, id: CommentId) => {
  const comment = await repository.findBy(id)
  return comment?.userId === userId ? comment : undefined
}

/** Rewrite one's own comment. It keeps its place in the thread. */
export const edit = async (userId: UserId, id: CommentId, text: CommentText) => {
  const comment = await ownComment(userId, id)
  if (!comment) return 'not-found' as const
  return await repository.save({ ...comment, text, updatedAt: new Date() })
}

export const remove = async (userId: UserId, id: CommentId) => {
  const comment = await ownComment(userId, id)
  if (!comment) return 'not-found' as const
  await repository.remove(id)
  return comment
}

/** What a build released before the thread sends as the bottle note or the
 *  tasting note: it replaces the comment that note maps onto, or erases it when
 *  absent. The comment keeps its first date, as the note it replaces did. */
export const writeLegacy = async (
  note: LegacyNote,
  text: CommentText | undefined,
  batch?: WriteBatch,
) => {
  const id = legacyCommentId(note)
  if (!text) return await repository.remove(id, batch)
  const existing = await repository.findBy(id)
  const now = new Date()
  const comment: Comment = {
    id,
    beverageId: note.beverageId,
    userId: note.kind === 'bottle' ? note.ownerId : note.userId,
    text,
    createdAt: existing?.createdAt ?? now,
    updatedAt: now,
  }
  await repository.save(comment, batch)
}

/** The bottle is gone: so is its whole thread, whoever wrote in it. */
export const removeBeverage = async (beverageId: BeverageId, batch?: WriteBatch) =>
  await repository.removeAllByBeverage(beverageId, batch)

export const deleteAllForUser = async (userId: UserId) => await repository.removeAllByUser(userId)

/** Wipe what the user wrote and restore the given comments (account import). */
export const replaceAllForUser = async (userId: UserId, comments: Comment[]) => {
  await deleteAllForUser(userId)
  await bulkSave(comments, (comment) => repository.save(comment))
}
