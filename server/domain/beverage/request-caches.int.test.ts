import { beforeEach, expect, mock, test } from 'bun:test'
import type { Beverage, BeverageId } from '~/domain/beverage/types'
import type { JournalEntry } from '~/domain/journal/types'
import type { UserId } from '~/domain/shared/types'
import { fakeDb, resetFakeFirestore } from '~/test/fake-firestore'

mock.module('~/system/firebase', () => ({ db: fakeDb }))

const beverages = await import('~/domain/beverage/infrastructure/repository')
const journal = await import('~/domain/journal/infrastructure/repository')
const { userBeverageRecordRepository } = await import('~/utils/firestore')

// Each list and lookup is read before the write and again after it, in one request.
const userId = 'u1' as UserId
const id = 'b1' as BeverageId
const wine = (name: string) =>
  ({ id, userId, name, beverageType: 'spirit', createdAt: new Date(0) }) as unknown as Beverage

let fake = resetFakeFirestore()
beforeEach(() => {
  fake = resetFakeFirestore()
})

test('a wine saved, then removed, shows so in every read', async () => {
  fake.seed('beverages', id, wine('Before'))
  const names = async () => [
    (await beverages.findBy(userId, id))?.name as string | undefined,
    ...(await beverages.findAllByUser(userId)).map(({ name }) => name as string),
  ]
  expect(await names()).toEqual(['Before', 'Before'])
  await beverages.save(wine('After'))
  expect(await names()).toEqual(['After', 'After'])
  await beverages.remove(userId, id)
  expect(await names()).toEqual([undefined])
})

test('a movement saved, then removed, shows so in the journal', async () => {
  const entry = { userId, beverageId: id, type: 'in', row: 0, col: 0, date: new Date(0) }
  const moves = async () => (await journal.findAllByUser(userId)).length
  expect(await moves()).toBe(0)
  await journal.save(entry as unknown as JournalEntry)
  expect(await moves()).toBe(1)
  await journal.removeByBeverageId(userId, id)
  expect(await moves()).toBe(0)
  await journal.save(entry as unknown as JournalEntry)
  expect(await moves()).toBe(1)
  await journal.removeAllByUser(userId)
  expect(await moves()).toBe(0)
})

test('a record saved, revised, then removed, shows so in every read', async () => {
  const notes = userBeverageRecordRepository<{
    userId: UserId
    beverageId: BeverageId
    stars: number
  }>('notes')
  const stars = async () => [
    (await notes.findBy(userId, id))?.stars,
    ...(await notes.findAllByUser(userId)).map((note) => note.stars),
    ...(await notes.findManyByBeverageIds(userId, [id])).map((note) => note.stars),
  ]
  expect(await stars()).toEqual([undefined])
  await notes.save({ userId, beverageId: id, stars: 1 })
  expect(await stars()).toEqual([1, 1, 1])
  await notes.revise(userId, id, (stored) => ({
    userId,
    beverageId: id,
    stars: (stored?.stars ?? 0) + 3,
  }))
  expect(await stars()).toEqual([4, 4, 4])
  await notes.remove(userId, id)
  expect(await stars()).toEqual([undefined])
})
