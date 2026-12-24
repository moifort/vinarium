import { beforeEach, describe, expect, mock, test } from 'bun:test'
import { graphql } from 'graphql'
import type { UserId } from '~/domain/shared/types'
import { withRequestCacheScope } from '~/system/request-cache'
import { fakeDb, resetFakeFirestore } from '~/test/fake-firestore'

mock.module('~/system/firebase', () => ({ db: fakeDb }))
let compedUserIds: string[] = []
mock.module('~/system/config/index', () => ({
  config: () => ({ premiumUserIds: compedUserIds }),
}))

const { schema } = await import('~/domain/shared/graphql/schema')
const { beverageSatelliteLoaders } = await import('~/domain/shared/graphql/loaders')

const userId = 'user-1' as UserId
const PRIMARY = 'usr_user-1'
const bottleId = (n: number) => `${n}${n}${n}${n}${n}${n}${n}${n}-1111-4111-8111-111111111111`
const [W1, W2, W3] = [bottleId(1), bottleId(2), bottleId(3)]

let fake = resetFakeFirestore()
beforeEach(() => {
  fake = resetFakeFirestore()
  compedUserIds = [userId]
  fake.seed('cellar-configs', PRIMARY, { rows: 2, cols: 2, zones: 1 })
  for (const id of [W1, W2, W3])
    fake.seed('beverages', id, {
      id,
      userId,
      name: `Rum ${id}`,
      beverageType: 'spirit',
      createdAt: new Date('2026-01-01'),
      updatedAt: new Date('2026-01-01'),
    })
})

type Page = { items: Record<string, unknown>[]; hasMore: boolean }
type Answer = Record<string, Record<string, unknown>> & {
  cellars: unknown
  cellarBottles: Page
  slot: Page
  name: Page
  journalEvents: Page
}

const execute = (source: string) =>
  withRequestCacheScope(async () => {
    const result = await graphql({
      schema,
      source,
      contextValue: {
        userId,
        event: undefined as never,
        loaders: beverageSatelliteLoaders(userId),
      },
    })
    return result as {
      data: Answer
      errors?: readonly { message: string; extensions: { code?: string } }[]
    }
  })

const createCupboard = async () => {
  const { data, errors } = await execute(
    'mutation { createCellar(name: "Placard", layout: OPEN) { id } }',
  )
  if (!data?.createCellar) throw new Error(`createCellar failed: ${JSON.stringify(errors)}`)
  return data.createCellar.id as string
}

const placeOpen = (id: string, cellarId: string) =>
  execute(`mutation { placeBottle(beverageId: "${id}", cellarId: "${cellarId}") {
    cellarId hasSlot row col rowLabel colLabel
  } }`)
const placeInGrid = (id: string, row: number, col: number) =>
  execute(`mutation { placeBottle(beverageId: "${id}", row: ${row}, col: ${col}) { hasSlot } }`)
const stored = (id: string) => fake.snapshot('cellar').get(`${userId}~${id}`)

