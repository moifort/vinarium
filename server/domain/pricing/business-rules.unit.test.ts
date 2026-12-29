import { describe, expect, test } from 'bun:test'
import { shownPrice } from '~/domain/beverage/business-rules'
import type { Beverage } from '~/domain/beverage/types'
import {
  isDue,
  isFollowed,
  lookupsLeft,
  MAX_LOOKUPS_PER_DAY,
  trendOf,
  wineKeyOf,
  withLookup,
} from '~/domain/pricing/business-rules'
import type { PriceHistory } from '~/domain/pricing/types'
import { Eur } from '~/domain/shared/primitives'

const wine = (over: Record<string, unknown> = {}) =>
  ({
    id: 'w1',
    userId: 'u1',
    name: 'Château Margaux',
    producer: 'Château Margaux',
    beverageType: 'wine',
    wine: { color: 'red', vintage: 2015 },
    purchase: { price: 24 },
    createdAt: new Date('2026-01-10T10:00:00Z'),
    updatedAt: new Date('2026-01-10T10:00:00Z'),
    ...over,
  }) as unknown as Beverage

const history = (...readings: [string, number][]): PriceHistory => ({
  key: wineKeyOf(wine()),
  readings: readings.map(([at, price]) => ({ at: new Date(at), price: Eur(price) })),
  lookedUpAt: new Date(readings.at(-1)?.[0] ?? '2026-02-10'),
})

describe('wineKeyOf', () => {
  test('ignores accents, case and spacing, and who holds the bottle', () => {
    expect(wineKeyOf(wine({ id: 'w2', userId: 'u2', name: 'chateau  MARGAUX' }))).toBe(
      wineKeyOf(wine()),
    )
  })

  test('tells two vintages apart', () => {
    expect(wineKeyOf(wine({ wine: { color: 'red', vintage: 2016 } }))).not.toBe(wineKeyOf(wine()))
  })

  test.each([
    ['appellation', { wine: { color: 'red', vintage: 2015, appellation: 'Margaux' } }],
    ['classification', { wine: { color: 'red', vintage: 2015, classification: '1er Cru' } }],
    ['subtype', { subtype: 'sweet' }],
    ['region', { region: 'Bordeaux' }],
    ['country', { country: 'France' }],
    ['alcohol content', { alcoholContent: 13.5 }],
  ])('tells apart two wines looked up with another %s', (_what, over) => {
    expect(wineKeyOf(wine(over))).not.toBe(wineKeyOf(wine()))
  })
})

describe('shownPrice', () => {
  test('is the price at entry, never for a beer, never zero', () => {
    expect(shownPrice(wine())).toBe(Eur(24))
    expect(shownPrice(wine({ beverageType: 'beer' }))).toBeUndefined()
    expect(shownPrice(wine({ purchase: { price: 0 } }))).toBeUndefined()
    expect(shownPrice(wine({ purchase: undefined }))).toBeUndefined()
  })
})

describe('trendOf', () => {
  test('starts from the entry price, then each market reading', () => {
    expect(trendOf(wine(), history(['2026-02-10', 26], ['2026-03-12', 34]))?.points).toEqual([
      { price: Eur(24), at: new Date('2026-01-10T10:00:00Z') },
      { price: Eur(26), at: new Date('2026-02-10') },
      { price: Eur(34), at: new Date('2026-03-12') },
    ])
  })

  test('dates the entry from the purchase when it came before', () => {
    const bought = wine({ purchase: { price: 24, date: new Date('2020-05-01') } })
    expect(trendOf(bought, history(['2026-02-10', 26]))?.points[0].at).toEqual(
      new Date('2020-05-01'),
    )
    const later = wine({ purchase: { price: 24, date: new Date('2026-06-01') } })
    expect(trendOf(later, history(['2026-02-10', 26]))?.points[0].at).toEqual(wine().createdAt)
  })

  test('is absent with nothing to compare', () => {
    expect(trendOf(wine(), undefined)).toBeUndefined()
    // Read for someone else's bottle, before or just after this one came in.
    expect(trendOf(wine(), history(['2025-12-01', 26], ['2026-01-12', 27]))).toBeUndefined()
    expect(trendOf(wine({ purchase: undefined }), history(['2026-03-12', 34]))).toBeUndefined()
    expect(trendOf(wine({ beverageType: 'beer' }), history(['2026-03-12', 34]))).toBeUndefined()
  })
})

