import { beforeEach, describe, expect, mock, test } from 'bun:test'
import { graphql } from 'graphql'
import type { UserId } from '~/domain/shared/types'
import { fakeDb, resetFakeFirestore } from '~/test/fake-firestore'

mock.module('~/system/firebase', () => ({ db: fakeDb }))

const { schema } = await import('~/domain/shared/graphql/schema')
const { beverageSatelliteLoaders } = await import('~/domain/shared/graphql/loaders')

const userId = 'u1' as UserId

let fake = resetFakeFirestore()
beforeEach(() => {
  fake = resetFakeFirestore()
})

const people = () =>
  graphql({
    schema,
    source: '{ people { name gave received recommended tasted } }',
    contextValue: { userId, event: undefined as never, loaders: beverageSatelliteLoaders(userId) },
  })

const seed = (collection: string, owner: string, beverageId: string, data: object) =>
  fake.seed(collection, `${owner}~${beverageId}`, { userId: owner, beverageId, ...data })

describe('people query', () => {
  test('gathers everyone the user named, whatever the part', async () => {
    seed('gift', 'u1', 'b1', { received: { from: 'Marie Dupont' } })
    seed('gift', 'u1', 'b2', { given: { date: new Date('2026-12-01'), recipientName: 'Alice' } })
    seed('recommendation', 'u1', 'b1', { recommenderName: 'Marc Lefèvre' })
    seed('tasting', 'u1', 'b1', { contacts: ['Marie Dupont', 'Alice'] })
    seed('tasting', 'u1', 'b2', { contacts: ['Marie Dupont'] })

    const result = await people()

    expect(result.errors).toBeUndefined()
    expect(result.data).toEqual({
      people: [
        { name: 'Marie Dupont', gave: 1, received: 0, recommended: 0, tasted: 2 },
        { name: 'Alice', gave: 0, received: 1, recommended: 0, tasted: 1 },
        { name: 'Marc Lefèvre', gave: 0, received: 0, recommended: 1, tasted: 0 },
      ],
    })
  })

  test('answers an empty list when nobody was named', async () => {
    const result = await people()
    expect(result.errors).toBeUndefined()
    expect(result.data).toEqual({ people: [] })
  })

  test('never lists the names another account wrote', async () => {
    seed('gift', 'u2', 'b1', { received: { from: 'Someone Else' } })
    seed('recommendation', 'u2', 'b1', { recommenderName: 'Someone Else' })
    seed('tasting', 'u2', 'b1', { contacts: ['Someone Else'] })

    expect((await people()).data).toEqual({ people: [] })
  })

  test('reads three queries and only the documents that can name someone', async () => {
    seed('gift', 'u1', 'b1', { received: { from: 'Marie Dupont' } })
    seed('tasting', 'u1', 'b1', { contacts: ['Marie Dupont'] })
    for (let index = 0; index < 20; index++)
      seed('tasting', 'u1', `rated-${index}`, { rating: 4, ...(index % 2 && { contacts: [] }) })

    await people()

    expect(fake.queryReads).toBe(3)
    expect(fake.docReads).toBe(0)
    // The gift, the shared tasting, and the one read an empty query is billed.
    expect(fake.queryDocReads).toBe(3)
  })
})
