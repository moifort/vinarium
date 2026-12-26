import { beforeEach, describe, expect, mock, test } from 'bun:test'
import type { BeverageId } from '~/domain/beverage/types'
import type { PersonName, UserId } from '~/domain/shared/types'
import { withRequestCacheScope } from '~/system/request-cache'
import { fakeDb, resetFakeFirestore } from '~/test/fake-firestore'

mock.module('~/system/firebase', () => ({ db: fakeDb }))

const { GiftCommand } = await import('~/domain/gift/command')
const { GiftQuery } = await import('~/domain/gift/query')

const userId = 'user-1' as UserId
const beverageId = 'w1' as BeverageId
const person = (value: string) => value as PersonName

let fake = resetFakeFirestore()

beforeEach(() => {
  fake = resetFakeFirestore()
})

describe('GiftCommand.correct', () => {
  const seedGiven = (given: Record<string, unknown>) =>
    fake.seed('gift', `${userId}~w1`, { userId, beverageId, given })

  test('renames the recipient without moving the date', async () => {
    seedGiven({ recipientName: 'Jean', date: new Date('2026-02-20') })

    const result = await GiftCommand.correct(userId, beverageId, {
      given: { recipientName: person('Jeanne') },
    })

    expect(result).toBeUndefined()
    expect(fake.snapshot('gift').get(`${userId}~w1`)?.given).toEqual({
      recipientName: 'Jeanne',
      date: new Date('2026-02-20'),
    })
  })

  test('drops a recipient the caller no longer names', async () => {
    seedGiven({ recipientName: 'Jean', date: new Date('2026-02-20') })

    await GiftCommand.correct(userId, beverageId, { given: { date: new Date('2026-03-01') } })

    expect(fake.snapshot('gift').get(`${userId}~w1`)?.given).toEqual({
      date: new Date('2026-03-01'),
    })
  })

  test('keeps the received-from provenance alongside', async () => {
    fake.seed('gift', `${userId}~w1`, {
      userId,
      beverageId,
      given: { date: new Date('2026-02-20') },
      received: { from: 'Marie' },
    })

    await GiftCommand.correct(userId, beverageId, { given: { recipientName: person('Paul') } })

    expect(fake.snapshot('gift').get(`${userId}~w1`)?.received).toEqual({ from: 'Marie' })
  })

  test('takes the giver away and keeps the gift the bottle became', async () => {
    const given = { recipientName: 'Paul', date: new Date('2026-02-20') }
    fake.seed('gift', `${userId}~w1`, { userId, beverageId, given, received: { from: 'Marie' } })

    await GiftCommand.correct(userId, beverageId, { eraseReceived: true })

    const saved = fake.snapshot('gift').get(`${userId}~w1`)
    expect(saved?.given).toEqual(given)
    expect(saved?.received).toBeUndefined()
  })

  test('leaves no record once the only giver is taken away', async () => {
    fake.seed('gift', `${userId}~w1`, { userId, beverageId, received: { from: 'Marie' } })

    await GiftCommand.correct(userId, beverageId, { eraseReceived: true })

    expect(fake.snapshot('gift').size).toBe(0)
  })

  // Correcting is not recording: a bottle still in the cellar has no gift to fix.
  test('refuses a bottle that was never given away', async () => {
    fake.seed('gift', `${userId}~w1`, { userId, beverageId, received: { from: 'Marie' } })

    const result = await GiftCommand.correct(userId, beverageId, {
      given: { recipientName: person('Paul') },
    })

    expect(result).toBe('not-found')
    expect(fake.snapshot('gift').get(`${userId}~w1`)?.given).toBeUndefined()
  })
})

describe('GiftCommand.giveTo', () => {
  test('keeps a giver another request wrote after this one had read the gift', () =>
    withRequestCacheScope(async () => {
      const id = `${userId}~w1`
      await GiftQuery.byBeverageIds(userId, [beverageId])
      // Straight to the store: the request keeps what it read.
      const received = { from: 'Marie' }
      await fakeDb().collection('gift').doc(id).set({ userId, beverageId, received })

      await GiftCommand.giveTo(userId, beverageId, { date: new Date('2026-02-20') })

      expect(fake.snapshot('gift').get(id)?.received).toEqual(received)
    }))
})
