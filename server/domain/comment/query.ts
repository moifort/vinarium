import type { BeverageId } from '~/domain/beverage/types'
import * as repository from '~/domain/comment/infrastructure/repository'
import { legacyCommentId } from '~/domain/comment/primitives'
import type { Comment, LegacyNote } from '~/domain/comment/types'
import type { UserId } from '~/domain/shared/types'

/** Batch-load for the per-request loader behind `Beverage.comments`. */
export const byBeverageIds = async (beverageIds: BeverageId[]) =>
  oldestFirst(await repository.findManyByBeverageIds(beverageIds))

/** What the user wrote, wherever: the account export. */
export const allByAuthor = async (userId: UserId) => repository.findAllByUser(userId)

// Oldest first: a thread reads in the order it was written, the newest at the
// foot, next to where the next one is typed.
const oldestFirst = (comments: Comment[]) =>
  [...comments].sort(
    (a, b) => a.createdAt.getTime() - b.createdAt.getTime() || (a.id < b.id ? -1 : 1),
  )

/** The text of the comment a legacy note maps onto, among a bottle's comments. */
export const legacyNoteIn = (comments: Comment[], note: LegacyNote) => {
  const id = legacyCommentId(note)
  return comments.find((comment) => comment.id === id)?.text
}
