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
const W1 = '11111111-1111-4111-8111-111111111111'
const W2 = '22222222-2222-4222-8222-222222222222'

const wine = (id: string) => ({
  id,
  userId,
  name: `Wine ${id}`,
  beverageType: 'beer',
  createdAt: new Date('2026-01-01'),
  updatedAt: new Date('2026-01-01'),
})

let fake = resetFakeFirestore()
beforeEach(() => {
  fake = resetFakeFirestore()
  compedUserIds = [userId]
  fake.seed('cellar-configs', 'usr_user-1', { rows: 2, cols: 2, zones: 1 })
  fake.seed('beverages', W1, wine(W1))
  fake.seed('beverages', W2, wine(W2))
})

const execute = async (source: string) => {
  const result = await graphql({
    schema,
    source,
    contextValue: { userId, event: undefined as never, loaders: beverageSatelliteLoaders(userId) },
  })
  return result as {
    data?: Record<string, unknown> | null
    errors?: readonly { message: string; extensions: { code?: string } }[]
  }
}

const createGarage = async () => {
  const result = await execute(
    'mutation { createCellar(name: "Garage", rows: 3, cols: 4) { id name isPrimary capacity } }',
  )
  const cellar = result.data?.createCellar as { id: string } | undefined
  if (!cellar) throw new Error(`createCellar failed: ${JSON.stringify(result.errors)}`)
  return cellar.id
}

const place = (beverageId: string, row: number, col: number, cellarId?: string) =>
  execute(`mutation {
    placeBottle(beverageId: "${beverageId}", row: ${row}, col: ${col}${
      cellarId ? `, cellarId: "${cellarId}"` : ''
    }) { cellarId rowLabel colLabel }
  }`)

