import { beforeEach, describe, expect, mock, test } from 'bun:test'
import { graphql } from 'graphql'
import type { Beverage } from '~/domain/beverage/types'
import { wineKeyOf } from '~/domain/pricing/business-rules'
import type { UserId } from '~/domain/shared/types'
import { fakeDb, resetFakeFirestore } from '~/test/fake-firestore'

mock.module('~/system/firebase', () => ({ db: fakeDb }))

const { schema } = await import('~/domain/shared/graphql/schema')
const { beverageSatelliteLoaders } = await import('~/domain/shared/graphql/loaders')

const userId = 'user-1' as UserId
const id = '00000000-0000-4000-8000-000000000001'

let fake = resetFakeFirestore()
beforeEach(() => {
  fake = resetFakeFirestore()
})

const seed = ({ placed = true, ...over }: Record<string, unknown> = {}) => {
  const wine = {
    id,
    userId,
    name: 'Margaux',
    beverageType: 'wine',
    wine: { color: 'red', vintage: 2015 },
    purchase: { price: 24 },
    createdAt: new Date('2026-01-01'),
    updatedAt: new Date('2026-01-01'),
    ...over,
  }
  fake.seed('beverages', id, wine)
  const key = wineKeyOf(wine as unknown as Beverage)
  fake.seed('price-histories', key, {
    key,
    readings: [{ price: 34, at: new Date('2026-03-01') }],
    lookedUpAt: new Date('2026-03-01'),
  })
  if (placed)
    fake.seed('cellar', `${userId}~${id}`, {
      userId,
      beverageId: id,
      row: 0,
      col: 0,
      createdAt: new Date('2026-01-01'),
      updatedAt: new Date('2026-01-01'),
    })
}

const trend = async () => {
  const result = await graphql({
    schema,
    source: `query { beverage(id: "${id}") { priceTrend { points { price at } } } }`,
    contextValue: { userId, event: undefined as never, loaders: beverageSatelliteLoaders(userId) },
  })
  expect(result.errors).toBeUndefined()
  return (result.data?.beverage as { priceTrend: unknown }).priceTrend
}

describe('Beverage.priceTrend', () => {
  test('gives the price at entry, then the readings, for two document reads and the slot', async () => {
    seed()
    const before = { docReads: fake.docReads, queryReads: fake.queryReads }
    const answer = JSON.parse(JSON.stringify(await trend()))
    expect(answer.points).toEqual([
      { price: 24, at: '2026-01-01T00:00:00.000Z' },
      { price: 34, at: '2026-03-01T00:00:00.000Z' },
    ])
    expect(fake.docReads - before.docReads).toBe(2)
    expect(fake.queryReads - before.queryReads).toBe(1)
  })

  test('is null once the bottle has left the cellar', async () => {
    seed({ placed: false })
    expect(await trend()).toBeNull()
  })

  test('is null for a beer', async () => {
    seed({ beverageType: 'beer', wine: undefined })
    expect(await trend()).toBeNull()
  })
})
