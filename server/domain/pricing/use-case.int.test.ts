import { afterEach, beforeEach, describe, expect, mock, test } from 'bun:test'
import type { Beverage } from '~/domain/beverage/types'
import { legacyWineKeyOf, MAX_LOOKUPS_PER_DAY, wineKeyOf } from '~/domain/pricing/business-rules'
import { fakeDb, resetFakeFirestore } from '~/test/fake-firestore'

mock.module('~/system/firebase', () => ({ db: fakeDb }))
mock.module('~/system/config/index', () => ({
  config: () => ({ googleApiKey: 'test-key', premiumUserIds: ['paying'] }),
}))

const PricingUseCase = await import('~/domain/pricing/use-case')

const now = new Date('2026-06-01T02:00:00Z')
const originalFetch = (globalThis as Record<string, unknown>).$fetch

let fake = resetFakeFirestore()
let prompts: string[] = []
let answer: () => unknown

beforeEach(() => {
  fake = resetFakeFirestore()
  prompts = []
  answer = () => ({ prices: [30] })
  ;(globalThis as Record<string, unknown>).$fetch = async (
    _url: string,
    { body }: { body: { contents: { parts: { text: string }[] }[] } },
  ) => {
    prompts.push(body.contents[0].parts[0].text)
    return {
      candidates: [{ content: { parts: [{ text: JSON.stringify(answer()) }] } }],
      usageMetadata: { promptTokenCount: 10 },
    }
  }
})

afterEach(() => {
  ;(globalThis as Record<string, unknown>).$fetch = originalFetch
})

const bottle = (id: string, over: Record<string, unknown> = {}) => {
  const beverage = {
    id,
    userId: 'paying',
    name: `Vin ${id}`,
    beverageType: 'wine',
    wine: { color: 'red', vintage: 2015 },
    purchase: { price: 24 },
    searchIndex: ['incellar'],
    createdAt: new Date('2026-01-01'),
    updatedAt: new Date('2026-01-01'),
    ...over,
  }
  fake.seed('beverages', id, beverage)
  return wineKeyOf(beverage as unknown as Beverage)
}

