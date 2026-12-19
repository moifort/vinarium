import { beforeEach, describe, expect, mock, test } from 'bun:test'
import { graphql } from 'graphql'
import type { UserId } from '~/domain/shared/types'
import { fakeDb, resetFakeFirestore } from '~/test/fake-firestore'

mock.module('~/system/firebase', () => ({ db: fakeDb }))

const { schema } = await import('~/domain/shared/graphql/schema')
const { beverageSatelliteLoaders } = await import('~/domain/shared/graphql/loaders')

// The owner keeps the bottle in the shared cellar; the guest is their housemate;
// the stranger belongs to no household.
const owner = 'owner' as UserId
const guest = 'guest' as UserId
const stranger = 'stranger' as UserId
const wineId = '00000000-0000-4000-8000-000000000001'

let fake = resetFakeFirestore()
beforeEach(() => {
  fake = resetFakeFirestore()
  const member = (id: string, role: 'owner' | 'member') => ({
    userId: id,
    householdId: 'h1',
    displayName: `${id} name`,
    role,
    joinedAt: new Date('2026-01-01'),
  })
  fake.seed('household-members', 'owner', member('owner', 'owner'))
  fake.seed('household-members', 'guest', member('guest', 'member'))
  fake.seed('beverages', wineId, {
    id: wineId,
    userId: owner,
    name: 'Margaux',
    beverageType: 'wine',
    wine: { color: 'red' },
    createdAt: new Date('2026-01-01'),
    updatedAt: new Date('2026-01-01'),
  })
})

const execute = (source: string, userId: UserId = owner) =>
  graphql({
    schema,
    source,
    contextValue: { userId, event: undefined as never, loaders: beverageSatelliteLoaders(userId) },
  })

const comment = (id: string, userId: UserId, text: string, day: string) => ({
  id,
  beverageId: wineId,
  userId,
  text,
  createdAt: new Date(day),
  updatedAt: new Date(day),
})

const thread = async (userId: UserId = owner) => {
  const result = await execute(
    `{ beverage(id: "${wineId}") { comments { id text isMine authorName } } }`,
    userId,
  )
  expect(result.errors).toBeUndefined()
  return (result.data?.beverage as { comments: Record<string, unknown>[] }).comments
}

describe('Beverage.comments', () => {
  test('reads the thread oldest first, with who wrote each comment', async () => {
    fake.seed('comments', 'c2', comment('c2', guest, 'Encore mieux le lendemain', '2026-03-02'))
    fake.seed('comments', 'c1', comment('c1', owner, 'Cassis et cèdre', '2026-03-01'))

    expect(await thread()).toEqual([
      { id: 'c1', text: 'Cassis et cèdre', isMine: true, authorName: null },
      { id: 'c2', text: 'Encore mieux le lendemain', isMine: false, authorName: 'guest name' },
    ])
  })

  test('is empty when nobody wrote anything', async () => {
    expect(await thread()).toEqual([])
  })

  test('costs one query for every thirty bottles of a page', async () => {
    fake.seed('comments', 'c1', comment('c1', owner, 'Cassis', '2026-03-01'))
    const loaders = beverageSatelliteLoaders(owner)
    const ids = Array.from({ length: 40 }, (_, i) => (i === 0 ? wineId : `w${i}`))
    const before = { docReads: fake.docReads, queryReads: fake.queryReads }

    const threads = await Promise.all(ids.map((id) => loaders.comments.load(id as never)))

    expect(threads[0]?.map(({ id }) => String(id))).toEqual(['c1'])
    expect(threads[1]).toEqual([])
    expect(fake.queryReads - before.queryReads).toBe(2)
    expect(fake.docReads - before.docReads).toBe(0)
  })
})

describe('addComment', () => {
  test('writes a comment at the foot of the thread', async () => {
    fake.seed('comments', 'c1', comment('c1', owner, 'Cassis', '2026-03-01'))

    const result = await execute(
      `mutation { addComment(beverageId: "${wineId}", text: "  Tanins fondus  ") { text isMine } }`,
    )

    expect(result.errors).toBeUndefined()
    expect(result.data?.addComment).toEqual({ text: 'Tanins fondus', isMine: true })
    expect((await thread()).map(({ text }) => text)).toEqual(['Cassis', 'Tanins fondus'])
  })

  test('lets a housemate write on a bottle of the shared cellar', async () => {
    const result = await execute(
      `mutation { addComment(beverageId: "${wineId}", text: "Pour Noël") { text } }`,
      guest,
    )

    expect(result.errors).toBeUndefined()
    expect(await thread()).toMatchObject([{ text: 'Pour Noël', isMine: false }])
  })

  test('refuses a bottle the caller cannot see', async () => {
    const result = await execute(
      `mutation { addComment(beverageId: "${wineId}", text: "Intrus") { text } }`,
      stranger,
    )

    expect(result.errors?.[0]?.extensions?.code).toBe('NOT_FOUND')
    expect(fake.snapshot('comments').size).toBe(0)
  })

  test('refuses a blank text', async () => {
    const result = await execute(
      `mutation { addComment(beverageId: "${wineId}", text: "   ") { text } }`,
    )

    expect(result.errors).toBeDefined()
    expect(fake.snapshot('comments').size).toBe(0)
  })
})

