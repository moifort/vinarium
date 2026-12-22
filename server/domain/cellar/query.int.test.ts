import { beforeEach, describe, expect, mock, test } from 'bun:test'
import type { BeverageId } from '~/domain/beverage/types'
import type { CellarBottle, CellarCol, CellarId, CellarRow } from '~/domain/cellar/types'
import type { HouseholdId, HouseholdMember } from '~/domain/household/types'
import type { PersonName, UserId } from '~/domain/shared/types'
import { fakeDb, resetFakeFirestore } from '~/test/fake-firestore'

mock.module('~/system/firebase', () => ({ db: fakeDb }))

const { CellarQuery } = await import('~/domain/cellar/query')

const household = 'h1' as HouseholdId
// The queries answer 'not-found' for an unknown cellar; these tests name none.
const found = <T>(result: T | 'not-found'): T => {
  if (result === 'not-found') throw new Error('cellar not found')
  return result
}

const user = (id: string) => id as UserId
const wine = (id: string) => id as BeverageId

const member = (id: string, role: 'owner' | 'member'): HouseholdMember => ({
  userId: user(id),
  householdId: household,
  displayName: id as PersonName,
  role,
  joinedAt: new Date('2026-01-01'),
})

const bottle = (owner: string, beverageId: string, row: number, col: number): CellarBottle => ({
  userId: user(owner),
  beverageId: wine(beverageId),
  row: row as CellarRow,
  col: col as CellarCol,
  createdAt: new Date('2026-01-01'),
  updatedAt: new Date('2026-01-01'),
})

const beverage = (owner: string, id: string) => ({
  id: wine(id),
  userId: user(owner),
  name: `Wine ${id}`,
  beverageType: 'wine',
  wine: {},
  createdAt: new Date('2026-01-01'),
  updatedAt: new Date('2026-01-01'),
})

let fake = resetFakeFirestore()

beforeEach(() => {
  fake = resetFakeFirestore()
})

// A two-person household: 'owner' (the viewer) and 'marie', each with one bottle.
const seedHousehold = () => {
  fake.seed('household-members', 'owner', member('owner', 'owner'))
  fake.seed('household-members', 'marie', member('marie', 'member'))
  fake.seed('cellar', 'owner_w1', bottle('owner', 'w1', 0, 0))
  fake.seed('cellar', 'marie~w2', bottle('marie', 'w2', 0, 1))
  fake.seed('beverages', 'w1', beverage('owner', 'w1'))
  fake.seed('beverages', 'w2', beverage('marie', 'w2'))
}

describe('CellarQuery.bottlesPage (household)', () => {
  test('merges every member’s bottles, tagged with their owner', async () => {
    seedHousehold()

    const { items } = found(await CellarQuery.bottlesPage(user('owner'), { limit: 15 }))

    const byBeverage = new Map(items.map((item) => [item.beverageId, item]))
    const mine = byBeverage.get(wine('w1'))
    expect(mine?.owner).toMatchObject({ userId: user('owner'), isMine: true })
    expect(mine?.owner.displayName).toBeUndefined()

    const hers = byBeverage.get(wine('w2'))
    expect(hers?.owner).toMatchObject({ userId: user('marie'), isMine: false })
    expect(hers?.owner.displayName as string).toBe('marie')
    expect(hers?.wine.id).toBe(wine('w2'))
  })

  test('a solo user only sees their own bottles, all marked mine', async () => {
    fake.seed('cellar', 'solo_w1', bottle('solo', 'w1', 0, 0))
    fake.seed('beverages', 'w1', beverage('solo', 'w1'))

    const { items } = found(await CellarQuery.bottlesPage(user('solo'), { limit: 15 }))

    expect(items).toHaveLength(1)
    expect(items[0].owner).toMatchObject({ isMine: true })
  })
})

describe('CellarQuery.householdPlacements', () => {
  test('merges every member’s placed bottles', async () => {
    seedHousehold()
    const placements = await CellarQuery.householdPlacements(user('owner'))
    expect(placements.map((bottle) => String(bottle.beverageId)).toSorted()).toEqual(['w1', 'w2'])
  })

  test('a solo user sees only their own bottles', async () => {
    fake.seed('cellar', 'solo_w1', bottle('solo', 'w1', 0, 0))
    const placements = await CellarQuery.householdPlacements(user('solo'))
    expect(placements.map((bottle) => String(bottle.beverageId))).toEqual(['w1'])
  })
})

