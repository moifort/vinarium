import { describe, expect, test } from 'bun:test'
import type { BeverageId } from '~/domain/beverage/types'
import { opinionsOf } from '~/domain/comment/business-rules'
import type { Comment, CommentId, CommentText } from '~/domain/comment/types'
import type { UserId } from '~/domain/shared/types'
import type { Rating, TastingNote } from '~/domain/tasting/types'

const beverageId = 'b1' as BeverageId
const comment = (userId: string, text: string, at: string): Comment => ({
  id: `${userId}_b1` as CommentId,
  beverageId,
  userId: userId as UserId,
  text: text as CommentText,
  createdAt: new Date(at),
  updatedAt: new Date(at),
})
const tasting = (userId: string, fields: Partial<TastingNote>): TastingNote => ({
  userId: userId as UserId,
  beverageId,
  ...fields,
})

describe('opinionsOf', () => {
  test('joins each person comment with their stars and heart, oldest first', () => {
    const opinions = opinionsOf(
      [comment('marie', 'Superbe', '2026-12-02'), comment('paul', 'Trop jeune', '2026-10-01')],
      [tasting('marie', { rating: 4 as Rating, favorite: true })],
    )
    expect(
      opinions.map((o) => [
        String(o.userId),
        o.comment && String(o.comment.text),
        o.rating && Number(o.rating),
        o.favorite,
      ]),
    ).toEqual([
      ['paul', 'Trop jeune', undefined, false],
      ['marie', 'Superbe', 4, true],
    ])
  })

  test('keeps stars without a comment, dated by the tasting', () => {
    const opinions = opinionsOf(
      [comment('paul', 'Trop jeune', '2026-10-01')],
      [tasting('marie', { rating: 3 as Rating, consumedDate: new Date('2026-09-01') })],
    )
    expect(opinions.map((o) => String(o.userId))).toEqual(['marie', 'paul'])
    expect(opinions[0]?.comment).toBeUndefined()
  })

  test('leaves out a tasting that says nothing, and puts the undated last', () => {
    const opinions = opinionsOf(
      [comment('paul', 'Trop jeune', '2026-10-01')],
      [tasting('jean', { contacts: ['Léa'] }), tasting('marie', { favorite: true })],
    )
    expect(opinions.map((o) => String(o.userId))).toEqual(['paul', 'marie'])
  })
})
