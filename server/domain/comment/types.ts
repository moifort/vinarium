import type { Brand } from 'ts-brand'
import type { BeverageId } from '~/domain/beverage/types'
import type { UserId } from '~/domain/shared/types'
import type { Rating } from '~/domain/tasting/types'

export type CommentId = Brand<string, 'CommentId'>
/** What someone wrote about a bottle: trimmed, never empty. */
export type CommentText = Brand<string, 'CommentText'>

/**
 * What one person says of a bottle: its owner, or a housemate who sees it in the
 * shared cellar. One per person and per bottle, rewritten in place, as a note is
 * kept on one's own copy; not a conversation. Only the author writes it; anyone
 * who can see the bottle reads it.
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
 * Before comments, a bottle carried one note from its owner and one tasting note
 * per person. Builds released before comments still read and write those two
 * fields: each maps onto its author's comment, so the owner's two notes are one
 * text and the old fields and the comments always agree.
 */
export type LegacyNote =
  | { kind: 'bottle'; beverageId: BeverageId; ownerId: UserId }
  | { kind: 'tasting'; beverageId: BeverageId; userId: UserId }

/**
 * What a household member thinks of a bottle, as its sheet tells it: their
 * comment, then their stars and heart. Built from the comments and the tastings.
 */
export type Opinion = {
  userId: UserId
  comment?: Comment
  rating?: Rating
  favorite: boolean
  /** When they said it: the comment's date, else the tasting's; unknown otherwise. */
  saidAt?: Date
}
