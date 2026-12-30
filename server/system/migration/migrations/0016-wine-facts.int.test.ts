import { beforeEach, describe, expect, test } from 'bun:test'
import { createFakeFirestore, type FakeFirestore } from '~/test/fake-firestore'
import { migration0016 } from './0016-wine-facts'

const ADDED = new Date('2026-10-01T10:00:00Z')

const filhot = {
  id: 'b1',
  userId: 'u1',
  beverageType: 'wine',
  name: 'Château Filhot',
  producer: 'Château Filhot',
  region: 'Bordeaux',
  wine: { color: 'white', vintage: 2020, appellation: 'Sauternes' },
  createdAt: ADDED,
  updatedAt: ADDED,
}

let fake: FakeFirestore
beforeEach(() => {
  fake = createFakeFirestore()
  fake.seed('beverages', 'b1', filhot)
})

const migrate = () => migration0016.migrate({ db: fake.db })

describe('migration 0016 wine-facts', () => {
  test('fills what the wine lacks and keeps the rest', async () => {
    expect(await migrate()).toEqual({ ok: true, transformed: 1 })

    expect(fake.snapshot('beverages').get('b1')).toEqual({
      ...filhot,
      wine: { ...filhot.wine, servingTemperature: 10 },
    })
  })

  test('writes nothing when it runs again', async () => {
    await migrate()
    expect(await migrate()).toEqual({ ok: true, transformed: 0 })
  })
})
