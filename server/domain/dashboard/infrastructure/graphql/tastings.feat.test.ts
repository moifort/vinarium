import { expect, mock, test } from 'bun:test'
import { graphql } from 'graphql'
import type { UserId } from '~/domain/shared/types'
import { fakeDb, resetFakeFirestore } from '~/test/fake-firestore'

mock.module('~/system/firebase', () => ({ db: fakeDb }))
const { schema } = await import('~/domain/shared/graphql/schema')
const { beverageSatelliteLoaders } = await import('~/domain/shared/graphql/loaders')

test('a home tasting can be unrated and independent of favorites', async () => {
  const fake = resetFakeFirestore()
  const userId = 'viewer' as UserId
  const favorite = '11111111-1111-4111-8111-111111111111'
  const other = '22222222-2222-4222-8222-222222222222'
  for (const id of [favorite, other]) {
    fake.seed('beverages', id, {
      id,
      userId,
      name: 'Cuvée',
      beverageType: 'wine',
      createdAt: new Date('2025-01-01'),
      updatedAt: new Date('2025-01-01'),
    })
  }
  fake.seed('tasting', `${userId}~${favorite}`, {
    userId,
    beverageId: favorite,
    consumedDate: new Date('2026-02-01'),
    favorite: true,
    rating: 4,
  })
  fake.seed('tasting', `${userId}~${other}`, {
    userId,
    beverageId: other,
    consumedDate: new Date('2026-02-02'),
  })
  const result = await graphql({
    schema,
    source:
      '{ dashboard { recentTastings { id tastingDate rating isFavorite } favorites { id } } }',
    contextValue: { userId, loaders: beverageSatelliteLoaders(userId) },
  })
  expect(result.errors).toBeUndefined()
  expect(result.data).toEqual({
    dashboard: {
      recentTastings: [
        { id: other, tastingDate: '2026-02-02T00:00:00.000Z', rating: null, isFavorite: false },
        { id: favorite, tastingDate: '2026-02-01T00:00:00.000Z', rating: 4, isFavorite: true },
      ],
      favorites: [{ id: favorite }],
    },
  })
})
