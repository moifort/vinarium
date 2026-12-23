import { beforeEach, describe, expect, mock, test } from 'bun:test'
import { graphql } from 'graphql'
import type { UserId } from '~/domain/shared/types'
import { fakeDb, resetFakeFirestore } from '~/test/fake-firestore'

mock.module('~/system/firebase', () => ({ db: fakeDb }))

const { schema } = await import('~/domain/shared/graphql/schema')
const { beverageSatelliteLoaders } = await import('~/domain/shared/graphql/loaders')

// The viewer is the invited member: they own nothing, the cellar is the owner's.
const guest = 'guest' as UserId

let fake = resetFakeFirestore()
beforeEach(() => {
  fake = resetFakeFirestore()
})

const execute = (source: string, userId: UserId = guest) =>
  graphql({
    schema,
    source,
    contextValue: { userId, event: undefined as never, loaders: beverageSatelliteLoaders(userId) },
  })

const member = (id: string, role: 'owner' | 'member') => ({
  userId: id,
  householdId: 'h1',
  displayName: `${id} name`,
  role,
  joinedAt: new Date('2026-01-01'),
})

const seedSharedCellar = () => {
  fake.seed('household-members', 'owner', member('owner', 'owner'))
  fake.seed('household-members', 'guest', member('guest', 'member'))
  fake.seed('beverages', 'o1', {
    id: 'o1',
    userId: 'owner',
    name: 'Château Partagé',
    producer: 'Famille Partage',
    beverageType: 'wine',
    wine: { color: 'red' },
    createdAt: new Date('2026-01-01'),
    updatedAt: new Date('2026-01-01'),
  })
  fake.seed('cellar', 'owner_o1', {
    userId: 'owner',
    beverageId: 'o1',
    row: 0,
    col: 0,
    createdAt: new Date('2026-01-10'),
    updatedAt: new Date('2026-01-10'),
  })
  fake.seed('journal', 'j-owner', {
    userId: 'owner',
    beverageId: 'o1',
    type: 'in',
    row: 0,
    col: 0,
    date: new Date('2026-01-10'),
  })
}

describe('journalEvents query', () => {
  test('an invited member reads the shared cellar’s movements, named by their author', async () => {
    seedSharedCellar()

    const result = await execute(`
      query {
        journalEvents(limit: 15, offset: 0) {
          items { type beverageName beverageProducer position cellarId cellarName hasSlot actor { displayName isMine } }
          hasMore
        }
      }
    `)

    expect(result.errors).toBeUndefined()
    expect(result.data?.journalEvents).toMatchObject({
      items: [
        {
          type: 'IN',
          beverageName: 'Château Partagé',
          beverageProducer: 'Famille Partage',
          position: 'A1',
          hasSlot: true,
          cellarId: null,
          cellarName: null,
          actor: { displayName: 'owner name', isMine: false },
        },
      ],
      hasMore: false,
    })
  })

  test('historical names and IDs cost no cellar lookups, including on legacy open entries', async () => {
    seedSharedCellar()
    for (let index = 0; index < 12; ++index) {
      const cellar = { id: 'old-' + index, name: 'Cave ' + index }
      fake.seed('journal', 'record-' + index, {
        userId: 'owner',
        beverageId: 'o1',
        type: 'out',
        row: 0,
        col: 0,
        date: new Date(2026, 1, index + 1),
        ...(index % 2 ? { openCellar: cellar } : { gridCellar: cellar }),
      })
    }
    const complete = await execute('{ journalEvents { items { hasSlot cellarId cellarName } } }')
    expect(complete.errors).toBeUndefined()
    // One membership document and one wine. The only queries are members and movements.
    expect(fake.docReads).toBe(2)
    expect(fake.queryReads).toBe(2)
    expect(complete.data?.journalEvents).toEqual({
      items: expect.arrayContaining([
        { hasSlot: false, cellarId: 'old-11', cellarName: 'Cave 11' },
        { hasSlot: true, cellarId: 'old-10', cellarName: 'Cave 10' },
        { hasSlot: true, cellarId: null, cellarName: null },
      ]),
    })
  })

  test('keeps one cellar’s movements when asked for it', async () => {
    seedSharedCellar()
    const garage = 'b3b1f0f4-6a0e-4c55-9a0b-0d5a3c1f7e21'
    fake.seed('journal', 'j-garage', {
      userId: 'owner',
      beverageId: 'o1',
      type: 'out',
      row: 1,
      col: 2,
      date: new Date('2026-02-01'),
      gridCellar: { id: garage, name: 'Garage' },
    })

    const result = await execute(
      `{ journalEvents(cellarId: "${garage}") { items { type position cellarId } hasMore } }`,
    )

    expect(result.errors).toBeUndefined()
    expect(result.data?.journalEvents).toEqual({
      items: [{ type: 'OUT', position: 'B3', cellarId: garage }],
      hasMore: false,
    })
  })

  test('the owner’s own movements carry no name to badge', async () => {
    seedSharedCellar()

    const result = await execute(
      `query { journalEvents { items { actor { displayName isMine } } } }`,
      'owner' as UserId,
    )

    expect(result.errors).toBeUndefined()
    expect(result.data?.journalEvents).toMatchObject({
      items: [{ actor: { displayName: null, isMine: true } }],
    })
  })
})

describe('the per-wine history field', () => {
  test('a shared bottle carries the movements of whoever placed it', async () => {
    seedSharedCellar()

    const result = await execute(`
      query {
        beverages(limit: 10) {
          items { id history { type position actor { displayName isMine } } }
        }
      }
    `)

    expect(result.errors).toBeUndefined()
    expect(result.data?.beverages).toMatchObject({
      items: [
        {
          id: 'o1',
          history: [
            { type: 'IN', position: 'A1', actor: { displayName: 'owner name', isMine: false } },
          ],
        },
      ],
    })
  })
})

describe('dashboard query', () => {
  test('an invited member sees the shared cellar, its history named by author', async () => {
    seedSharedCellar()

    const result = await execute(`
      query {
        dashboard {
          bottleCount
          history { beverageName actor { displayName isMine } }
        }
      }
    `)

    expect(result.errors).toBeUndefined()
    expect(result.data?.dashboard).toMatchObject({
      bottleCount: 1,
      history: [
        { beverageName: 'Château Partagé', actor: { displayName: 'owner name', isMine: false } },
      ],
    })
  })
})
