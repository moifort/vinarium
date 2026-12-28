import { beforeEach, describe, expect, test } from 'bun:test'
import { createFakeFirestore, type FakeFirestore } from '~/test/fake-firestore'
import { migration0014 } from './0014-wine-facts'

const ADDED = new Date('2026-10-01T10:00:00Z')

const pintia = {
  id: 'b1',
  userId: 'u1',
  beverageType: 'wine',
  name: 'PINTIA',
  producer: 'Bodegas Pintia (Tempos Vega Sicilia)',
  region: 'Castille-et-León',
  wine: { color: 'red', vintage: 2018, classification: 'Denominación de Origen' },
  createdAt: ADDED,
  updatedAt: ADDED,
}

let fake: FakeFirestore
beforeEach(() => {
  fake = createFakeFirestore()
  fake.seed('beverages', 'b1', pintia)
})

const migrate = () => migration0014.migrate({ db: fake.db })

describe('migration 0014 wine-facts', () => {
  test('fills what the wine lacks and keeps the rest', async () => {
    expect(await migrate()).toEqual({ ok: true, transformed: 1 })

    expect(fake.snapshot('beverages').get('b1')).toEqual({
      ...pintia,
      alcoholContent: 15,
      wine: { ...pintia.wine, servingTemperature: 18 },
    })
  })

  test('writes nothing when it runs again', async () => {
    await migrate()
    expect(await migrate()).toEqual({ ok: true, transformed: 0 })
  })
})
