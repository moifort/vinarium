import { describe, expect, test } from 'bun:test'
import type { Beverage } from '~/domain/beverage/types'
import {
  beverageDataOf,
  bottlesInCellar,
  boxFromGrid,
  gatheredWines,
  modelUnavailable,
  sameWineKey,
} from '~/domain/scan/business-rules'
import type { BottleBox, ScanResult } from '~/domain/scan/types'

const madiran: ScanResult = {
  recognized: true,
  name: 'Madiran',
  beverageType: 'wine',
  color: 'red',
  domain: 'Château Montus',
  vintage: 2016,
}
const box = (x: number): BottleBox => ({ x, y: 0.2, width: 0.1, height: 0.6 })
const unreadable: ScanResult = { recognized: false, name: '', beverageType: 'wine' }

describe('sameWineKey', () => {
  test('ignores case, accents and punctuation', () => {
    expect(sameWineKey({ ...madiran, domain: 'CHATEAU MONTUS' })).toBe(sameWineKey(madiran))
  })

  test('tells two vintages apart', () => {
    expect(sameWineKey({ ...madiran, vintage: 2017 })).not.toBe(sameWineKey(madiran))
  })
})

describe('gatheredWines', () => {
  test('counts the bottles of a case, apart from the loose ones of the same wine', () => {
    const caseOfSix: ScanResult = { ...madiran, isCase: true, caseSize: 6 }
    const wines = gatheredWines([
      { label: caseOfSix, box: box(0) },
      { label: madiran, box: box(0.2) },
      { label: caseOfSix, box: box(0.4) },
      { label: { ...caseOfSix, caseSize: 12 }, box: box(0.6) },
      { label: { ...madiran, isCase: true }, box: box(0.8) },
    ])

    expect(wines.map(({ count, cases }) => [count, cases])).toEqual([
      [12, 2],
      [1, 0],
      [12, 1],
      [1, 1],
    ])
  })

  test('gathers a case into one wine with its count and every box', () => {
    const wines = gatheredWines([
      { label: madiran, box: box(0) },
      { label: { ...madiran, name: 'MADIRAN' }, box: box(0.2) },
      { label: madiran, box: box(0.4) },
    ])

    expect(wines).toHaveLength(1)
    expect(wines[0]).toMatchObject({ count: 3, label: { name: 'Madiran' } })
    expect(wines[0].boxes.map((b) => b.x)).toEqual([0, 0.2, 0.4])
  })

  test('keeps every unreadable bottle apart, after the readable wines', () => {
    const wines = gatheredWines([
      { label: unreadable, box: box(0) },
      { label: madiran, box: box(0.2) },
      { label: unreadable, box: box(0.4) },
    ])

    expect(wines.map((wine) => [wine.label.recognized, wine.count])).toEqual([
      [true, 1],
      [false, 1],
      [false, 1],
    ])
  })
})

describe('bottlesInCellar', () => {
  const bottle = (cellar: boolean, vintage = 2016) =>
    ({
      id: 'b',
      userId: 'u',
      name: 'Madiran',
      producer: 'Chateau Montus',
      beverageType: 'wine',
      wine: { color: 'red', vintage },
      searchIndex: cellar ? ['madiran', 'incellar'] : ['madiran'],
    }) as unknown as Beverage

  test('counts the same wine standing in a cellar only', () => {
    expect(
      bottlesInCellar(madiran, [bottle(true), bottle(true), bottle(false), bottle(true, 2017)]),
    ).toBe(2)
  })

  test('counts nothing for an unreadable label', () => {
    expect(bottlesInCellar(unreadable, [bottle(true)])).toBe(0)
  })
})

describe('boxFromGrid', () => {
  test('turns the 0 to 1000 grid into fractions', () => {
    expect(boxFromGrid([100, 200, 900, 400])).toEqual({ x: 0.2, y: 0.1, width: 0.2, height: 0.8 })
  })

  test('clamps a box that spills over the edge', () => {
    const clamped = boxFromGrid([-50, 900, 1100, 1200])
    expect(clamped.x).toBe(0.9)
    expect(clamped.y).toBe(0)
    expect(clamped.width).toBeCloseTo(0.1)
    expect(clamped.height).toBe(1)
  })
})

describe('beverageDataOf', () => {
  test('writes the wine details and drops a value outside its brand', () => {
    const data = beverageDataOf({
      ...madiran,
      alcoholContent: 140,
      appellation: 'Madiran',
      grapeVarieties: ['Tannat'],
      drinkFrom: 2024,
      drinkUntil: 2040,
      estimatedPrice: 35,
    })

    expect(data.alcoholContent).toBeUndefined()
    expect(data.producer as string | undefined).toBe('Château Montus')
    expect(data.wine as unknown).toEqual({
      color: 'red',
      vintage: 2016,
      appellation: 'Madiran',
      grapeVarieties: ['Tannat'],
      drinkWindow: { from: 2024, until: 2040 },
    })
    expect(data.purchase as unknown).toEqual({ price: 35 })
  })

  test('writes the price found for a spirit', () => {
    const data = beverageDataOf({
      recognized: true,
      name: 'Lagavulin 16',
      beverageType: 'spirit',
      estimatedPrice: 89.9,
    })

    expect(data.purchase as unknown).toEqual({ price: 89.9 })
  })

  test.each([undefined, 0, -5])('writes no purchase for a price of %p', (estimatedPrice) => {
    expect(beverageDataOf({ ...madiran, estimatedPrice }).purchase).toBeUndefined()
  })

  test('writes no wine details for another beverage', () => {
    expect(
      beverageDataOf({ recognized: true, name: 'La Chouffe', beverageType: 'beer' }).wine,
    ).toBeUndefined()
  })
})

describe('a model call that failed', () => {
  const answered = (status: number) => Object.assign(new Error(`${status}`), { status })

  test('is an outage when the model is down or too slow', () => {
    expect(modelUnavailable(answered(503))).toBe(true)
    // As ofetch reports a timeout: an error of its own around the real one.
    const slow = new Error('no response', { cause: new DOMException('timeout', 'TimeoutError') })
    expect(modelUnavailable(slow)).toBe(true)
  })

  test('is ours to look at for anything else', () => {
    expect(modelUnavailable(answered(429))).toBe(false)
    expect(modelUnavailable(answered(400))).toBe(false)
    expect(modelUnavailable(new Error('Gemini did not return structured wine data'))).toBe(false)
  })
})
