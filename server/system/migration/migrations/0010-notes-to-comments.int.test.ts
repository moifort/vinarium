import { beforeEach, describe, expect, test } from 'bun:test'
import { createFakeFirestore, type FakeFirestore } from '~/test/fake-firestore'
import { migration0010 } from './0010-notes-to-comments'

let fake: FakeFirestore

beforeEach(() => {
  fake = createFakeFirestore()
})

const added = new Date('2026-01-10')
const drunk = new Date('2026-02-14')

describe('migration 0010 notes-to-comments', () => {
  test("moves the owner's note into their comment, dated with the bottle", async () => {
    fake.seed('beverages', 'w1', {
      id: 'w1',
      userId: 'u1',
      name: 'Margaux',
      notes: ' À carafer ',
      createdAt: added,
    })

    await migration0010.migrate({ db: fake.db })

    expect(fake.snapshot('beverages').get('w1')).toEqual({
      id: 'w1',
      userId: 'u1',
      name: 'Margaux',
      createdAt: added,
    })
    expect(fake.snapshot('comments').get('u1_w1')).toEqual({
      id: 'u1_w1',
      beverageId: 'w1',
      userId: 'u1',
      text: 'À carafer',
      createdAt: added,
      updatedAt: added,
    })
  })

  test("moves each tasting note into its author's comment, dated with the tasting", async () => {
    fake.seed('tasting', 'u1_w1', {
      userId: 'u1',
      beverageId: 'w1',
      rating: 4,
      tastingNotes: 'Superbe',
      consumedDate: drunk,
    })
    fake.seed('tasting', 'u2_w1', { userId: 'u2', beverageId: 'w1', tastingNotes: 'Trop jeune' })

    await migration0010.migrate({ db: fake.db })

    expect(fake.snapshot('tasting').get('u1_w1')).toEqual({
      userId: 'u1',
      beverageId: 'w1',
      rating: 4,
      consumedDate: drunk,
    })
    expect(fake.snapshot('comments').get('u1_w1')).toMatchObject({
      userId: 'u1',
      beverageId: 'w1',
      text: 'Superbe',
    })
    expect(fake.snapshot('comments').get('u1_w1')?.createdAt).toEqual(drunk)
    expect(fake.snapshot('comments').get('u2_w1')).toMatchObject({
      userId: 'u2',
      text: 'Trop jeune',
    })
  })

  test('drops a blank note without writing a comment', async () => {
    fake.seed('tasting', 'u1_w1', { userId: 'u1', beverageId: 'w1', tastingNotes: '  ' })

    await migration0010.migrate({ db: fake.db })

    expect(fake.snapshot('tasting').get('u1_w1')).toEqual({ userId: 'u1', beverageId: 'w1' })
    expect(fake.snapshot('comments').size).toBe(0)
  })

  test('keeps a comment written since the deploy over the stale field', async () => {
    fake.seed('beverages', 'w1', { id: 'w1', userId: 'u1', notes: 'Ancien' })
    fake.seed('comments', 'u1_w1', {
      id: 'u1_w1',
      beverageId: 'w1',
      userId: 'u1',
      text: 'Récent',
    })

    await migration0010.migrate({ db: fake.db })

    expect(fake.snapshot('comments').get('u1_w1')?.text).toBe('Récent')
    expect(fake.snapshot('beverages').get('w1')).not.toHaveProperty('notes')
  })

  test('changes nothing on a second run', async () => {
    fake.seed('beverages', 'w1', { id: 'w1', userId: 'u1', notes: 'À carafer' })
    fake.seed('tasting', 'u1_w1', { userId: 'u1', beverageId: 'w1', tastingNotes: 'Superbe' })

    await migration0010.migrate({ db: fake.db })
    const second = await migration0010.migrate({ db: fake.db })

    expect(second).toEqual({ ok: true, transformed: 0 })
    expect(fake.snapshot('comments').size).toBe(1)
  })

  test("keeps the owner's tasting note over their bottle note", async () => {
    fake.seed('beverages', 'w1', { id: 'w1', userId: 'u1', notes: 'Pour les 40 ans de Paul' })
    fake.seed('tasting', 'u1_w1', { userId: 'u1', beverageId: 'w1', tastingNotes: 'Superbe' })

    await migration0010.migrate({ db: fake.db })

    expect(fake.snapshot('comments').get('u1_w1')?.text).toBe('Superbe')
    expect(fake.snapshot('beverages').get('w1')).not.toHaveProperty('notes')
  })
})
