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

const comment = (userId: UserId, text: string, day: string) => ({
  id: `${userId}~${wineId}`,
  beverageId: wineId,
  userId,
  text,
  createdAt: new Date(day),
  updatedAt: new Date(day),
})
const seedComment = (userId: UserId, text: string, day: string) =>
  fake.seed('comments', `${userId}~${wineId}`, comment(userId, text, day))

const OPINIONS = 'opinions { comment rating favorite isMine authorName saidAt }'

const opinions = async (userId: UserId = owner) => {
  const result = await execute(`{ beverage(id: "${wineId}") { ${OPINIONS} } }`, userId)
  expect(result.errors).toBeUndefined()
  return (result.data?.beverage as { opinions: Record<string, unknown>[] }).opinions
}

describe('Beverage.opinions', () => {
  test("joins each person's comment with their stars and heart, oldest first", async () => {
    seedComment(guest, 'Encore mieux le lendemain', '2026-03-02')
    seedComment(owner, 'Cassis et cèdre', '2026-03-01')
    fake.seed('tasting', `guest~${wineId}`, {
      userId: guest,
      beverageId: wineId,
      rating: 4,
      favorite: true,
    })

    expect(await opinions()).toEqual([
      {
        comment: 'Cassis et cèdre',
        rating: null,
        favorite: false,
        isMine: true,
        authorName: null,
        saidAt: '2026-03-01T00:00:00.000Z',
      },
      {
        comment: 'Encore mieux le lendemain',
        rating: 4,
        favorite: true,
        isMine: false,
        authorName: 'guest name',
        saidAt: '2026-03-02T00:00:00.000Z',
      },
    ])
  })

  test('tells a housemate who only rated the bottle', async () => {
    fake.seed('tasting', `guest~${wineId}`, {
      userId: guest,
      beverageId: wineId,
      rating: 3,
      consumedDate: new Date('2026-02-01'),
    })

    expect(await opinions()).toMatchObject([{ comment: null, rating: 3, isMine: false }])
  })

  test('is empty when nobody said anything', async () => {
    expect(await opinions()).toEqual([])
  })

  test('costs one query per thirty bottles of a page, for comments and for tastings', async () => {
    seedComment(owner, 'Cassis', '2026-03-01')
    const loaders = beverageSatelliteLoaders(owner)
    const ids = Array.from({ length: 40 }, (_, i) => (i === 0 ? wineId : `w${i}`))
    const before = { docReads: fake.docReads, queryReads: fake.queryReads }

    const [comments] = await Promise.all([
      Promise.all(ids.map((id) => loaders.comments.load(id as never))),
      Promise.all(ids.map((id) => loaders.tastings.load(id as never))),
    ])

    expect(comments[0]?.map(({ text }) => String(text))).toEqual(['Cassis'])
    expect(comments[1]).toEqual([])
    expect(fake.queryReads - before.queryReads).toBe(4)
    expect(fake.docReads - before.docReads).toBe(0)
  })
})

