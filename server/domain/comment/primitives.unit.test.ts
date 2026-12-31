import { describe, expect, test } from 'bun:test'
import { Notes } from '~/domain/beverage/primitives'
import type { BeverageId } from '~/domain/beverage/types'
import { CommentId, commentIdOf } from '~/domain/comment/primitives'
import type { UserId } from '~/domain/shared/types'

describe('CommentId', () => {
  test('names the comment of one person on one bottle', () =>
    expect(commentIdOf('user-1' as UserId, 'wine-1' as BeverageId) as string).toBe('user-1~wine-1'))
  test('accepts the former separator', () =>
    expect(CommentId('user-1_wine-1') as string).toBe('user-1_wine-1'))
  test('refuses an empty id', () => expect(() => CommentId('')).toThrow())
  test('refuses a path', () => expect(() => CommentId('user-1/wine-1')).toThrow())
  test('refuses more than 200 characters', () => expect(() => CommentId('a'.repeat(201))).toThrow())
})

// A list calls these once per bottle: a schema built inside the function is built
// again on every row, and made up a third of the time the wine list took.
describe('the constructors a list calls on every row', () => {
  for (const [name, constructor] of Object.entries({ CommentId, Notes })) {
    test(`${name} builds no schema of its own`, () =>
      expect(constructor.toString()).not.toMatch(/\bz\b|\.string\(/))
  }
})
