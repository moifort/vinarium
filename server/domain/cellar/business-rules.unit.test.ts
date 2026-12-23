import { describe, expect, test } from 'bun:test'
import type { Beverage } from '~/domain/beverage/types'
import {
  cuveeMatches,
  cuveeSearchTerm,
  cuveesOf,
  effectiveCellarId,
  firstFreeSlot,
  isOutsideGrid,
  nextRank,
} from '~/domain/cellar/business-rules'
import type {
  CellarBottle,
  CellarCol,
  CellarId,
  CellarRow,
  PlacedBottleWithWine,
} from '~/domain/cellar/types'
import { searchIndexOf } from '~/domain/search/tokens'

const id = (value: string) => value as CellarId
const bottle = (cellarId?: string) =>
  ({ ...(cellarId === undefined ? {} : { cellarId: id(cellarId) }) }) as CellarBottle

describe('effectiveCellarId', () => {
  const household = new Set([id('hh_1'), id('garage')])

  test('a bottle naming a cellar of the household stands in it', () => {
    expect(effectiveCellarId(bottle('garage'), household, id('hh_1'))).toBe(id('garage'))
  })

  test('a bottle naming no cellar stands in the primary one', () => {
    expect(effectiveCellarId(bottle(), household, id('hh_1'))).toBe(id('hh_1'))
  })

  test('a bottle naming a cellar the household does not hold stands in the primary one', () => {
    expect(effectiveCellarId(bottle('usr_left-behind'), household, id('hh_1'))).toBe(id('hh_1'))
  })
})

describe('firstFreeSlot', () => {
  test('reads row by row from the top left', () => {
    expect(firstFreeSlot([{ row: 0, col: 0 } as CellarBottle], 2, 2)).toEqual({ row: 0, col: 1 })
  })

  test('finds nothing in a full grid', () => {
    const full = [0, 1].flatMap((row) => [0, 1].map((col) => ({ row, col }) as CellarBottle))
    expect(firstFreeSlot(full, 2, 2)).toBeUndefined()
  })

  test('a slotless bottle takes no slot', () => {
    const slotless = { row: 0, col: 0, slotless: true } as CellarBottle
    expect(firstFreeSlot([slotless], 1, 1)).toEqual({ row: 0, col: 0 })
  })
})

describe('nextRank', () => {
  test('starts at the first rank, then follows the highest one, gaps left', () => {
    const at = (col: number) => ({ row: 0, col }) as CellarBottle
    expect(nextRank([])).toEqual({ row: 0, col: 0 })
    expect(nextRank([at(4), at(1)])).toEqual({ row: 0, col: 5 })
  })
})

describe('isOutsideGrid', () => {
  const grid = { rows: 2, cols: 3 }
  test('the last slot is inside, one further is out', () => {
    expect(isOutsideGrid(grid, 1 as CellarRow, 2 as CellarCol)).toBe(false)
    expect(isOutsideGrid(grid, 2 as CellarRow, 0 as CellarCol)).toBe(true)
    expect(isOutsideGrid(grid, 0 as CellarRow, 3 as CellarCol)).toBe(true)
  })
})

