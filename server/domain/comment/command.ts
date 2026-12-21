import type { WriteBatch } from 'firebase-admin/firestore'
import type { BeverageId } from '~/domain/beverage/types'
import * as repository from '~/domain/comment/infrastructure/repository'
import { authorOf, commentIdOf } from '~/domain/comment/primitives'
import type { Comment, CommentText, LegacyNote } from '~/domain/comment/types'
import type { UserId } from '~/domain/shared/types'
import { bulkSave } from '~/utils/firestore'

/** Write one's comment on a bottle, replacing the previous one, or erase it when
 *  there is no text. A rewritten comment keeps its first date. Whether the
 *  author may see the bottle is the caller's to settle (see the use case). */
export const set = async (
  userId: UserId,
  beverageId: BeverageId,
  text: CommentText | undefined,
  batch?: WriteBatch,
) => {
  if (!text) {
    await repository.remove(userId, beverageId, batch)
    return undefined
  }
  const id = commentIdOf(userId, beverageId)
  const existing = await repository.findOwn(userId, beverageId)
  if (existing?.text === text) return existing
  const now = new Date()
  const comment: Comment = {
    id,
    beverageId,
    userId,
    text,
    createdAt: existing?.createdAt ?? now,
    updatedAt: now,
  }
  await repository.save(comment, batch)
  return comment
}

/** What a build released before comments sends as the bottle note or the
 *  tasting note: its author's comment. */
export const writeLegacy = async (
  note: LegacyNote,
  text: CommentText | undefined,
  batch?: WriteBatch,
) => {
  await set(authorOf(note), note.beverageId, text, batch)
}

/** The bottle is gone: so is every comment on it, whoever wrote it. */
export const removeBeverage = async (beverageId: BeverageId, batch?: WriteBatch) =>
  await repository.removeAllByBeverage(beverageId, batch)

export const deleteAllForUser = async (userId: UserId) => await repository.removeAllByUser(userId)

/** Wipe what the user wrote and restore the given comments (account import). */
export const replaceAllForUser = async (userId: UserId, comments: Comment[]) => {
  await deleteAllForUser(userId)
  await bulkSave(comments, (comment) => repository.save(comment))
}
