import { beforeEach, describe, expect, test } from 'bun:test'
import {
  Appellation,
  BeverageName,
  Classification,
  GrapeVariety,
  Producer,
} from '~/domain/beverage/primitives'
import { Country, Percentage, Region, Year } from '~/domain/shared/primitives'
import type { Year as YearType } from '~/domain/shared/types'
import { fillWineFacts, type WineFacts } from '~/system/migration/wine-facts'
import { createFakeFirestore, type FakeFirestore } from '~/test/fake-firestore'

const ADDED = new Date('2026-10-01T10:00:00Z')

const meursault: WineFacts = {
  wine: {
    beverageType: 'wine',
    name: BeverageName('Meursault Les Narvaux'),
    producer: Producer('Domaine Témoin'),
    vintage: Year(2020),
    color: 'white',
  },
  sources: ['https://example.com/meursault'],
  facts: {
    region: Region('Bourgogne'),
    country: Country('France'),
    alcoholContent: Percentage(13),
  },
  wineFacts: {
    appellation: Appellation('Meursault'),
    classification: Classification('AOC'),
    grapeVarieties: [GrapeVariety('Chardonnay')],
    drinkWindow: { from: Year(2024), until: Year(2032) },
  },
}

const record = (over: Record<string, unknown> = {}, wine: Record<string, unknown> = {}) => ({
  id: 'b1',
  userId: 'u1',
  beverageType: 'wine',
  name: 'Meursault les Narvaux',
  producer: 'Domaine Temoin',
  purchase: { price: 42 },
  wine: { color: 'white', vintage: 2020, ...wine },
  searchIndex: ['narvau', 'fav:u1', 'incellar'],
  _sort: { vintage: 2020, region: null, color: 'white', price: 42 },
  createdAt: ADDED,
  updatedAt: ADDED,
  ...over,
})

let fake: FakeFirestore
beforeEach(() => {
  fake = createFakeFirestore()
})

const fill = (entries: WineFacts[] = [meursault]) => fillWineFacts(fake.db, entries)
const stored = (id = 'b1') => fake.snapshot('beverages').get(id)