describe('refreshPrices', () => {
  test('looks one wine up once, however many bottles of it stand in a cellar', async () => {
    const key = bottle('a', { name: 'Margaux' })
    bottle('b', { name: 'margaux' })

    expect(await PricingUseCase.refreshPrices(now)).toEqual({ lookedUp: 1, left: 0 })
    expect(prompts).toHaveLength(1)
    const stored = fake.snapshot('price-histories').get(key)
    expect(stored?.readings).toEqual([{ price: 30, at: now }])
    expect(JSON.stringify(stored)).not.toContain('paying')
  })

  test('keeps a reading another pass wrote while the web was answering', async () => {
    const key = bottle('a')
    const other = { price: 28, at: new Date('2026-05-31T02:00:00Z') }
    answer = () => {
      fake.seed('price-histories', key, { key, readings: [other], lookedUpAt: other.at })
      return { prices: [30] }
    }

    await PricingUseCase.refreshPrices(now)

    expect(fake.snapshot('price-histories').get(key)?.readings).toEqual([
      other,
      { price: 30, at: now },
    ])
  })

  test('a replay pays nothing, the next month reads again from the last price', async () => {
    const key = bottle('a')
    await PricingUseCase.refreshPrices(now)
    expect(await PricingUseCase.refreshPrices(now)).toEqual({ lookedUp: 0, left: 0 })
    expect(prompts).toHaveLength(1)

    await PricingUseCase.refreshPrices(new Date('2026-07-01T02:00:00Z'))
    expect(prompts).toHaveLength(2)
    expect(prompts[1]).toContain('30 €')
    expect(fake.snapshot('price-histories').get(key)?.readings).toHaveLength(2)
  })

  test('a history written under the former key goes on under the current one', async () => {
    const region = { region: 'Bordeaux' }
    const key = bottle('a', region)
    const former = legacyWineKeyOf(fake.snapshot('beverages').get('a') as unknown as Beverage)
    const at = new Date('2026-03-01')
    fake.seed('price-histories', former, {
      key: former,
      readings: [{ price: 28, at }],
      lookedUpAt: at,
    })

    await PricingUseCase.refreshPrices(now)

    expect(prompts[0]).toContain('28 €')
    expect(fake.snapshot('price-histories').get(key)).toMatchObject({
      key,
      readings: [{ price: 28 }, { price: 30 }],
    })
    expect(fake.snapshot('price-histories').get(former)?.readings).toHaveLength(1)
  })

  test('leaves out beers, unpriced and recent bottles, those gone, and accounts without a plan', async () => {
    bottle('beer', { beverageType: 'beer', wine: undefined })
    bottle('unpriced', { purchase: undefined })
    bottle('recent', { createdAt: new Date('2026-05-20') })
    bottle('drunk', { searchIndex: [] })
    bottle('lapsed', { userId: 'lapsed' })

    expect(await PricingUseCase.refreshPrices(now)).toEqual({ lookedUp: 0, left: 0 })
    expect(prompts).toEqual([])
  })

  test('stops at the ceiling of the day, a replay included', async () => {
    for (let i = 0; i < MAX_LOOKUPS_PER_DAY + 5; i++) bottle(`w${i}`)

    expect(await PricingUseCase.refreshPrices(now)).toEqual({
      lookedUp: MAX_LOOKUPS_PER_DAY,
      left: 5,
    })
    expect((await PricingUseCase.refreshPrices(now)).lookedUp).toBe(0)
    expect((await PricingUseCase.refreshPrices(new Date('2026-06-02T02:00:00Z'))).lookedUp).toBe(5)
  })

  test('a service that is down costs one wave and leaves the wines due', async () => {
    for (let i = 0; i < 12; i++) bottle(`w${i}`)
    answer = () => {
      throw new Error('402 prepayment credits are depleted')
    }

    expect(await PricingUseCase.refreshPrices(now)).toEqual({ lookedUp: 0, left: 12 })
    expect(prompts).toHaveLength(5)
  })

  test('answers nobody can read are counted and never hold back the wines behind them', async () => {
    for (let i = 0; i < 12; i++) bottle(`w${i}`)
    let calls = 0
    // JSON.stringify gives a quoted sentence: an answer without the closing JSON.
    answer = () => (++calls <= 5 ? 'Aucun marchand ne le propose.' : { prices: [30] })

    expect(await PricingUseCase.refreshPrices(now)).toEqual({ lookedUp: 12, left: 0 })
    const month = new Date().toISOString().slice(0, 7)
    expect(fake.snapshot('ai-usage').get(month)?.webLookups).toBe(12)
    const read = [...fake.snapshot('price-histories').values()]
    expect(read.filter(({ readings }) => (readings as unknown[]).length === 1)).toHaveLength(7)
  })

  test('a month s count out of reach stops neither the prices nor the pass', async () => {
    for (let i = 0; i < 12; i++) bottle(`w${i}`)
    const count = fake.failCollectionWith
    answer = () => {
      // Read once at the start of the pass, then lost.
      count('ai-usage', new Error('UNAVAILABLE'))
      return { prices: [30] }
    }

    expect(await PricingUseCase.refreshPrices(now)).toEqual({ lookedUp: 12, left: 0 })
    expect(fake.snapshot('price-histories').size).toBe(12)
  })

  test('a lookup Google answered is counted even when its price is not written down', async () => {
    bottle('a')
    answer = () => {
      fake.failCollectionWith('price-histories', new Error('UNAVAILABLE'))
      return { prices: [30] }
    }

    expect(await PricingUseCase.refreshPrices(now)).toEqual({ lookedUp: 0, left: 1 })
    const month = new Date().toISOString().slice(0, 7)
    expect(fake.snapshot('ai-usage').get(month)?.webLookups).toBe(1)
  })

  test('a first price that was another bottle gives way to two that agree', async () => {
    const key = bottle('a')
    for (const [month, price] of [
      ['06', 300],
      ['07', 30],
      ['08', 32],
    ] as const) {
      answer = () => ({ prices: [price] })
      await PricingUseCase.refreshPrices(new Date(`2026-${month}-05T02:00:00Z`))
    }
    expect(fake.snapshot('price-histories').get(key)?.readings).toEqual([
      { price: 30, at: new Date('2026-07-05T02:00:00Z') },
      { price: 32, at: new Date('2026-08-05T02:00:00Z') },
    ])
  })

  test('waits for the next month once the free searches are spent', async () => {
    bottle('a')
    const month = new Date().toISOString().slice(0, 7)
    fake.seed('ai-usage', month, { month, webLookups: 5000 })

    expect(await PricingUseCase.refreshPrices(now)).toEqual({ lookedUp: 0, left: 0 })
    expect(prompts).toEqual([])
  })
})
