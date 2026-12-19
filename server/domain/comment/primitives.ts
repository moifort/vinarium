import { make } from 'ts-brand'
import { z } from 'zod'
import type {
  CommentId as CommentIdType,
  CommentText as CommentTextType,
  LegacyNote,
} from '~/domain/comment/types'

// A UUID for a comment written in the thread, or the fixed id a legacy note maps
// onto (`bottle_<beverage>`, `tasting_<user>_<beverage>`).
export const CommentId = (value: unknown) => {
  const v = z
    .string()
    .min(1)
    .max(200)
    .regex(/^[A-Za-z0-9_-]+$/)
    .parse(value)
  return make<CommentIdType>()(v)
}

export const randomCommentId = () => CommentId(crypto.randomUUID())

export const CommentText = (value: unknown) => {
  const v = z.string().trim().min(1).max(5000).parse(value)
  return make<CommentTextType>()(v)
}

export const legacyCommentId = (note: LegacyNote) =>
  note.kind === 'bottle'
    ? CommentId(`bottle_${note.beverageId}`)
    : CommentId(`tasting_${note.userId}_${note.beverageId}`)

// A legacy note field as a comment's text: blank means none. The old field had
// no ceiling, so a longer note is cut rather than refused.
export const optionalCommentText = (value: string | undefined) =>
  value?.trim() ? CommentText(value.trim().slice(0, 5000)) : undefined