describe('editComment', () => {
  test('rewrites its own comment and keeps its place', async () => {
    fake.seed('comments', 'c1', comment('c1', owner, 'Fermé', '2026-03-01'))

    const result = await execute(`mutation { editComment(id: "c1", text: "Ouvert") { text } }`)

    expect(result.errors).toBeUndefined()
    const saved = fake.snapshot('comments').get('c1')
    expect(saved?.text).toBe('Ouvert')
    expect(saved?.createdAt).toEqual(new Date('2026-03-01'))
  })

  test("answers not-found on someone else's comment and leaves it", async () => {
    fake.seed('comments', 'c1', comment('c1', owner, 'Fermé', '2026-03-01'))

    const result = await execute(
      `mutation { editComment(id: "c1", text: "Pirate") { text } }`,
      guest,
    )

    expect(result.errors?.[0]?.extensions?.code).toBe('NOT_FOUND')
    expect(fake.snapshot('comments').get('c1')?.text).toBe('Fermé')
  })
})

describe('deleteComment', () => {
  test('deletes its own comment', async () => {
    fake.seed('comments', 'c1', comment('c1', guest, 'Pour Noël', '2026-03-01'))

    const result = await execute(`mutation { deleteComment(id: "c1") }`, guest)

    expect(result.errors).toBeUndefined()
    expect(fake.snapshot('comments').get('c1')).toBeUndefined()
  })

  test("answers not-found on someone else's comment and leaves it", async () => {
    fake.seed('comments', 'c1', comment('c1', guest, 'Pour Noël', '2026-03-01'))

    const result = await execute(`mutation { deleteComment(id: "c1") }`)

    expect(result.errors?.[0]?.extensions?.code).toBe('NOT_FOUND')
    expect(fake.snapshot('comments').get('c1')).toBeDefined()
  })
})

// Builds released before the thread still read and write the two old fields.
describe('the notes of builds released before the thread', () => {
  test('read the comments they became', async () => {
    fake.seed(
      'comments',
      `bottle_${wineId}`,
      comment(`bottle_${wineId}`, owner, 'À carafer', '2026-01-01'),
    )
    fake.seed(
      'comments',
      `tasting_owner_${wineId}`,
      comment(`tasting_owner_${wineId}`, owner, 'Superbe', '2026-02-01'),
    )
    fake.seed('comments', 'c1', comment('c1', owner, 'Un autre mot', '2026-03-01'))
    fake.seed('tasting', `owner_${wineId}`, { userId: owner, beverageId: wineId, rating: 5 })

    const result = await execute(
      `{ beverage(id: "${wineId}") { notes consumption { tastingNotes } } }`,
    )

    expect(result.errors).toBeUndefined()
    expect(result.data?.beverage).toEqual({
      notes: 'À carafer',
      consumption: { tastingNotes: 'Superbe' },
    })
  })

  test('a housemate reads their own tasting note, not the owner one', async () => {
    fake.seed(
      'comments',
      `tasting_owner_${wineId}`,
      comment(`tasting_owner_${wineId}`, owner, 'Superbe', '2026-02-01'),
    )
    fake.seed(
      'comments',
      `tasting_guest_${wineId}`,
      comment(`tasting_guest_${wineId}`, guest, 'Trop jeune', '2026-02-02'),
    )
    fake.seed('tasting', `guest_${wineId}`, { userId: guest, beverageId: wineId, rating: 2 })

    const result = await execute(
      `{ beverage(id: "${wineId}") { consumption { tastingNotes } } }`,
      guest,
    )

    expect(result.data?.beverage).toEqual({ consumption: { tastingNotes: 'Trop jeune' } })
  })

  test('write the bottle note into the thread, and a new comment leaves it alone', async () => {
    await execute(
      `mutation { updateBeverage(id: "${wineId}", input: { notes: "À garder" }) { id } }`,
    )
    await execute(`mutation { addComment(beverageId: "${wineId}", text: "Bu à Noël") { id } }`)

    const result = await execute(`{ beverage(id: "${wineId}") { notes comments { text } } }`)

    expect(result.data?.beverage).toEqual({
      notes: 'À garder',
      comments: [{ text: 'À garder' }, { text: 'Bu à Noël' }],
    })
  })
})