describe('setComment', () => {
  test('writes the caller comment and returns the bottle', async () => {
    const result = await execute(
      `mutation { setComment(beverageId: "${wineId}", text: "  Tanins fondus  ") { id ${OPINIONS} } }`,
    )

    expect(result.errors).toBeUndefined()
    expect(result.data?.setComment).toMatchObject({
      id: wineId,
      opinions: [{ comment: 'Tanins fondus', isMine: true }],
    })
  })

  test('rewrites it in place, keeping its first date', async () => {
    seedComment(owner, 'Fermé', '2026-03-01')

    await execute(`mutation { setComment(beverageId: "${wineId}", text: "Ouvert") { id } }`)

    const saved = fake.snapshot('comments').get(`owner~${wineId}`)
    expect(saved?.text).toBe('Ouvert')
    expect(saved?.createdAt).toEqual(new Date('2026-03-01'))
    expect(fake.snapshot('comments').size).toBe(1)
  })

  test('erases it without text', async () => {
    seedComment(guest, 'Pour Noël', '2026-03-01')

    const result = await execute(`mutation { setComment(beverageId: "${wineId}") { id } }`, guest)

    expect(result.errors).toBeUndefined()
    expect(fake.snapshot('comments').size).toBe(0)
  })

  test("lets a housemate write their own, never touching the owner's", async () => {
    seedComment(owner, 'Cassis', '2026-03-01')

    await execute(
      `mutation { setComment(beverageId: "${wineId}", text: "Pour Noël") { id } }`,
      guest,
    )

    expect(fake.snapshot('comments').get(`owner~${wineId}`)?.text).toBe('Cassis')
    expect(fake.snapshot('comments').get(`guest~${wineId}`)?.text).toBe('Pour Noël')
  })

  test('refuses a bottle the caller cannot see', async () => {
    const result = await execute(
      `mutation { setComment(beverageId: "${wineId}", text: "Intrus") { id } }`,
      stranger,
    )

    expect(result.errors?.[0]?.extensions?.code).toBe('NOT_FOUND')
    expect(fake.snapshot('comments').size).toBe(0)
  })

  test('refuses a blank text', async () => {
    const result = await execute(
      `mutation { setComment(beverageId: "${wineId}", text: "   ") { id } }`,
    )

    expect(result.errors).toBeDefined()
    expect(fake.snapshot('comments').size).toBe(0)
  })
})

// Builds released before comments still read and write the two old fields.
describe('the notes of builds released before comments', () => {
  test("read their author's comment", async () => {
    seedComment(owner, 'Superbe', '2026-02-01')
    fake.seed('tasting', `owner~${wineId}`, { userId: owner, beverageId: wineId, rating: 5 })

    const result = await execute(
      `{ beverage(id: "${wineId}") { notes consumption { tastingNotes } } }`,
    )

    expect(result.errors).toBeUndefined()
    expect(result.data?.beverage).toEqual({
      notes: 'Superbe',
      consumption: { tastingNotes: 'Superbe' },
    })
  })

  test('a housemate reads their own tasting note, not the owner one', async () => {
    seedComment(owner, 'Superbe', '2026-02-01')
    seedComment(guest, 'Trop jeune', '2026-02-02')
    fake.seed('tasting', `guest~${wineId}`, { userId: guest, beverageId: wineId, rating: 2 })

    const result = await execute(
      `{ beverage(id: "${wineId}") { consumption { tastingNotes } } }`,
      guest,
    )

    expect(result.data?.beverage).toEqual({ consumption: { tastingNotes: 'Trop jeune' } })
  })

  test("write the bottle note as the owner's comment", async () => {
    await execute(
      `mutation { updateBeverage(id: "${wineId}", input: { notes: "À garder" }) { id } }`,
    )

    const result = await execute(`{ beverage(id: "${wineId}") { notes opinions { comment } } }`)

    expect(result.data?.beverage).toEqual({
      notes: 'À garder',
      opinions: [{ comment: 'À garder' }],
    })
  })
})

describe('what is said of a bottle through the other mutations', () => {
  const mutations = {
    markFavorite: `markFavorite(beverageId: "${wineId}", favorite: true)`,
    recordTasting: `recordTasting(beverageId: "${wineId}", input: { rating: 4, tastingNotes: "Cassis" })`,
    addRecommendation: `addRecommendation(beverageId: "${wineId}", input: { recommenderName: "Carla" })`,
  }

  for (const [name, source] of Object.entries(mutations)) {
    test(`${name} is open to a housemate`, async () => {
      const result = await execute(`mutation { ${source} }`, guest)
      expect(result.errors).toBeUndefined()
      expect(result.data?.[name]).toBe(true)
    })

    test(`${name} answers not-found to someone who does not see the bottle`, async () => {
      const result = await execute(`mutation { ${source} }`, stranger)
      expect(result.errors?.[0]?.extensions.code).toBe('NOT_FOUND')
      for (const collection of ['tasting', 'comments', 'recommendation'])
        expect(fake.snapshot(collection).size).toBe(0)
    })
  }
})
