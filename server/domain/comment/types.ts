import type { Brand } from 'ts-brand'
import type { BeverageId } from '~/domain/beverage/types'
import type { UserId } from '~/domain/shared/types'

export type CommentId = Brand<string, 'CommentId'>
/** What someone wrote about a bottle: trimmed, never empty. */
export type CommentText = Brand<string, 'CommentText'>

/**
 * One message in a bottle's thread. A bottle holds as many as people write, from
 * its owner and from the housemates who see it in the shared cellar. Only the
 * author edits or deletes it; anyone who can see the bottle reads it.
 */
export type Comment = {
  id: CommentId
  beverageId: BeverageId
  /** The author. */
  userId: UserId
  text: CommentText
  createdAt: Date
  updatedAt: Date
}

/**
 * Before the thread existed, a bottle carried one note from its owner and one
 * tasting note per person. Builds released before the thread still read and
 * write those two fields: each one maps onto a comment at a fixed id, so the
 * old field and the thread always show the same text.
 */
export type LegacyNote =
  | { kind: 'bottle'; beverageId: BeverageId; ownerId: UserId }
  | { kind: 'tasting'; beverageId: BeverageId; userId: UserId }
