import { beforeEach, describe, expect, mock, test } from 'bun:test'
import type { BeverageId } from '~/domain/beverage/types'
import type { UserId } from '~/domain/shared/types'
import type { Rating } from '~/domain/tasting/types'
import { withRequestCacheScope } from '~/system/request-cache'
import { fakeDb, resetFakeFirestore } from '~/test/fake-firestore'

mock.module('~/system/firebase', () => ({ db: fakeDb }))

const { TastingCommand } = await import('~/domain/tasting/command')
const { TastingQuery } = await import('~/domain/tasting/query')

const userId = 'user-1' as UserId
const beverageId = 'w1' as BeverageId
const rating = (value: number) => value as Rating
const tastingCommentId = `${userId}~w1`

let fake = resetFakeFirestore()

beforeEach(() => {
  fake = resetFakeFirestore()
})

describe('TastingCommand.create (merge-upsert)', () => {
  test('preserves an existing favorite when later recording a consumption', async () => {
    fake.seed('tasting', `${userId}~w1`, { userId, beverageId, favorite: true })

    await TastingCommand.create({
      userId,
      beverageId,
      rating: rating(4),
      tastingNotes: 'Belle robe',
    })

    const saved = fake.snapshot('tasting').get(`${userId}~w1`)
    expect(saved?.favorite).toBe(true)
    expect(saved?.rating).toBe(4)
    expect(saved).not.toHaveProperty('tastingNotes')
    const comment = fake.snapshot('comments').get(tastingCommentId)
    expect(comment).toMatchObject({ userId, beverageId, text: 'Belle robe' })
  })

  test('preserves an existing rating and notes when only the favorite flag is provided', async () => {
    fake.seed('tasting', `${userId}~w1`, {
      userId,
      beverageId,
      rating: rating(4),
    })
    fake.seed('comments', tastingCommentId, {
      id: tastingCommentId,
      userId,
      beverageId,
      text: 'Épicé',
    })

    await TastingCommand.create({ userId, beverageId, favorite: true })

    const saved = fake.snapshot('tasting').get(`${userId}~w1`)
    expect(saved?.favorite).toBe(true)
    expect(saved?.rating).toBe(4)
    expect(fake.snapshot('comments').get(tastingCommentId)?.text).toBe('Épicé')
  })

  test('raises an existing rating without touching the rest of the note', async () => {
    fake.seed('tasting', `${userId}~w1`, {
      userId,
      beverageId,
      favorite: true,
      rating: rating(3),
      consumedDate: new Date('2026-02-20'),
    })

    await TastingCommand.create({ userId, beverageId, rating: rating(5) })

    const saved = fake.snapshot('tasting').get(`${userId}~w1`)
    expect(saved?.rating).toBe(5)
    expect(saved?.favorite).toBe(true)
    expect(saved?.consumedDate).toEqual(new Date('2026-02-20'))
  })

  test('erases the rating it is asked to, keeping the rest of the note', async () => {
    fake.seed('tasting', `${userId}~w1`, {
      userId,
      beverageId,
      favorite: true,
      rating: rating(1),
    })

    await TastingCommand.create({ userId, beverageId }, undefined, ['rating'])

    const saved = fake.snapshot('tasting').get(`${userId}~w1`)
    expect(saved).not.toHaveProperty('rating')
    expect(saved?.favorite).toBe(true)
  })

  // How a build released before the thread erases its comment: there is no
  // "absent" value to send, so it sends the empty string.
  test('erases the comment when an empty one is recorded', async () => {
    fake.seed('tasting', `${userId}~w1`, { userId, beverageId, rating: rating(4) })
    fake.seed('comments', tastingCommentId, {
      id: tastingCommentId,
      userId,
      beverageId,
      text: 'À revoir',
    })

    await TastingCommand.create({ userId, beverageId, tastingNotes: '' })

    expect(fake.snapshot('comments').get(tastingCommentId)).toBeUndefined()
    expect(fake.snapshot('tasting').get(`${userId}~w1`)?.rating).toBe(4)
  })

  test('rewrites the comment in place, keeping its first date', async () => {
    const first = new Date('2026-03-01')
    fake.seed('comments', tastingCommentId, {
      id: tastingCommentId,
      userId,
      beverageId,
      text: 'Fermé',
      createdAt: first,
      updatedAt: first,
    })

    await TastingCommand.create({ userId, beverageId, tastingNotes: 'Ouvert' })

    const comment = fake.snapshot('comments').get(tastingCommentId)
    expect(comment?.text).toBe('Ouvert')
    expect(comment?.createdAt).toEqual(first)
  })

  test('drops the text a note stored before the thread still carries', async () => {
    fake.seed('tasting', `${userId}~w1`, { userId, beverageId, tastingNotes: 'Ancien' })

    await TastingCommand.create({ userId, beverageId, rating: rating(2) })

    expect(fake.snapshot('tasting').get(`${userId}~w1`)).not.toHaveProperty('tastingNotes')
  })

  test('saves a fresh note when none exists', async () => {
    await TastingCommand.create({ userId, beverageId, rating: rating(5) })

    const saved = fake.snapshot('tasting').get(`${userId}~w1`)
    expect(saved).toEqual({ userId, beverageId, rating: 5 })
  })
})

describe('TastingCommand.setFavorite', () => {
  test('sets the flag while keeping the existing rating and notes', async () => {
    fake.seed('tasting', `${userId}~w1`, {
      userId,
      beverageId,
      rating: rating(3),
      tastingNotes: 'Vif',
    })

    await TastingCommand.setFavorite(userId, beverageId, true)

    const saved = fake.snapshot('tasting').get(`${userId}~w1`)
    expect(saved?.favorite).toBe(true)
    expect(saved?.rating).toBe(3)
    expect(saved?.tastingNotes).toBe('Vif')
  })

  test('keeps a rating another request wrote after this one had read the note', () =>
    withRequestCacheScope(async () => {
      const id = `${userId}~w1`
      fake.seed('tasting', id, { userId, beverageId, favorite: false })
      await TastingQuery.byBeverageIds(userId, [beverageId])
      // Straight to the store: the request keeps what it read.
      await fakeDb()
        .collection('tasting')
        .doc(id)
        .set({ userId, beverageId, favorite: false, rating: 5 })

      await TastingCommand.setFavorite(userId, beverageId, true)

      expect(fake.snapshot('tasting').get(id)).toMatchObject({ favorite: true, rating: 5 })
    }))

  test('creates a favorite-only note when none exists', async () => {
    await TastingCommand.setFavorite(userId, beverageId, true)

    expect(fake.snapshot('tasting').get(`${userId}~w1`)).toEqual({
      userId,
      beverageId,
      favorite: true,
    })
  })

  test('clears the flag without dropping the rest of the note', async () => {
    fake.seed('tasting', `${userId}~w1`, {
      userId,
      beverageId,
      favorite: true,
      rating: rating(5),
    })

    await TastingCommand.setFavorite(userId, beverageId, false)

    const saved = fake.snapshot('tasting').get(`${userId}~w1`)
    expect(saved?.favorite).toBe(false)
    expect(saved?.rating).toBe(5)
  })
})
