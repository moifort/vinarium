import { expect, mock, test } from 'bun:test'
import { graphql } from 'graphql'
import type { UserId } from '~/domain/shared/types'
import { fakeDb, resetFakeFirestore } from '~/test/fake-firestore'

mock.module('~/system/firebase', () => ({ db: fakeDb }))
const { schema } = await import('~/domain/shared/graphql/schema')
const { beverageSatelliteLoaders } = await import('~/domain/shared/graphql/loaders')

test('a cellar details the known kinds of its spirits and beers', async () => {
  const fake = resetFakeFirestore()
  const userId = 'viewer' as UserId
  const drinks = [
    { beverageType: 'spirit', subtype: 'whisky' },
    { beverageType: 'spirit' },
    { beverageType: 'beer', subtype: 'ipa' },
  ]
  for (const [col, drink] of drinks.entries()) {
    const id = `1111111${col}-1111-4111-8111-111111111111`
    const createdAt = new Date('2026-01-01')
    fake.seed('beverages', id, { id, userId, name: 'Flacon', ...drink, createdAt })
    fake.seed('cellar', `${userId}~${id}`, {
      userId,
      beverageId: id,
      row: 0,
      col,
      createdAt,
      updatedAt: createdAt,
    })
  }
  const result = await graphql({
    schema,
    source: `{ dashboard { cellarStatistics {
      spirits spiritTypes { subtype count } beers beerTypes { subtype count }
    } } }`,
    contextValue: { userId, loaders: beverageSatelliteLoaders(userId) },
  })
  expect(result.errors).toBeUndefined()
  expect(result.data).toEqual({
    dashboard: {
      cellarStatistics: [
        {
          spirits: 2,
          spiritTypes: [{ subtype: 'WHISKY', count: 1 }],
          beers: 1,
          beerTypes: [{ subtype: 'IPA', count: 1 }],
        },
      ],
    },
  })
})
