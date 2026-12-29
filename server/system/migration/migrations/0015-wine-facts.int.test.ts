import { beforeEach, describe, expect, test } from 'bun:test'
import { createFakeFirestore, type FakeFirestore } from '~/test/fake-firestore'
import { migration0015 } from './0015-wine-facts'

const ADDED = new Date('2026-10-01T10:00:00Z')

const leah = {
  id: 'b1',
  userId: 'u1',
  beverageType: 'wine',
  name: 'Seresin Leah Pinot Noir 2016',
  producer: 'Seresin',
  region: 'Marlborough',
  wine: { color: 'red', vintage: 2016, cuvee: 'Leah', appellation: 'Marlborough' },
  createdAt: ADDED,
  updatedAt: ADDED,
}

let fake: FakeFirestore
beforeEach(() => {
  fake = createFakeFirestore()
  fake.seed('beverages', 'b1', leah)
})

const migrate = () => migration0015.migrate({ db: fake.db })

describe('migration 0015 wine-facts', () => {
  test('fills what the wine lacks and keeps the rest', async () => {
    expect(await migrate()).toEqual({ ok: true, transformed: 1 })

    expect(fake.snapshot('beverages').get('b1')).toEqual({
      ...leah,
      wine: { ...leah.wine, classification: 'Indication Géographique' },
    })
  })

  test('writes nothing when it runs again', async () => {
    await migrate()
    expect(await migrate()).toEqual({ ok: true, transformed: 0 })
  })
})
