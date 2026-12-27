import type { BeverageId } from '~/domain/beverage/types'
import * as repository from '~/domain/comment/infrastructure/repository'
import { commentIdOf, legacyCommentId } from '~/domain/comment/primitives'
import type { Comment, LegacyNote } from '~/domain/comment/types'
import type { UserId } from '~/domain/shared/types'

/** Batch-load for the per-request loader behind `Beverage.opinions`. */
export const byBeverageIds = async (beverageIds: BeverageId[]) =>
  oldestFirst(await repository.findManyByBeverageIds(beverageIds))

/** Hydrate the per-request comment cache from a fresh read model so nested
 *  `Beverage.notes` resolvers cost 0 extra Firestore reads. */
export const rememberForRequest = (
  beverageIds: readonly BeverageId[],
  comments: readonly Comment[],
) => repository.rememberKnownByBeverageIds(beverageIds, comments)

/** What the user wrote, wherever: the account export. */
export const allByAuthor = async (userId: UserId) => repository.findAllByUser(userId)

// Oldest first: the order the sheet reads them in.
const oldestFirst = (comments: Comment[]) =>
  [...comments].sort(
    (a, b) => a.createdAt.getTime() - b.createdAt.getTime() || (a.id < b.id ? -1 : 1),
  )

/** The text of the comment a legacy note maps onto, among a bottle's comments. */
export const legacyNoteIn = (comments: Comment[], note: LegacyNote) => {
  const id = legacyCommentId(note)
  // By author and bottle, not the stored id: a comment the 0011 migration has
  // not moved yet still carries its former one.
  return comments.find((comment) => commentIdOf(comment.userId, comment.beverageId) === id)?.text
}