describe('CellarQuery.info (household)', () => {
  test('placedCount spans the household', async () => {
    seedHousehold()
    const info = found(await CellarQuery.info(user('owner')))
    expect(info.placedCount).toBe(2)
  })
})

describe('CellarQuery.suggestPosition (household)', () => {
  test('skips positions occupied by any member', async () => {
    seedHousehold() // owner at (0,0), marie at (0,1)
    const suggestion = await CellarQuery.suggestPosition(user('owner'))
    expect(suggestion).toMatchObject({ row: 0, col: 2 })
  })
})

describe('CellarQuery.config', () => {
  test('falls back to the default size (1 zone) when unconfigured', async () => {
    expect(await CellarQuery.config(user('solo'))).toMatchObject({ rows: 6, cols: 8, zones: 1 })
  })

  test('honors a saved solo config (usr_ key)', async () => {
    fake.seed('cellar-configs', 'usr_solo', { rows: 10, cols: 5, zones: 2 })
    expect(await CellarQuery.config(user('solo'))).toMatchObject({ rows: 10, cols: 5, zones: 2 })
  })

  test('defaults zones to 1 for a config saved before the field existed', async () => {
    fake.seed('cellar-configs', 'usr_solo', { rows: 10, cols: 5 })
    expect(await CellarQuery.config(user('solo'))).toMatchObject({ rows: 10, cols: 5, zones: 1 })
  })

  test('both household members read the same shared config (hh_ key)', async () => {
    fake.seed('household-members', 'owner', member('owner', 'owner'))
    fake.seed('household-members', 'marie', member('marie', 'member'))
    fake.seed('cellar-configs', 'hh_h1', { rows: 12, cols: 7 })
    expect(await CellarQuery.config(user('owner'))).toMatchObject({ rows: 12, cols: 7 })
    expect(await CellarQuery.config(user('marie'))).toMatchObject({ rows: 12, cols: 7 })
  })

  test('info reflects the configured dimensions and capacity', async () => {
    fake.seed('cellar-configs', 'usr_solo', { rows: 10, cols: 5 })
    const info = await CellarQuery.info(user('solo'))
    expect(info).toMatchObject({ rows: 10, cols: 5, capacity: 50 })
  })
})