describe('several cellars', () => {
  test('a free account cannot add a cellar', async () => {
    compedUserIds = []
    const result = await execute(
      'mutation { createCellar(name: "Garage", rows: 3, cols: 4) { id } }',
    )
    expect(result.errors?.[0]?.extensions.code).toBe('PREMIUM_REQUIRED')
  })

  test('a Premium account adds a cellar, listed after the primary one', async () => {
    const garage = await createGarage()

    const result = await execute('{ cellars { id name isPrimary capacity placedCount } }')

    expect(result.data?.cellars).toEqual([
      { id: 'usr_user-1', name: null, isPrimary: true, capacity: 4, placedCount: 0 },
      { id: garage, name: 'Garage', isPrimary: false, capacity: 12, placedCount: 0 },
    ])
  })

  test('the same slot is free in each cellar, and each grid lists only its own bottles', async () => {
    const garage = await createGarage()

    expect((await place(W1, 0, 0)).errors).toBeUndefined()
    expect((await place(W2, 0, 0, garage)).data?.placeBottle).toEqual({
      cellarId: garage,
      rowLabel: 'A',
      colLabel: 1,
    })

    const grids = await execute(`{
      primary: cellarBottles(limit: 100) { items { beverageId cellarId } }
      garage: cellarBottles(cellarId: "${garage}", limit: 100) { items { beverageId } }
      dashboard { capacity bottleCount }
    }`)
    expect(grids.data).toEqual({
      primary: { items: [{ beverageId: W1, cellarId: 'usr_user-1' }] },
      garage: { items: [{ beverageId: W2 }] },
      dashboard: { capacity: 16, bottleCount: 2 },
    })
  })

  test('the same slot in two grids keeps its own ID and historic name after rename and deletion', async () => {
    const garage = await createGarage()
    await execute('mutation { renameCellar(id: "usr_user-1", name: "Réserve") { id } }')
    await place(W1, 0, 0)
    await place(W2, 0, 0, garage)
    await execute(`mutation { renameCellar(id: "${garage}", name: "Cuisine") { id } }`)
    await execute(`mutation { removeBottle(beverageId: "${W2}") }`)
    const deleted = await execute(`mutation { deleteCellar(id: "${garage}") }`)
    expect(deleted.errors).toBeUndefined()
    const result = await execute(`{
      journalEvents { items { beverageId type hasSlot position cellarId cellarName } }
      beverage(id: "${W2}") { history { type cellarId cellarName } }
    }`)
    expect(result.errors).toBeUndefined()
    const placed = { type: 'IN', cellarId: garage, cellarName: 'Garage' }
    const removed = { type: 'OUT', cellarId: garage, cellarName: 'Cuisine' }
    const slot = { hasSlot: true, position: 'A1' }
    expect(result.data?.journalEvents).toEqual({
      items: expect.arrayContaining([
        { ...slot, beverageId: W1, type: 'IN', cellarId: 'usr_user-1', cellarName: 'Réserve' },
        { ...slot, beverageId: W2, ...placed },
        { ...slot, beverageId: W2, ...removed },
      ]),
    })
    expect(result.data?.beverage).toEqual({ history: expect.arrayContaining([placed, removed]) })
  })

  test('dashboard includes the empty cellar and keeps wine counts separate by cellar', async () => {
    const garage = await createGarage()
    fake.seed('beverages', W2, {
      ...wine(W2),
      beverageType: 'wine',
      subtype: 'sparkling',
      wine: { color: 'rosé', vintage: 2019 },
    })
    await place(W2, 0, 0, garage)
    const result = await execute(`{
      dashboard {
        cellarStatistics { cellarId occupied red white rose sparkling unclassified spirits beers others vintages { year count } lastAddedAt }
      }
    }`)
    expect(result.errors).toBeUndefined()
    expect(result.data?.dashboard).toEqual({
      cellarStatistics: [
        {
          cellarId: 'usr_user-1',
          occupied: 0,
          red: 0,
          white: 0,
          rose: 0,
          sparkling: 0,
          unclassified: 0,
          spirits: 0,
          beers: 0,
          others: 0,
          vintages: [],
          lastAddedAt: null,
        },
        {
          cellarId: garage,
          occupied: 1,
          red: 0,
          white: 0,
          rose: 0,
          sparkling: 1,
          unclassified: 0,
          spirits: 0,
          beers: 0,
          others: 0,
          vintages: [{ year: 2019, count: 1 }],
          lastAddedAt: expect.anything(),
        },
      ],
    })
  })

  test('a bottle moves to another cellar, swapping with the one standing there', async () => {
    const garage = await createGarage()
    await place(W1, 1, 1)
    await place(W2, 2, 3, garage)

    const moved = await execute(`mutation {
      moveBottle(beverageId: "${W1}", row: 2, col: 3, cellarId: "${garage}") { cellarId row col }
    }`)

    expect(moved.data?.moveBottle).toEqual({ cellarId: garage, row: 2, col: 3 })
    const movements = [...fake.snapshot('journal').values()]
    const primary = { id: 'usr_user-1' }
    const secondary = { id: garage, name: 'Garage' }
    expect(movements).toHaveLength(6)
    expect(movements.slice(2)).toMatchObject([
      { beverageId: W1, type: 'out', gridCellar: primary },
      { beverageId: W1, type: 'in', gridCellar: secondary },
      { beverageId: W2, type: 'out', gridCellar: secondary },
      { beverageId: W2, type: 'in', gridCellar: primary },
    ])
    expect(fake.snapshot('cellar').get(`user-1~${W2}`)).toMatchObject({
      cellarId: 'usr_user-1',
      row: 1,
      col: 1,
    })
  })

  test('a bottle naming a cellar the household does not hold stands in the primary one', async () => {
    fake.seed('cellar', `user-1~${W1}`, {
      userId,
      beverageId: W1,
      cellarId: 'hh_a-household-left-behind',
      row: 0,
      col: 1,
      createdAt: new Date('2026-01-01'),
      updatedAt: new Date('2026-01-01'),
    })

    const result = await execute(`{
      cellarBottles(limit: 100) { items { beverageId cellarId } }
      suggestCellarPosition { cellarId row col }
    }`)

    expect(result.data).toEqual({
      cellarBottles: { items: [{ beverageId: W1, cellarId: 'usr_user-1' }] },
      suggestCellarPosition: { cellarId: 'usr_user-1', row: 0, col: 0 },
    })
  })

  test('a cellar is deleted once empty, the primary one never', async () => {
    const garage = await createGarage()
    await place(W1, 0, 0, garage)

    const busy = await execute(`mutation { deleteCellar(id: "${garage}") }`)
    expect(busy.errors?.[0]?.extensions.code).toBe('CELLAR_NOT_EMPTY')

    await execute(`mutation { removeBottle(beverageId: "${W1}") }`)
    expect((await execute(`mutation { deleteCellar(id: "${garage}") }`)).data).toEqual({
      deleteCellar: true,
    })

    const primary = await execute('mutation { deleteCellar(id: "usr_user-1") }')
    expect(primary.errors?.[0]?.extensions.code).toBe('PRIMARY_CELLAR')
  })

  test('the primary cellar can be named, keeping its size', async () => {
    const result = await execute(
      'mutation { renameCellar(id: "usr_user-1", name: "Cuisine") { name rows cols } }',
    )
    expect(result.data?.renameCellar).toEqual({ name: 'Cuisine', rows: 2, cols: 2 })
  })

  test('a cellar resizes on its own, refusing to strand its bottles', async () => {
    const garage = await createGarage()
    await place(W1, 2, 3, garage)

    const blocked = await execute(`mutation {
      reconfigureCellar(cellarId: "${garage}", rows: 2, cols: 2, zones: 1) {
        __typename ... on CellarReconfigureBlocked { outOfBoundsCount }
      }
    }`)
    expect(blocked.data?.reconfigureCellar).toEqual({
      __typename: 'CellarReconfigureBlocked',
      outOfBoundsCount: 1,
    })

    // The primary cellar is empty: the garage's bottle does not hold it back.
    const primary = await execute(`mutation {
      reconfigureCellar(rows: 1, cols: 1, zones: 1) { __typename ... on CellarInfo { capacity } }
    }`)
    expect(primary.data?.reconfigureCellar).toEqual({ __typename: 'CellarInfo', capacity: 1 })
  })
})

