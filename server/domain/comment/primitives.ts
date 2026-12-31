import { make } from 'ts-brand'
import { z } from 'zod'
import type { BeverageId } from '~/domain/beverage/types'
import type {
  CommentId as CommentIdType,
  CommentText as CommentTextType,
  LegacyNote,
} from '~/domain/comment/types'
import type { UserId } from '~/domain/shared/types'
import { compositeId } from '~/utils/firestore'

// Kept, not built on each call: a list names one comment per bottle, and building
// a schema costs some twenty times what checking a value against it does.
const commentIdSchema = z
  .string()
  .min(1)
  .max(200)
  .regex(/^[A-Za-z0-9_~-]+$/)

// `<author>~<beverage>`: one comment per person and per bottle. Stored before
// 0011 as `<author>_<beverage>`, which the repository still reads until then.
export const CommentId = (value: unknown) => {
  const v = commentIdSchema.parse(value)
  return make<CommentIdType>()(v)
}

export const commentIdOf = (userId: UserId, beverageId: BeverageId) =>
  CommentId(compositeId(userId, beverageId))

export const CommentText = (value: unknown) => {
  const v = z.string().trim().min(1).max(5000).parse(value)
  return make<CommentTextType>()(v)
}

/** Who wrote a legacy note: the owner wrote the bottle's, each taster their own. */
export const authorOf = (note: LegacyNote) => (note.kind === 'bottle' ? note.ownerId : note.userId)

/** The comment a legacy note maps onto: its author's. */
export const legacyCommentId = (note: LegacyNote) => commentIdOf(authorOf(note), note.beverageId)

// A legacy note field as a comment's text: blank means none. The old field had
// no ceiling, so a longer note is cut rather than refused.
export const optionalCommentText = (value: string | undefined) =>
  value?.trim() ? CommentText(value.trim().slice(0, 5000)) : undefined
