import { expect, mock, spyOn, test } from 'bun:test'
import { graphql } from 'graphql'
import type { UserId } from '~/domain/shared/types'
import { fakeDb, resetFakeFirestore } from '~/test/fake-firestore'

mock.module('~/system/firebase', () => ({ db: fakeDb }))
const { schema } = await import('~/domain/shared/graphql/schema')
const { beverageSatelliteLoaders } = await import('~/domain/shared/graphql/loaders')

test('home stays independent from retail lookup, which shares only the producer and fails softly', async () => {
  const fake = resetFakeFirestore()
  const userId = 'private-user' as UserId
  const id = '22222222-2222-4222-8222-222222222222'
  const producer = 'Domaine de la Plage'
  fake.seed('beverages', id, {
    id,
    userId,
    name: 'Reserve',
    producer,
    beverageType: 'wine',
    wine: { color: 'red', vintage: 2018 },
    purchase: { price: 150 },
    createdAt: new Date(),
    updatedAt: new Date(),
  })
  fake.seed('tasting', `${userId}_${id}`, { userId, beverageId: id, favorite: true, rating: 5 })
  const read = (fields: string, viewer = userId) =>
    graphql({
      schema,
      source: `{dashboard{rebuy{id ${fields}}}}`,
      contextValue: { userId: viewer, loaders: beverageSatelliteLoaders(viewer) },
    })
  const fetch = spyOn(globalThis, 'fetch').mockResolvedValue(new Response(null, { status: 503 }))
  try {
    const home = await read('name vintage rating isFavorite estimatedPrice')
    expect(home.errors).toBeUndefined()
    expect(home.data).toMatchObject({
      dashboard: {
        rebuy: [
          { id, name: 'Reserve', vintage: 2018, rating: 5, isFavorite: true, estimatedPrice: 150 },
        ],
      },
    })
    expect(fetch).not.toHaveBeenCalled()
    const fields = 'isFavorite estimatedPrice offer { euroCents url merchant checkedAt }'
    expect((await read(fields, 'other' as UserId)).data).toEqual({ dashboard: { rebuy: [] } })
    expect(fetch).not.toHaveBeenCalled()
    const prices = await read(fields)
    expect(prices.errors).toBeUndefined()
    expect(prices.data).toEqual({
      dashboard: { rebuy: [{ id, isFavorite: true, estimatedPrice: 150, offer: null }] },
    })
    expect(fetch).toHaveBeenCalledTimes(1)
    const [url, options] = fetch.mock.calls[0] ?? []
    const endpoint = new URL(String(url))
    expect(endpoint.origin).toBe('https://lacompagniedesbonnesbouteilles.fr')
    expect(endpoint.searchParams.get('search')).toBe(producer)
    expect(String(url)).not.toContain(userId)
    expect(String(url)).not.toContain(id)
    expect(options?.headers).toBeUndefined()
    expect(options?.body).toBeUndefined()
  } finally {
    fetch.mockRestore()
  }
})