describe('cellars read budget', () => {
  // Seeded rather than created: the request memo spans a whole test, so a
  // mutation first would leave the reads below already paid.
  const GARAGE = 'garage-1'
  const seedTwoCellars = () => {
    fake.seed('cellar-configs', GARAGE, {
      scopeKey: 'usr_user-1',
      name: 'Garage',
      rows: 3,
      cols: 4,
      zones: 1,
      createdAt: new Date('2026-02-01'),
    })
    const bottle = (beverageId: string, cellarId: string) =>
      fake.seed('cellar', `${userId}~${beverageId}`, {
        userId,
        beverageId,
        cellarId,
        row: 0,
        col: 0,
        createdAt: new Date('2026-02-02'),
        updatedAt: new Date('2026-02-02'),
      })
    bottle(W1, 'usr_user-1')
    bottle(W2, GARAGE)
  }

  test('naming the cellars and drawing their grids never scans the bottles', async () => {
    seedTwoCellars()

    const before = { docReads: fake.docReads, queryReads: fake.queryReads }
    const result = await execute('{ cellars { id name isPrimary rows cols capacity } }')

    expect(result.errors).toBeUndefined()
    expect(result.data?.cellars).toEqual([
      { id: 'usr_user-1', name: null, isPrimary: true, rows: 2, cols: 2, capacity: 4 },
      { id: GARAGE, name: 'Garage', isPrimary: false, rows: 3, cols: 4, capacity: 12 },
    ])
    // The membership probe and the primary cellar, then the household's other
    // cellars: what a wine's sheet asks, whatever the size of the cellar.
    expect(fake.docReads - before.docReads).toBe(2)
    expect(fake.queryReads - before.queryReads).toBe(1)
  })

  test('the count, when asked, uses server-side count aggregations without reading bottle docs', async () => {
    seedTwoCellars()

    const before = { queryReads: fake.queryReads, queryDocReads: fake.queryDocReads }
    const result = await execute('{ cellars { id placedCount } }')

    expect(result.data?.cellars).toEqual([
      { id: 'usr_user-1', placedCount: 1 },
      { id: GARAGE, placedCount: 1 },
    ])
    // The household's other cellars (1 query returning 1 config doc), then 2
    // server-side `.count()` aggregations (total + secondary) reading 0 bottle docs.
    expect(fake.queryReads - before.queryReads).toBe(3)
    expect(fake.queryDocReads - before.queryDocReads).toBe(1)
  })
})