describe('cuveesOf', () => {
  const placed = (name: string, cellarId: string, row: number, col: number, vintage?: number) =>
    ({
      beverageId: `${name}-${cellarId}-${row}-${col}`,
      cellarId: id(cellarId),
      row,
      col,
      rowLabel: 'A',
      colLabel: col + 1,
      hasSlot: true,
      createdAt: new Date(),
      wine: {
        name,
        producer: 'Roulot',
        beverageType: 'wine',
        wine: { ...(vintage ? { vintage } : {}) },
      },
    }) as unknown as PlacedBottleWithWine

  test('one cuvée per wine, by name then vintage, slots in cellar then grid order', () => {
    const cuvees = cuveesOf(
      [
        placed('Meursault', 'garage', 0, 0, 2020),
        placed('Charmes', 'garage', 1, 2),
        placed('Meursault', 'hh_1', 3, 1, 2020),
        placed('meursault', 'hh_1', 0, 4, 2020),
        placed('Meursault', 'hh_1', 0, 0, 2018),
      ],
      [id('hh_1'), id('garage')],
    )

    expect(
      cuvees.map(({ wine, slots }) => [
        wine.name as string,
        slots.map((s) => s.beverageId as string),
      ]),
    ).toEqual([
      ['Charmes', ['Charmes-garage-1-2']],
      ['Meursault', ['Meursault-hh_1-0-0']],
      ['meursault', ['meursault-hh_1-0-4', 'Meursault-hh_1-3-1', 'Meursault-garage-0-0']],
    ])
  })

  test('a search needs every word, accents and case aside, cellar names included', () => {
    const [cuvee] = cuveesOf([placed('Les Charmes', 'garage', 0, 0, 2020)], [id('garage')])
    if (!cuvee) throw new Error('no cuvée')
    const names = new Map([[id('garage'), 'Garage']])

    expect(cuveeMatches(cuvee, 'charmes 2020', names)).toBe(true)
    expect(cuveeMatches(cuvee, 'GÀRAGE roulot', names)).toBe(true)
    expect(cuveeMatches(cuvee, 'charmes 2019', names)).toBe(false)
    expect(cuveeMatches(cuvee, '  ', names)).toBe(true)
  })

  test.each([
    ['A1', true],
    ['a01', true],
    ['A 1', true],
    ['A-1', true],
    ['A2', false],
    ['B1', false],
    ['A11', false],
  ])('a slot finds the bottle standing there: %s', (search, found) => {
    const [cuvee] = cuveesOf([placed('Les Charmes', 'garage', 0, 0, 2020)], [id('garage')])
    if (!cuvee) throw new Error('no cuvée')
    expect(cuveeMatches(cuvee, search, new Map())).toBe(found)
  })

  test('a slot never finds a slotless bottle, which its cellar does find', () => {
    const slotless = { ...placed('Balvenie', 'placard', 0, 0), hasSlot: false }
    const [cuvee] = cuveesOf([slotless], [id('placard')])
    if (!cuvee) throw new Error('no cuvée')
    const names = new Map([[id('placard'), 'Placard']])
    expect(cuveeMatches(cuvee, 'A1', names)).toBe(false)
    expect(cuveeMatches(cuvee, 'placard', names)).toBe(true)
  })
})

describe('cuveeSearchTerm', () => {
  const wineOf = (
    name: string,
    opts: { producer?: string; vintage?: number; beverageType?: Beverage['beverageType'] } = {},
  ): Beverage =>
    ({
      id: 'w-1',
      userId: 'u-1',
      name,
      ...(opts.producer ? { producer: opts.producer } : {}),
      beverageType: opts.beverageType ?? 'wine',
      ...((opts.beverageType ?? 'wine') === 'wine'
        ? { wine: { color: 'red', ...(opts.vintage ? { vintage: opts.vintage } : {}) } }
        : {}),
      createdAt: new Date('2026-01-01'),
      updatedAt: new Date('2026-01-01'),
    }) as Beverage

  test('skips generic wine prefixes and picks the longest distinctive word', () => {
    expect(cuveeSearchTerm(wineOf('Château Pétrus', { producer: 'Château Pétrus' }))).toBe('petru')
    expect(cuveeSearchTerm(wineOf("Château d'Yquem"))).toBe('yquem')
    expect(cuveeSearchTerm(wineOf('Clos des Papes', { producer: 'Domaine Paul Avril' }))).toBe(
      'avril',
    )
  })

  test('falls back to generic word, then vintage, then beverage type', () => {
    expect(cuveeSearchTerm(wineOf('Grand Cru', { producer: 'Château' }))).toBe('chateau')
    expect(cuveeSearchTerm(wineOf('---', { vintage: 2018 }))).toBe('2018')
    expect(cuveeSearchTerm(wineOf('---', { beverageType: 'spirit' }))).toBe('type:spirit')
  })

  test.each([
    wineOf('Château Margaux', { producer: 'Château Margaux', vintage: 2015 }),
    wineOf("L'Angélus", { producer: 'Domaine de Bouärd', vintage: 2019 }),
    wineOf('Saint-Émilion Grand Cru', { vintage: 2020 }),
    wineOf('Grand Cru', { producer: 'Château' }),
    wineOf('---', { vintage: 2018 }),
    wineOf('---', { beverageType: 'beer' }),
  ])('always produces a token present in searchIndexOf: $name', (sample) => {
    expect(searchIndexOf(sample)).toContain(cuveeSearchTerm(sample))
  })
})