describe('fillWineFacts', () => {
  test('fills what is missing, with the sort key and the search terms', async () => {
    fake.seed('beverages', 'b1', record())

    expect(await fill()).toEqual({ ok: true, transformed: 1 })

    expect(stored()).toEqual({
      ...record(),
      region: 'Bourgogne',
      country: 'France',
      alcoholContent: 13,
      wine: {
        color: 'white',
        vintage: 2020,
        appellation: 'Meursault',
        classification: 'AOC',
        grapeVarieties: ['Chardonnay'],
        drinkWindow: { from: 2024, until: 2032 },
      },
      searchIndex: ['narvau', 'fav:u1', 'incellar', 'bourgogne', 'meursault'],
      _sort: { vintage: 2020, region: 'Bourgogne', color: 'white', price: 42 },
    })
  })

  test('never replaces a value', async () => {
    fake.seed(
      'beverages',
      'b1',
      record({ region: 'Côte de Beaune' }, { grapeVarieties: ['Aligoté'] }),
    )
    await fill()
    expect(stored()?.region).toBe('Côte de Beaune')
    expect(stored()?._sort).toEqual(record()._sort)
    expect(stored()?.wine).toMatchObject({ grapeVarieties: ['Aligoté'], appellation: 'Meursault' })
  })

  test('leaves a wine edited since it was added', async () => {
    const edited = record({ updatedAt: new Date('2026-11-01T10:00:00Z') })
    fake.seed('beverages', 'b1', edited)
    expect(await fill()).toEqual({ ok: true, transformed: 0 })
    expect(stored()).toEqual(edited)
  })

  test('reads the timestamps Firestore returns', async () => {
    const at = { toMillis: () => 1000 }
    const later = { toMillis: () => 2000 }
    const refs = new Map([
      ['same', record({ createdAt: at, updatedAt: { toMillis: () => 1000 } })],
      ['later', record({ createdAt: at, updatedAt: later })],
    ])
    const written: string[] = []
    // The fake clones what it stores, which a timestamp's methods do not survive.
    const db = {
      collection: (name: string) => ({
        get: async () => ({
          docs:
            name === 'beverages'
              ? [...refs].map(([id, data]) => ({ ref: { id }, data: () => data }))
              : [],
        }),
        doc: () => ({ set: async () => undefined }),
      }),
      runTransaction: (run: (tx: unknown) => unknown) =>
        run({
          get: async ({ id }: { id: string }) => ({ data: () => refs.get(id) }),
          set: ({ id }: { id: string }) => written.push(id),
        }),
    } as unknown as typeof fake.db
    expect(await fillWineFacts(db, [meursault])).toEqual({ ok: true, transformed: 1 })
    expect(written).toEqual(['same'])
  })

  test('leaves another vintage, another colour and a record without a producer', async () => {
    fake.seed('beverages', 'vintage', record({}, { vintage: 2019 }))
    fake.seed('beverages', 'undated', record({}, { vintage: undefined }))
    fake.seed('beverages', 'colour', record({}, { color: 'red' }))
    fake.seed('beverages', 'producer', record({ producer: undefined }))
    fake.seed('beverages', 'cuvee', record({}, { cuvee: 'Vieilles Vignes' }))
    expect(await fill()).toEqual({ ok: true, transformed: 0 })
  })

  test('writes no wine detail on another beverage', async () => {
    const { wine: _wine, ...spirit } = record({ beverageType: 'spirit', name: 'Rhum Témoin' })
    fake.seed('beverages', 'b1', spirit)
    const rum: WineFacts = {
      ...meursault,
      wine: {
        beverageType: 'spirit',
        name: BeverageName('Rhum Témoin'),
        producer: Producer('Domaine Témoin'),
      },
    }
    expect(await fill([rum])).toEqual({ ok: true, transformed: 1 })
    expect(stored()?.alcoholContent).toBe(13)
    expect(stored()?.wine).toBeUndefined()
  })

  test('refreshes the screens of the owner and of the household', async () => {
    fake.seed('beverages', 'b1', record())
    fake.seed('household-members', 'u1', { userId: 'u1', householdId: 'h1' })
    await fill()
    for (const stamps of ['library-stamps', 'dashboard-stamps', 'cellar-stamps'])
      expect([...fake.snapshot(stamps).keys()].sort()).toEqual(['hh_h1', 'usr_u1'])
  })

  test('writes no wine the second time, and still refreshes the screens', async () => {
    fake.seed('beverages', 'b1', record())
    await fill()
    const once = stored()
    fake.seed('library-stamps', 'usr_u1', { changedAt: ADDED })
    expect(await fill()).toEqual({ ok: true, transformed: 0 })
    expect(stored()).toEqual(once)
    expect(fake.snapshot('library-stamps').get('usr_u1')?.changedAt).not.toEqual(ADDED)
  })

  test('writes a window open on one side without the other, and no empty window', async () => {
    const withWindow = (drinkWindow: { from?: YearType; until?: YearType }): WineFacts => ({
      ...meursault,
      wineFacts: { drinkWindow },
    })
    fake.seed('beverages', 'b1', record({}, { grapeVarieties: [] }))
    await fill([withWindow({ from: undefined, until: undefined })])
    expect(Object.keys(stored()?.wine as object)).not.toContain('drinkWindow')
    await fill([withWindow({ from: Year(2024), until: undefined })])
    expect(Object.keys((stored()?.wine as { drinkWindow: object }).drinkWindow)).toEqual(['from'])
  })

  test('fills an empty list and a null', async () => {
    fake.seed('beverages', 'b1', record({ region: null }, { grapeVarieties: [] }))
    await fill()
    expect(stored()?.region).toBe('Bourgogne')
    expect(stored()?.wine).toMatchObject({ grapeVarieties: ['Chardonnay'] })
  })

  test('gives a record without sort keys all of them', async () => {
    const { _sort, purchase, ...unsorted } = record()
    fake.seed('beverages', 'b1', unsorted)
    await fill()
    expect(stored()?._sort).toEqual({
      vintage: 2020,
      region: 'Bourgogne',
      color: 'white',
      price: null,
    })
  })

  test('leaves a wine its owner edits or deletes while the migration runs', async () => {
    const edited = record({ updatedAt: new Date('2026-12-01T10:00:00Z') })
    fake.seed('beverages', 'edited', record())
    fake.seed('beverages', 'deleted', record())
    const run = fake.db.runTransaction.bind(fake.db)
    let raced = false
    fake.db.runTransaction = (async (body: never) => {
      if (!raced) {
        raced = true
        fake.seed('beverages', 'edited', edited)
        await fake.db.collection('beverages').doc('deleted').delete()
      }
      return run(body)
    }) as typeof fake.db.runTransaction
    expect(await fill()).toEqual({ ok: true, transformed: 0 })
    expect(stored('edited')).toEqual(edited)
    expect(stored('deleted')).toBeUndefined()
  })

  test('refuses a wine listed twice', async () => {
    expect(await fill([meursault, meursault])).toMatchObject({ ok: false })
  })
})