describe('cuvées', () => {
  const W3 = '33333333-3333-4333-8333-333333333333'

  beforeEach(() => {
    // A second bottle of Wine W1, typed with other case and accents.
    fake.seed('beverages', W3, { ...wine(W3), name: `WÌNE ${W1}` })
  })

  test('groups the bottles of one wine across cellars, each located', async () => {
    const garage = await createGarage()
    await place(W1, 0, 1)
    await place(W2, 1, 0)
    await place(W3, 2, 3, garage)

    const result = await execute(
      '{ cellarCuvees { items { wine { name } count slots { cellarId rowLabel colLabel } } hasMore } }',
    )

    expect(result.errors).toBeUndefined()
    expect(result.data?.cellarCuvees).toEqual({
      items: [
        {
          wine: { name: `Wine ${W1}` },
          count: 2,
          slots: [
            { cellarId: 'usr_user-1', rowLabel: 'A', colLabel: 2 },
            { cellarId: garage, rowLabel: 'C', colLabel: 4 },
          ],
        },
        {
          wine: { name: `Wine ${W2}` },
          count: 1,
          slots: [{ cellarId: 'usr_user-1', rowLabel: 'B', colLabel: 1 }],
        },
      ],
      hasMore: false,
    })
  })

  test('each slot carries the price of its own bottle, null without one', async () => {
    fake.seed('beverages', W1, { ...wine(W1), purchase: { price: 32 } })
    fake.seed('beverages', W3, { ...wine(W3), name: `Wine ${W1}`, purchase: { price: 45 } })
    await place(W1, 0, 1)
    await place(W3, 1, 1)
    await place(W2, 1, 0)

    const result = await execute('{ cellarCuvees { items { slots { beverageId price } } } }')

    expect(result.errors).toBeUndefined()
    expect(result.data?.cellarCuvees).toEqual({
      items: [
        {
          slots: [
            { beverageId: W1, price: 32 },
            { beverageId: W3, price: 45 },
          ],
        },
        { slots: [{ beverageId: W2, price: null }] },
      ],
    })
  })

  test('keeps one cellar, a search and a page', async () => {
    const garage = await createGarage()
    await place(W1, 0, 1)
    await place(W2, 1, 0)
    await place(W3, 2, 3, garage)

    const inGarage = await execute(`{ cellarCuvees(cellarId: "${garage}") { items { count } } }`)
    const searched = await execute(`{ cellarCuvees(search: "garage") { items { wine { name } } } }`)
    const first = await execute('{ cellarCuvees(limit: 1) { items { key } hasMore } }')
    const firstPage = first.data?.cellarCuvees as { items: { key: string }[]; hasMore: boolean }
    const second = await execute(
      `{ cellarCuvees(limit: 1, after: "${firstPage.items[0]?.key}") { items { wine { name } } hasMore } }`,
    )

    expect(inGarage.data?.cellarCuvees).toEqual({ items: [{ count: 1 }] })
    expect(searched.data?.cellarCuvees).toEqual({ items: [{ wine: { name: `Wine ${W1}` } }] })
    expect(firstPage.hasMore).toBe(true)
    expect(second.data?.cellarCuvees).toEqual({
      items: [{ wine: { name: `Wine ${W2}` } }],
      hasMore: false,
    })
  })

  test('an unknown cellar is not found', async () => {
    const result = await execute('{ cellarCuvees(cellarId: "nope") { hasMore } }')
    expect(result.errors?.[0]?.extensions.code).toBe('NOT_FOUND')
  })

  test('a bottle lists where every bottle of its wine stands, nothing once out', async () => {
    const garage = await createGarage()
    await place(W1, 0, 1)
    await place(W3, 2, 3, garage)

    const placed = await execute(`{ beverage(id: "${W3}") { cuveeSlots { beverageId rowLabel } } }`)
    const out = await execute(`{ beverage(id: "${W2}") { cuveeSlots { beverageId } } }`)

    expect(placed.data?.beverage).toEqual({
      cuveeSlots: [
        { beverageId: W1, rowLabel: 'A' },
        { beverageId: W3, rowLabel: 'C' },
      ],
    })
    expect(out.data?.beverage).toEqual({ cuveeSlots: [] })
  })
})