describe('an open cellar', () => {
  test('is created without dimensions, and keeps some an older app can draw', async () => {
    const id = await createCupboard()
    const { data } = await execute('{ cellars { id layout rows cols zones capacity } }')
    expect(data.cellars).toEqual([
      { id: PRIMARY, layout: 'GRID', rows: 2, cols: 2, zones: 1, capacity: 4 },
      { id, layout: 'OPEN', rows: 1, cols: 1, zones: 1, capacity: 0 },
    ])
  })

  test('needs Premium, as any second cellar', async () => {
    compedUserIds = []
    const { errors } = await execute(
      'mutation { createCellar(name: "Placard", layout: OPEN) { id } }',
    )
    expect(errors?.[0]?.extensions.code).toBe('PREMIUM_REQUIRED')
  })

  test('a grid still needs its dimensions', async () => {
    const { errors } = await execute('mutation { createCellar(name: "Garage") { id } }')
    expect(errors?.[0]?.extensions.code).toBe('BAD_USER_INPUT')
  })

  test('stays open once renamed', async () => {
    const id = await createCupboard()
    const { data } = await execute(
      `mutation { renameCellar(id: "${id}", name: "Bar") { name layout } }`,
    )
    expect(data.renameCellar).toEqual({ name: 'Bar', layout: 'OPEN' })
  })

  test('takes any number of bottles without a slot, one rank each', async () => {
    const id = await createCupboard()
    const placed = []
    for (const wine of [W1, W2, W3]) placed.push((await placeOpen(wine, id)).data.placeBottle)
    expect(placed.map(({ hasSlot, row, col }) => ({ hasSlot, row, col }))).toEqual([
      { hasSlot: false, row: 0, col: 0 },
      { hasSlot: false, row: 0, col: 1 },
      { hasSlot: false, row: 0, col: 2 },
    ])
  })

  test('two bottles sharing a rank are both kept, page after page', async () => {
    const id = await createCupboard()
    await Promise.all([placeOpen(W1, id), placeOpen(W2, id), placeOpen(W3, id)])
    const seen: string[] = []
    let after = ''
    for (let hasMore = true; hasMore;) {
      const { data } = await execute(
        `{ cellarBottles(cellarId: "${id}", limit: 1${after}) { items { beverageId } hasMore } }`,
      )
      const [item] = data.cellarBottles.items
      seen.push(String(item?.beverageId))
      after = `, after: "${item?.beverageId}"`
      hasMore = data.cellarBottles.hasMore
    }
    expect(seen.toSorted()).toEqual([W1, W2, W3])
  })

  test('has no position to suggest and no grid to resize', async () => {
    const id = await createCupboard()
    const suggested = await execute(`{ suggestCellarPosition(cellarId: "${id}") { row } }`)
    expect(suggested.errors).toBeUndefined()
    expect(suggested.data.suggestCellarPosition as unknown).toBeNull()
    const resized = await execute(
      `mutation { reconfigureCellar(cellarId: "${id}", rows: 3, cols: 3, zones: 1) { __typename } }`,
    )
    expect(resized.errors?.[0]?.extensions.code).toBe('BAD_USER_INPUT')
  })

  test('a slot search leaves its bottles out, its name finds them', async () => {
    const id = await createCupboard()
    await placeOpen(W1, id)
    const { data } = await execute(`{
      slot: cellarCuvees(search: "A1") { items { count } }
      name: cellarCuvees(search: "placard") { items { slots { cellarId hasSlot } } }
    }`)
    expect(data.slot.items).toEqual([])
    expect(data.name.items).toEqual([{ slots: [{ cellarId: id, hasSlot: false }] }])
  })

  test('adds its bottles to the home, not its capacity', async () => {
    const id = await createCupboard()
    await placeOpen(W1, id)
    const { data } = await execute(
      '{ dashboard { bottleCount capacity lastBottle { cellarId hasSlot } } }',
    )
    expect(data.dashboard).toEqual({
      bottleCount: 1,
      capacity: 4,
      lastBottle: { cellarId: id, hasSlot: false },
    })
  })
})

describe('a case set down in a cellar with slots', () => {
  const setDown = (id: string) =>
    execute(`mutation { placeBottle(beverageId: "${id}", slotless: true) { cellarId hasSlot } }`)

  test('takes no slot, even in a full cellar, and leaves them all free', async () => {
    fake.seed('cellar-configs', PRIMARY, { rows: 1, cols: 1, zones: 1 })
    await placeInGrid(W1, 0, 0)
    for (const id of [W2, W3])
      expect((await setDown(id)).data.placeBottle).toEqual({ cellarId: PRIMARY, hasSlot: false })

    const { data } = await execute(
      '{ dashboard { bottleCount cellarStatistics { occupied besideSlots } } }',
    )
    expect(data.dashboard).toEqual({
      bottleCount: 3,
      cellarStatistics: [{ occupied: 1, besideSlots: 2 }],
    })
  })

  test('never takes the first slot from the next bottle', async () => {
    await setDown(W1)
    expect((await placeInGrid(W2, 0, 0)).errors).toBeUndefined()
  })

  test('gives its bottles a slot one by one', async () => {
    await setDown(W1)
    const { errors } = await execute(
      `mutation { moveBottle(beverageId: "${W1}", row: 0, col: 0) { hasSlot } }`,
    )
    expect(errors).toBeUndefined()
    expect(stored(W1)).not.toHaveProperty('slotless')
  })

  test('moves whole: its bottles leave their slots, or another cellar, for none', async () => {
    const move = (cellarId: string) =>
      execute(
        `mutation { moveBottle(beverageId: "${W1}", cellarId: "${cellarId}", slotless: true) { cellarId hasSlot } }`,
      )
    await placeInGrid(W1, 0, 0)
    expect((await move(PRIMARY)).data.moveBottle).toEqual({ cellarId: PRIMARY, hasSlot: false })
    expect((await placeInGrid(W2, 0, 0)).errors).toBeUndefined()

    const before = stored(W1)
    await move(PRIMARY)
    expect(stored(W1)).toEqual(before)

    const id = await createCupboard()
    await execute(`mutation { moveBottle(beverageId: "${W1}", cellarId: "${id}") { hasSlot } }`)
    expect((await move(PRIMARY)).data.moveBottle).toEqual({ cellarId: PRIMARY, hasSlot: false })
  })

  test('is not what a forgotten slot means', async () => {
    const { errors } = await execute(`mutation { placeBottle(beverageId: "${W1}") { hasSlot } }`)
    expect(errors?.[0]?.extensions.code).toBe('BAD_USER_INPUT')
  })
})