describe('the monthly rhythm', () => {
  test('a bottle is followed a month after it came in', () => {
    expect(isFollowed(wine(), new Date('2026-02-08'))).toBe(false)
    expect(isFollowed(wine(), new Date('2026-02-10'))).toBe(true)
  })

  test('a wine is due when never looked up, then every thirty days', () => {
    const read = history(['2026-02-10T04:00:20Z', 26])
    expect(isDue(undefined, new Date('2026-02-10'))).toBe(true)
    expect(isDue(read, new Date('2026-03-11T04:00:00Z'))).toBe(false)
    expect(isDue(read, new Date('2026-03-12T04:00:00Z'))).toBe(true)
  })

  test('the day has a ceiling', () => {
    const now = new Date('2026-02-10T05:00:00Z')
    expect(lookupsLeft([], now)).toBe(MAX_LOOKUPS_PER_DAY)
    expect(lookupsLeft([history(['2026-02-10T04:00:00Z', 26])], now)).toBe(MAX_LOOKUPS_PER_DAY - 1)
    expect(
      lookupsLeft(
        Array.from({ length: 50 }, () => history(['2026-02-10T04:00:00Z', 26])),
        now,
      ),
    ).toBe(0)
  })
})

describe('withLookup', () => {
  const now = new Date('2026-03-12')
  const read = history(['2026-02-10', 26])

  test('adds the price and moves the date', () => {
    const next = withLookup(read, Eur(28), now)
    expect(next.readings.map(({ price }) => price)).toEqual([Eur(26), Eur(28)])
    expect(next.lookedUpAt).toEqual(now)
  })

  test('keeps the readings when nothing, or another bottle, was found', () => {
    for (const price of [undefined, Eur(0), Eur(160), Eur(4)]) {
      const next = withLookup(read, price, now)
      expect(next.readings).toEqual(read.readings)
      expect(next.lookedUpAt).toEqual(now)
    }
  })

  // The first reading is compared with nothing: when it was a magnum, every right
  // price after it looks like the stray one.
  test('two lookups that agree outweigh a first reading that was another bottle', () => {
    const stray = history(['2026-02-10', 300])
    const april = new Date('2026-04-11')
    const doubted = withLookup(stray, Eur(30), now)
    expect(doubted.readings).toEqual(stray.readings)

    const settled = withLookup(doubted, Eur(32), april)
    expect(settled.readings).toEqual([
      { price: Eur(30), at: now },
      { price: Eur(32), at: april },
    ])
    expect(settled.refused).toBeUndefined()
  })

  test('readings that agreed with one another are kept when the price moves for good', () => {
    const settled = withLookup(
      withLookup(history(['2026-01-10', 25], ['2026-02-10', 26]), Eur(90), now),
      Eur(95),
      new Date('2026-04-11'),
    )
    expect(settled.readings.map(({ price }) => price)).toEqual([25, 26, 90, 95].map(Eur))
  })

  test('two strays that disagree change nothing, and a right price forgets them', () => {
    const doubted = withLookup(withLookup(read, Eur(160), now), Eur(4), new Date('2026-04-11'))
    expect(doubted.readings).toEqual(read.readings)

    const nothing = withLookup(doubted, undefined, new Date('2026-05-11'))
    expect(nothing.refused?.price).toBe(Eur(4))

    const right = withLookup(nothing, Eur(27), new Date('2026-06-10'))
    expect(right.readings.map(({ price }) => price)).toEqual([Eur(26), Eur(27)])
    expect(right.refused).toBeUndefined()
  })
})