describe('cellar projection read budgets on reopening', () => {
  const seedCellar = (count: number) => {
    fake.seed('cellar-configs', 'usr_user-1', { rows: 6, cols: 6, zones: 1 })
    for (let i = 1; i <= count; i++) {
      const id = `00000000-0000-4000-8000-${String(i).padStart(12, '0')}`
      fake.seed('beverages', id, wine(id))
      fake.seed('cellar', `${userId}~${id}`, {
        userId,
        beverageId: id,
        cellarId: 'usr_user-1',
        row: Math.floor((i - 1) / 6),
        col: (i - 1) % 6,
        createdAt: new Date('2026-02-01'),
        updatedAt: new Date('2026-02-01'),
      })
      if (i % 4 === 0) {
        fake.seed('tasting', `${userId}~${id}`, { userId, beverageId: id, favorite: true })
      }
    }
  }

  test('CellarOverview, CellarCuvees and CellarGrid each cost 3 doc reads and 0 queries on a warm projection', async () => {
    seedCellar(30)

    const overviewQuery = `
      query CellarOverview {
        cellars { id name isPrimary layout rows cols zones capacity placedCount }
        cellarCuvees(limit: 200) {
          items { key count slots { beverageId cellarId row col rowLabel colLabel hasSlot } wine { id name consumption { favorite } } }
          hasMore
        }
      }
    `
    const cuveesQuery = `
      query CellarCuvees {
        cellarCuvees(limit: 200) {
          items { key count wine { id name consumption { favorite } } }
          hasMore
        }
      }
    `
    const gridQuery = `
      query CellarGrid {
        cellars { id placedCount }
        cellarBottles(limit: 1000) { items { beverageId row col wine { id name consumption { favorite } } } }
        cellarInfo { rows cols placedCount }
        suggestCellarPosition { rowLabel colLabel }
      }
    `

    // First opening populates the projection.
    const cold = await withRequestCacheScope(() => execute(overviewQuery))
    expect(cold.errors).toBeUndefined()

    // Reopening CellarOverview, CellarCuvees and CellarGrid must each read only
    // membership + projection + stamp (3 docReads, 0 queryReads, 0 queryDocReads).
    for (const source of [overviewQuery, cuveesQuery, gridQuery]) {
      const before = {
        docReads: fake.docReads,
        queryReads: fake.queryReads,
        queryDocReads: fake.queryDocReads,
      }
      const warm = await withRequestCacheScope(() => execute(source))
      expect(warm.errors).toBeUndefined()
      expect(fake.docReads - before.docReads).toBe(3)
      expect(fake.queryReads - before.queryReads).toBe(0)
      expect(fake.queryDocReads - before.queryDocReads).toBe(0)
    }
  })
})