describe('CellarQuery — indexed pagination and targeted occupant lookups', () => {
  test('bottlesPage reads only limit+1 bottle docs instead of scanning the full cellar', async () => {
    for (let i = 0; i < 20; i++) {
      const id = `b-${String(i).padStart(2, '0')}`
      fake.seed('beverages', id, beverage('solo', id))
      fake.seed('cellar', `solo_${id}`, bottle('solo', id, Math.floor(i / 5), i % 5))
    }

    const before = fake.queryDocReads
    const page1 = found(await CellarQuery.bottlesPage(user('solo'), { limit: 4 }))
    expect(page1.items.map((item) => String(item.beverageId))).toEqual([
      'b-00',
      'b-01',
      'b-02',
      'b-03',
    ])
    expect(page1.hasMore).toBe(true)
    // 1 secondary-configs empty query (floor 1) + limit+1 (5) bottle docs = 6, never 20.
    expect(fake.queryDocReads - before).toBe(6)

    const page2 = found(
      await CellarQuery.bottlesPage(user('solo'), { limit: 4, after: wine('b-03') }),
    )
    expect(page2.items.map((item) => String(item.beverageId))).toEqual([
      'b-04',
      'b-05',
      'b-06',
      'b-07',
    ])
    expect(page2.hasMore).toBe(true)
  })

  test('occupantAt queries (row, col) directly without scanning the cellar', async () => {
    for (let i = 0; i < 20; i++) {
      const id = `b-${i}`
      fake.seed('cellar', `solo_${id}`, bottle('solo', id, Math.floor(i / 5), i % 5))
    }
    // Warm configs once so only the occupant query is measured.
    const [primary] = await CellarQuery.cellars(user('solo'))

    const before = fake.queryDocReads
    const foundBottle = await CellarQuery.occupantAt(
      user('solo'),
      primary.id,
      2 as CellarRow,
      3 as CellarCol,
    )
    expect(String(foundBottle?.beverageId)).toBe('b-13')
    expect(fake.queryDocReads - before).toBe(1)
  })

  test('cuvees for a secondary cellar reads only that cellar’s bottles and beverages', async () => {
    const garageId = 'garage-1' as CellarId
    fake.seed('cellar-configs', 'usr_solo', { rows: 6, cols: 8, zones: 1 })
    fake.seed('cellar-configs', garageId, {
      scopeKey: 'usr_solo',
      name: 'Garage',
      rows: 4,
      cols: 6,
      zones: 1,
      createdAt: new Date('2026-02-01'),
    })
    for (let i = 0; i < 10; i++) {
      const id = `p-${i}`
      fake.seed('beverages', id, beverage('solo', id))
      fake.seed('cellar', `solo~${id}`, {
        ...bottle('solo', id, Math.floor(i / 5), i % 5),
        cellarId: 'usr_solo' as CellarId,
      })
    }
    fake.seed('beverages', 'g-1', beverage('solo', 'g-1'))
    fake.seed('cellar', 'solo~g-1', {
      ...bottle('solo', 'g-1', 0, 0),
      cellarId: garageId,
    })

    // Warm cellar configs so only the cellar bottle + beverage reads are counted.
    await CellarQuery.cellars(user('solo'))
    const before = {
      docReads: fake.docReads,
      queryReads: fake.queryReads,
      queryDocReads: fake.queryDocReads,
    }

    const result = found(await CellarQuery.cuvees(user('solo'), { cellarId: garageId, limit: 200 }))

    expect(result.items).toHaveLength(1)
    expect(String(result.items[0]?.wine.id)).toBe('g-1')
    // 1 targeted bottle query reading 1 garage bottle + 1 doc read for g-1 (0 reads for the 10 primary bottles/wines).
    expect(fake.queryReads - before.queryReads).toBe(1)
    expect(fake.queryDocReads - before.queryDocReads).toBe(1)
    expect(fake.docReads - before.docReads).toBe(1)
  })

  test('cuvees for the primary cellar skips loading beverages of secondary cellars', async () => {
    const garageId = 'garage-1' as CellarId
    const primaryId = 'usr_solo' as CellarId
    fake.seed('cellar-configs', primaryId, { rows: 6, cols: 8, zones: 1 })
    fake.seed('cellar-configs', garageId, {
      scopeKey: 'usr_solo',
      name: 'Garage',
      rows: 4,
      cols: 6,
      zones: 1,
      createdAt: new Date('2026-02-01'),
    })
    fake.seed('beverages', 'p-1', beverage('solo', 'p-1'))
    fake.seed('cellar', 'solo~p-1', {
      ...bottle('solo', 'p-1', 0, 0),
      cellarId: primaryId,
    })
    for (let i = 0; i < 8; i++) {
      const id = `g-${i}`
      fake.seed('beverages', id, beverage('solo', id))
      fake.seed('cellar', `solo~${id}`, {
        ...bottle('solo', id, Math.floor(i / 4), i % 4),
        cellarId: garageId,
      })
    }

    await CellarQuery.cellars(user('solo'))
    const before = {
      docReads: fake.docReads,
      queryReads: fake.queryReads,
      queryDocReads: fake.queryDocReads,
    }

    const result = found(
      await CellarQuery.cuvees(user('solo'), { cellarId: primaryId, limit: 200 }),
    )

    expect(result.items).toHaveLength(1)
    expect(String(result.items[0]?.wine.id)).toBe('p-1')
    // 1 bottle query (9 bottle docs to include any legacy untagged primary bottles) + 1 doc read for p-1 only.
    expect(fake.queryReads - before.queryReads).toBe(1)
    expect(fake.queryDocReads - before.queryDocReads).toBe(9)
    expect(fake.docReads - before.docReads).toBe(1)
  })
})
