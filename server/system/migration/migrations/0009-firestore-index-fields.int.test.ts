import { describe, expect, mock, test } from 'bun:test'
import { fakeDb, resetFakeFirestore } from '~/test/fake-firestore'

mock.module('~/system/firebase', () => ({ db: fakeDb }))

const { migration0009 } = await import('./0009-firestore-index-fields')

describe('migration 0009 — firestore-index-fields', () => {
  test('backfills _sort keys on beverages (with explicit nulls) and cellarId on legacy bottles', async () => {
    const fake = resetFakeFirestore()
    fake.seed('household-members', 'u-hh', { userId: 'u-hh', householdId: 'h1' })
    fake.seed('beverages', 'w1', {
      id: 'w1',
      userId: 'u-solo',
      name: 'Margaux',
      beverageType: 'wine',
      region: 'Bordeaux',
      purchase: { price: 85 },
      wine: { color: 'red', vintage: 2018 },
    })
    fake.seed('beverages', 'b1', {
      id: 'b1',
      userId: 'u-solo',
      name: 'IPA',
      beverageType: 'beer',
    })
    fake.seed('cellar', 'u-solo_w1', { userId: 'u-solo', beverageId: 'w1', row: 0, col: 0 })
    fake.seed('cellar', 'u-hh_b1', { userId: 'u-hh', beverageId: 'b1', row: 0, col: 1 })
    fake.seed('cellar', 'u-solo_keep', {
      userId: 'u-solo',
      beverageId: 'keep',
      cellarId: 'garage-1',
      row: 1,
      col: 0,
    })

    const first = await migration0009.migrate({ db: fake.db })

    expect(first).toEqual({ ok: true, transformed: 4 })
    expect(fake.snapshot('beverages').get('w1')?._sort).toEqual({
      vintage: 2018,
      region: 'Bordeaux',
      color: 'red',
      price: 85,
    })
    expect(fake.snapshot('beverages').get('b1')?._sort).toEqual({
      vintage: null,
      region: null,
      color: null,
      price: null,
    })
    expect(fake.snapshot('cellar').get('u-solo_w1')?.cellarId).toBe('usr_u-solo')
    expect(fake.snapshot('cellar').get('u-hh_b1')?.cellarId).toBe('hh_h1')
    expect(fake.snapshot('cellar').get('u-solo_keep')?.cellarId).toBe('garage-1')

    // Idempotent: a second run changes nothing.
    const second = await migration0009.migrate({ db: fake.db })
    expect(second).toEqual({ ok: true, transformed: 0 })
  })
})
