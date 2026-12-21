import { beforeEach, describe, expect, mock, test } from 'bun:test'
import type { BeverageId } from '~/domain/beverage/types'
import type { UserId } from '~/domain/shared/types'
import { fakeDb, resetFakeFirestore } from '~/test/fake-firestore'
import { mockObjectStore } from '~/test/fake-object-store'

mock.module('~/system/firebase', () => ({ db: fakeDb }))
// Deleting a beverage or an account reaches the attachment store.
const fakeStorage = mockObjectStore()

const { BeverageUseCase } = await import('~/domain/beverage/use-case')

const userId = 'user-1' as UserId
const beverageId = 'w1' as BeverageId

const seedWineWithRelatedData = (fake: ReturnType<typeof resetFakeFirestore>) => {
  fake.seed('beverages', 'w1', { id: 'w1', userId, name: 'Château Test', color: 'red' })
  fake.seed('cellar', `${userId}~w1`, { userId, beverageId: 'w1', row: 0, col: 0 })
  fake.seed('tasting', `${userId}~w1`, { userId, beverageId: 'w1', rating: 4 })
  fake.seed('gift', `${userId}~w1`, { userId, beverageId: 'w1', recipient: 'Alice' })
  fake.seed('recommendation', `${userId}~w1`, { userId, beverageId: 'w1', source: 'Bob' })
  fake.seed('journal', 'j1', { type: 'in', userId, beverageId: 'w1', row: 0, col: 0 })
  fake.seed('journal', 'j2', { type: 'out', userId, beverageId: 'w1', row: 0, col: 0 })
  // The thread goes with the bottle, a housemate's comment included.
  fake.seed('comments', 'c1', { id: 'c1', userId, beverageId: 'w1', text: 'Cassis' })
  fake.seed('comments', 'c2', { id: 'c2', userId: 'housemate', beverageId: 'w1', text: 'Noël' })
  fake.seed('comments', 'c3', { id: 'c3', userId, beverageId: 'w2', text: 'Gardé' })
  // Unrelated data that must survive the removal
  fake.seed('beverages', 'w2', { id: 'w2', userId, name: 'Survivor', color: 'white' })
  fake.seed('journal', 'j3', { type: 'in', userId, beverageId: 'w2', row: 1, col: 1 })
  fake.seed('tasting', `${userId}~w2`, { userId, beverageId: 'w2', rating: 5 })
  // A photo on the wine about to be removed, so the deletion can be watched
  // reaching the bucket — or, on a failed commit, not reaching it.
  fakeStorage.put(`attachments/${userId}/w1/a1`)
}

let fake = resetFakeFirestore()

beforeEach(() => {
  fake = resetFakeFirestore()
  fakeStorage.reset()
})

describe('BeverageUseCase.removeCompletely', () => {
  test('erases the wine and every related entry in a single batch', async () => {
    seedWineWithRelatedData(fake)

    const result = await BeverageUseCase.removeCompletely(userId, beverageId)

    expect(result).toBeUndefined()

    // Atomicity contract: one batch, committed once, no writes outside it
    expect(fake.batches).toHaveLength(1)
    expect(fake.batches[0].commits).toBe(1)
    expect(fake.directWrites).toEqual([])

    // Only deletions — no journal bottle-out entry is written, it would
    // survive the journal wipe and point at a deleted wine
    const ops = fake.batches[0].ops
    expect(ops.every((op) => op.type === 'delete')).toBe(true)
    const deleted = ops.map((op) => `${op.ref.collection}/${op.ref.id}`).sort()
    expect(deleted).toEqual(
      [
        'beverages/w1',
        // Each satellite under its id and its legacy one, until migration 0011
        // has run in production.
        `cellar/${userId}~w1`,
        `cellar/${userId}_w1`,
        `tasting/${userId}~w1`,
        `tasting/${userId}_w1`,
        `gift/${userId}~w1`,
        `gift/${userId}_w1`,
        `recommendation/${userId}~w1`,
        `recommendation/${userId}_w1`,
        'journal/j1',
        'journal/j2',
        'comments/c1',
        'comments/c2',
      ].sort(),
    )

    // The wine is gone everywhere, unrelated data survives
    expect([...fake.snapshot('beverages').keys()]).toEqual(['w2'])
    expect([...fake.snapshot('journal').keys()]).toEqual(['j3'])
    expect([...fake.snapshot('comments').keys()]).toEqual(['c3'])
    expect([...fake.snapshot('tasting').keys()]).toEqual([`${userId}~w2`])
    expect(fake.snapshot('cellar').size).toBe(0)
    expect(fake.snapshot('gift').size).toBe(0)
    expect(fake.snapshot('recommendation').size).toBe(0)
    expect(fakeStorage.objects.size).toBe(0)
  })

  test('returns not-found and deletes nothing when the wine does not exist', async () => {
    fake.seed('beverages', 'w2', { id: 'w2', userId, name: 'Survivor', color: 'white' })

    const result = await BeverageUseCase.removeCompletely(userId, beverageId)

    expect(result).toBe('not-found')
    expect(fake.directWrites).toEqual([])
    for (const batch of fake.batches) expect(batch.ops).toEqual([])
    expect([...fake.snapshot('beverages').keys()]).toEqual(['w2'])
  })

  test('a failing commit leaves the wine and all related entries intact', async () => {
    seedWineWithRelatedData(fake)
    fake.failCommitsWith(new Error('firestore unavailable'))

    await expect(BeverageUseCase.removeCompletely(userId, beverageId)).rejects.toThrow(
      'firestore unavailable',
    )

    expect(fake.directWrites).toEqual([])
    expect(fake.snapshot('beverages').size).toBe(2)
    expect(fake.snapshot('cellar').size).toBe(1)
    expect(fake.snapshot('tasting').size).toBe(2)
    expect(fake.snapshot('gift').size).toBe(1)
    expect(fake.snapshot('recommendation').size).toBe(1)
    expect(fake.snapshot('journal').size).toBe(3)
    // The files above all: a bucket cannot be rolled back, so erasing them before
    // the commit would destroy photos the surviving bottle still points at.
    expect(fakeStorage.objects.size).toBe(1)
  })
})