describe('moving between a grid and an open cellar', () => {
  const move = (id: string, args: string) =>
    execute(`mutation { moveBottle(beverageId: "${id}", ${args}) { cellarId hasSlot row col } }`)

  test('to the open one: no slot asked, no swap, the slot left is free', async () => {
    const id = await createCupboard()
    await placeOpen(W2, id)
    await placeInGrid(W1, 0, 0)
    const { data } = await move(W1, `cellarId: "${id}"`)
    expect(data.moveBottle).toEqual({ cellarId: id, hasSlot: false, row: 0, col: 1 })
    expect(stored(W2)).toMatchObject({ cellarId: id, col: 0 })
    expect((await placeInGrid(W3, 0, 0)).errors).toBeUndefined()
  })

  test('to the cellar it is already in: nothing is written', async () => {
    const id = await createCupboard()
    await placeOpen(W1, id)
    const before = stored(W1)
    await move(W1, `cellarId: "${id}"`)
    expect(stored(W1)).toEqual(before)
    expect(fake.snapshot('journal').size).toBe(1)
  })

  test('back to a grid: a slot is required, and the mark goes', async () => {
    const id = await createCupboard()
    await placeOpen(W1, id)
    const refused = await move(W1, `cellarId: "${PRIMARY}"`)
    expect(refused.errors?.[0]?.extensions.code).toBe('BAD_USER_INPUT')
    const { data } = await move(W1, `cellarId: "${PRIMARY}", row: 1, col: 1`)
    expect(data.moveBottle).toEqual({ cellarId: PRIMARY, hasSlot: true, row: 1, col: 1 })
    expect(stored(W1)).not.toHaveProperty('slotless')
  })

  test('to a taken slot: the bottle standing there goes to the open cellar', async () => {
    const id = await createCupboard()
    await placeOpen(W1, id)
    await placeInGrid(W2, 0, 0)
    await move(W1, `cellarId: "${PRIMARY}", row: 0, col: 0`)
    expect(stored(W1)).toMatchObject({ cellarId: PRIMARY, row: 0, col: 0 })
    expect(stored(W2)).toMatchObject({ cellarId: id, slotless: true })
  })
})

describe('a bottle whose open cellar is gone', () => {
  beforeEach(() => {
    fake.seed('cellar', `${userId}~${W1}`, {
      userId,
      beverageId: W1,
      cellarId: 'left-behind',
      row: 0,
      col: 40,
      slotless: true,
      createdAt: new Date('2026-01-01'),
      updatedAt: new Date('2026-01-01'),
    })
  })

  test('stands in the primary cellar without a slot, and never blocks a resize', async () => {
    const { data } = await execute('{ cellarBottles { items { cellarId hasSlot } } }')
    expect(data.cellarBottles.items).toEqual([{ cellarId: PRIMARY, hasSlot: false }])
    const resized = await execute(
      'mutation { reconfigureCellar(rows: 1, cols: 1, zones: 1) { __typename } }',
    )
    expect(resized.data.reconfigureCellar).toEqual({ __typename: 'CellarInfo' })
  })

  test('takes a real slot once moved', async () => {
    const { data } = await execute(
      `mutation { moveBottle(beverageId: "${W1}", row: 0, col: 1) { hasSlot col } }`,
    )
    expect(data.moveBottle).toEqual({ hasSlot: true, col: 1 })
  })
})

describe('the journal of an open cellar', () => {
  const events = async () =>
    (await execute('{ journalEvents { items { type hasSlot cellarId cellarName position } } }'))
      .data.journalEvents.items as {
      type: string
      hasSlot: boolean
      cellarId: string | null
      cellarName: string | null
      position: string
    }[]

  test('keeps the name recorded at each movement, even before deletion', async () => {
    const id = await createCupboard()
    await placeOpen(W1, id)
    await execute(`mutation { renameCellar(id: "${id}", name: "Bar") { id } }`)
    expect(await events()).toMatchObject([
      { type: 'IN', hasSlot: false, cellarId: id, cellarName: 'Placard' },
    ])

    await execute(`mutation { removeBottle(beverageId: "${W1}") }`)
    await execute(`mutation { deleteCellar(id: "${id}") }`)
    const [first, second] = await events()
    expect([first.cellarId, second.cellarId]).toEqual([id, id])
    expect([first, second].map(({ type, cellarName }) => [type, cellarName]).toSorted()).toEqual([
      ['IN', 'Placard'],
      ['OUT', 'Bar'],
    ])
  })

  test('records the ID of an unnamed primary grid', async () => {
    await placeInGrid(W1, 1, 0)
    expect(await events()).toEqual([
      { type: 'IN', hasSlot: true, cellarId: PRIMARY, cellarName: null, position: 'B1' },
    ])
  })
})
