import { beforeEach, describe, expect, mock, spyOn, test } from 'bun:test'
import * as Sentry from '@sentry/bun'
import { graphql } from 'graphql'
import type { ScanResult } from '~/domain/scan/types'
import type { UserId } from '~/domain/shared/types'
import { fakeDb, resetFakeFirestore } from '~/test/fake-firestore'

mock.module('~/system/firebase', () => ({ db: fakeDb }))

// Nobody pays Google in a test: the scan is stubbed, and what is asserted is who
// is allowed to reach it and what reaching it costs the caller.
let cacheHit = false
let scanFails: false | Error = false
const scanned = {
  calls: 0,
  description: undefined as string | undefined,
  enrich: undefined as boolean | undefined,
  webSearch: undefined as boolean | undefined,
  enrichCalls: 0,
  webLookups: 0,
  detections: 0,
}

// Two bottles of one wine and an unreadable one.
const madiranLabel = {
  recognized: true,
  name: 'Madiran',
  beverageType: 'wine',
  color: 'red',
  domain: 'Château Montus',
  vintage: 2016,
}
const aShelf: { label: object; box: object }[] = [
  { label: madiranLabel, box: { x: 0, y: 0.1, width: 0.2, height: 0.8 } },
  { label: madiranLabel, box: { x: 0.3, y: 0.1, width: 0.2, height: 0.8 } },
  {
    label: { recognized: false, name: '', beverageType: 'wine' },
    box: { x: 0.6, y: 0.1, width: 0.2, height: 0.8 },
  },
]

const aScanResult = { recognized: true, name: 'Château Margaux', beverageType: 'wine' }
const anEnrichment = {
  estimatedPrice: 650,
  drinkFrom: 2026,
  drinkUntil: 2050,
  grapeVarieties: ['Cabernet Sauvignon', 'Merlot'],
  region: 'Bordeaux',
  country: 'France',
}

mock.module('~/domain/scan', () => ({
  Scan: {
    scanWithCache: async (
      _image: Buffer,
      _language: string,
      description?: string,
      options?: { enrich?: boolean; webSearch?: boolean },
    ) => {
      scanned.calls += 1
      scanned.description = description
      scanned.enrich = options?.enrich
      if (scanFails) throw scanFails
      scanned.webSearch = options?.webSearch
      return {
        result: aScanResult as unknown as ScanResult,
        cacheHit,
        searched: options?.webSearch === true && !cacheHit,
      }
    },
    identifyWithCache: async (
      description: string,
      _language: string,
      options?: { webSearch?: boolean },
    ) => {
      scanned.calls += 1
      scanned.description = description
      if (scanFails) throw scanFails
      return {
        result: aScanResult as unknown as ScanResult,
        cacheHit,
        searched: options?.webSearch === true && !cacheHit,
      }
    },
    enrichBeverage: async (
      _input: object,
      _language: string,
      options?: { webSearch?: boolean },
    ) => {
      scanned.enrichCalls += 1
      if (options?.webSearch) scanned.webLookups += 1
      if (scanFails) throw scanFails
      return {
        result: anEnrichment,
        cacheHit,
        searched: options?.webSearch === true && !cacheHit,
      }
    },
    detectBottles: async () => {
      scanned.detections += 1
      if (scanFails) throw scanFails
      return aShelf
    },
    mergeEnrichment: (label: ScanResult, enriched: Record<string, unknown>) => ({
      ...label,
      ...enriched,
    }),
  },
}))

let compedUserIds: string[] = []
mock.module('~/system/config/index', () => ({
  config: () => ({ premiumUserIds: compedUserIds }),
}))

const { schema } = await import('~/domain/shared/graphql/schema')
const { beverageSatelliteLoaders } = await import('~/domain/shared/graphql/loaders')
const { PREMIUM_MONTHLY_SCANS, monthOf } = await import('~/domain/quota/business-rules')
const { EntitlementQuery } = await import('~/domain/entitlement/query')

const userId = 'user-1' as UserId

let fake = resetFakeFirestore()
beforeEach(() => {
  fake = resetFakeFirestore()
  cacheHit = false
  scanFails = false
  scanned.calls = 0
  scanned.description = undefined
  scanned.enrich = undefined
  scanned.enrichCalls = 0
  scanned.webLookups = 0
  scanned.detections = 0
  compedUserIds = []
  // There is no free plan: a caller is a subscriber unless a test says otherwise.
  subscribe()
})

const execute = (source: string) =>
  graphql({
    schema,
    source,
    contextValue: { userId, event: undefined as never, loaders: beverageSatelliteLoaders(userId) },
  })

const scan = () => execute(`mutation { scanBeverage(imageBase64: "aGVsbG8=") { name recognized } }`)

const identify = (description = 'Château Margaux 2015') =>
  execute(`mutation { identifyBeverage(description: "${description}") { name recognized } }`)

const enrich = () =>
  execute(
    `query { enrichBeverage(input: { name: "Château Margaux", beverageType: WINE }) { region } }`,
  )

const lookupsOfMonth = () => fake.snapshot('ai-usage').get(monthOf(new Date()))?.webLookups

const errorCodeOf = (result: Awaited<ReturnType<typeof execute>>) =>
  result.errors?.[0]?.extensions?.code

// The month's counter, seeded rather than spent through the command: spending it would read
// the same counters first, and a request-memoized read is not billed twice.
const spentThisMonth = (scans: number) =>
  fake.seed('ai-quotas', `${userId}~${monthOf(new Date())}`, {
    userId,
    month: monthOf(new Date()),
    scans,
  })

// Scans granted outside the month, as onboarding handed them until 2026-12-22.
const granted = (scans: number) => fake.seed('ai-credits', userId, { userId, scans })

// Make this account Premium the way a verified purchase does.
const subscribe = (expiresAt = new Date('2099-01-01T00:00:00.000Z')) => {
  fake.seed('entitlements', userId, {
    userId,
    productId: 'com.polyforms.vinarium.app.premium.yearly',
    originalTransactionId: '2000000900000001',
    appAccountToken: EntitlementQuery.tokenFor(userId) as string,
    expiresAt,
    updatedAt: new Date('2026-07-21T00:00:00.000Z'),
  })
}

// The subscription, or the free month, ran out.
const lapse = () => subscribe(new Date('2026-01-01T00:00:00.000Z'))

describe('scanning as a subscriber', () => {
  test('returns the label and spends one scan', async () => {
    const result = await scan()

    expect(result.errors).toBeUndefined()
    expect(result.data?.scanBeverage).toMatchObject({ name: 'Château Margaux' })

    const quota = await execute(`query { quota { used remaining limit plan } }`)
    expect(quota.data?.quota).toMatchObject({
      used: 1,
      remaining: PREMIUM_MONTHLY_SCANS - 1,
      limit: PREMIUM_MONTHLY_SCANS,
      plan: 'PREMIUM',
    })
  })

  test('lets the last scan of the month through, and refuses the next', async () => {
    spentThisMonth(PREMIUM_MONTHLY_SCANS - 1)

    expect((await scan()).errors).toBeUndefined()
    expect(errorCodeOf(await scan())).toBe('QUOTA_EXHAUSTED')
  })

  test('draws on the granted scans once the month is spent', async () => {
    granted(2)
    spentThisMonth(PREMIUM_MONTHLY_SCANS)

    expect((await scan()).errors).toBeUndefined()

    const quota = await execute(
      `query { quota { used remaining welcomeRemaining totalRemaining } }`,
    )
    expect(quota.data?.quota).toMatchObject({
      used: PREMIUM_MONTHLY_SCANS,
      remaining: 0,
      welcomeRemaining: 1,
      totalRemaining: 1,
    })
  })
})

describe('scanning without a subscription', () => {
  test('is refused before the model is reached, so it costs nothing', async () => {
    lapse()

    expect(errorCodeOf(await scan())).toBe('QUOTA_EXHAUSTED')
    expect(scanned.calls).toBe(0)
  })

  test('is refused whatever was granted, and the allowance reads as empty', async () => {
    lapse()
    granted(20)

    expect(errorCodeOf(await scan())).toBe('QUOTA_EXHAUSTED')
    const quota = await execute(`query { quota { plan limit totalRemaining } }`)
    expect(quota.data?.quota).toMatchObject({ plan: 'NONE', limit: 0, totalRemaining: 0 })
  })

  test('goes through for a comped account', async () => {
    lapse()
    compedUserIds = [userId]

    expect((await scan()).errors).toBeUndefined()
  })
})

describe('while Google s searches are free', () => {
  test('a lookup is counted for the project and taken from nobody', async () => {
    await scan()

    const month = monthOf(new Date())
    expect(fake.snapshot('ai-usage').get(month)).toMatchObject({ webLookups: 1 })
    expect(fake.snapshot('ai-quotas').get(`${userId}~${month}`)).not.toContainKey('paidSearches')
  })

  test('a cached label looks nothing up, so nothing is counted', async () => {
    cacheHit = true

    await scan()

    expect(lookupsOfMonth() ?? 0).toBe(0)
  })

  test('a typed bottle and one completed after its scan each count their lookup', async () => {
    await identify()
    await enrich()

    expect(lookupsOfMonth()).toBe(2)
  })

  test('the wines kept from a photo count one lookup each, however many bottles', async () => {
    await addKept(`[${madiranTimes(3)}, ${tempier}]`)

    expect(lookupsOfMonth()).toBe(2)
  })
})

describe('once Google bills its searches', () => {
  beforeEach(() => {
    const month = monthOf(new Date())
    fake.seed('ai-usage', month, { month, webLookups: 900 })
  })

  test('a lookup is taken from the paid ones of the month', async () => {
    await scan()

    expect(scanned.webSearch).toBe(true)
    const quota = fake.snapshot('ai-quotas').get(`${userId}~${monthOf(new Date())}`)
    expect(quota).toMatchObject({ scans: 1, paidSearches: 1 })
  })

  test('the label is still read, without the web, once they are spent', async () => {
    const month = monthOf(new Date())
    fake.seed('ai-quotas', `${userId}~${month}`, { userId, month, scans: 30, paidSearches: 30 })

    expect((await scan()).errors).toBeUndefined()
    expect(scanned.webSearch).toBe(false)
  })

  test('every way to a lookup takes it from the paid ones', async () => {
    await identify()
    await enrich()
    await addKept(`[${madiranTimes(3)}, ${tempier}]`)

    const quota = fake.snapshot('ai-quotas').get(`${userId}~${monthOf(new Date())}`)
    expect(quota).toMatchObject({ paidSearches: 4 })
  })

  test('a count out of reach neither fails the scan nor gives its lookup away', async () => {
    fake.failCollectionWith('ai-usage', new Error('UNAVAILABLE'))

    expect((await scan()).errors).toBeUndefined()
    const quota = fake.snapshot('ai-quotas').get(`${userId}~${monthOf(new Date())}`)
    expect(quota).toMatchObject({ scans: 1, paidSearches: 1 })
  })
})

describe('requests that land together', () => {
  const month = monthOf(new Date())
  const quota = () => fake.snapshot('ai-quotas').get(`${userId}~${month}`)
  const used = () => quota()?.scans ?? 0
  const enrichTimes = (times: number) =>
    execute(
      `query { ${Array.from(
        { length: times },
        (_, i) => `e${i}: enrichBeverage(input: { name: "W${i}", beverageType: WINE }) { region }`,
      ).join(' ')} }`,
    )

  test('share the last scan of the month: one goes through', async () => {
    spentThisMonth(PREMIUM_MONTHLY_SCANS - 1)

    const results = await Promise.all([scan(), scan(), identify(), scan()])

    expect(results.filter(({ errors }) => !errors)).toHaveLength(1)
    expect(scanned.calls).toBe(1)
    expect(used()).toBe(PREMIUM_MONTHLY_SCANS)
  })

  test('share the last granted scan too', async () => {
    granted(1)
    spentThisMonth(PREMIUM_MONTHLY_SCANS)

    await Promise.all([scan(), scan(), scan()])

    expect(scanned.calls).toBe(1)
  })

  test('add wines only while each has its scan', async () => {
    spentThisMonth(PREMIUM_MONTHLY_SCANS - 3)
    const wines = `[${madiranTimes(1)}, ${tempier}]`

    const results = await Promise.all([addKept(wines), addKept(wines)])

    expect(results.map(errorCodeOf).filter(Boolean)).toEqual(['QUOTA_EXHAUSTED'])
    expect(fake.snapshot('beverages').size).toBe(2)
    expect(used()).toBe(PREMIUM_MONTHLY_SCANS - 1)
  })

  test('share the web lookups of the account once they are billed', async () => {
    fake.seed('ai-usage', month, { month, webLookups: 900 })
    fake.seed('ai-quotas', `${userId}~${month}`, { userId, month, scans: 0, paidSearches: 28 })

    expect((await enrichTimes(6)).errors).toBeUndefined()

    expect(scanned.webLookups).toBe(2)
    expect(quota()).toMatchObject({ paidSearches: 30 })
    expect(lookupsOfMonth()).toBe(902)
  })

  test('share the last free lookups of the month, then take from the account', async () => {
    fake.seed('ai-usage', month, { month, webLookups: 898 })

    await enrichTimes(6)

    expect(quota()).toMatchObject({ paidSearches: 4 })
    expect(lookupsOfMonth()).toBe(904)
  })
})

describe('what a scan actually costs the caller', () => {
  test('a cached label spends nothing', async () => {
    cacheHit = true

    await scan()

    expect((await execute(`query { quota { used } }`)).data?.quota).toMatchObject({ used: 0 })
  })

  test('a failed model call spends nothing', async () => {
    scanFails = new Error('Gemini is down')

    const result = await scan()

    expect(errorCodeOf(result)).toBe('SCAN_FAILED')
    expect((await execute(`query { quota { used } }`)).data?.quota).toMatchObject({ used: 0 })
  })

  test('failed calls are given back up to thirty times a month', async () => {
    scanFails = new Error('Gemini is down')

    for (let i = 0; i < 32; i++) expect(errorCodeOf(await scan())).toBe('SCAN_FAILED')

    expect(fake.snapshot('ai-quotas').get(`${userId}~${monthOf(new Date())}`)).toMatchObject({
      scans: 2,
      refunds: 30,
    })
  })

  // What ofetch says when Google answers 4xx: the method, the full URL and the
  // status. The URL names the model and carried the API key for a long time,
  // so none of it may reach a client, nor Sentry through the client.
  test('a failed model call never tells the caller where or how it failed', async () => {
    scanFails = new Error(
      '[POST] "https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash:generateContent?key=AIzaSyFAKE": 404 Not Found',
    )

    const result = await scan()

    expect(errorCodeOf(result)).toBe('SCAN_FAILED')
    const message = result.errors?.[0]?.message ?? ''
    expect(message).not.toContain('googleapis.com')
    expect(message).not.toContain('key=')
    expect(message).not.toContain('AIzaSy')
  })

  test('an oversized image is refused before the quota is even read', async () => {
    const tooBig = 'a'.repeat(14 * 1024 * 1024)
    const result = await execute(`mutation { scanBeverage(imageBase64: "${tooBig}") { name } }`)

    expect(errorCodeOf(result)).toBe('IMAGE_TOO_LARGE')
    expect(scanned.calls).toBe(0)
  })
})

describe('the reads a gated scan pays for', () => {
  // The plan, the month's counter, the granted balance and the project's web
  // lookups of the month, then the counter
  // again inside the transaction that spends it — that last one is the price of
  // counting two scans that land together as two. All keyed reads: gating a scan
  // must never scan a collection.
  // Until migration 0011 has run, the month's quota is looked up under its legacy
  // id too: one query for the gate, billed like the keyed read it replaces, and
  // one more keyed read when the spend finds no document under the current id.
  test('costs five keyed document reads and no collection scan', async () => {
    await scan()

    expect(fake.docReads).toBe(5)
    expect(fake.queryReads).toBe(1)
  })

  test('refusing a scan costs only the three gate reads', async () => {
    spentThisMonth(PREMIUM_MONTHLY_SCANS)

    expect(errorCodeOf(await scan())).toBe('QUOTA_EXHAUSTED')
    expect(fake.docReads).toBe(2)
    expect(fake.queryReads).toBe(1)
  })
})

describe('a photo sent with a description', () => {
  test('hands the description, trimmed, to the scan', async () => {
    const result = await execute(
      `mutation { scanBeverage(imageBase64: "aGVsbG8=", description: "  magnum ") { name } }`,
    )

    expect(result.errors).toBeUndefined()
    expect(scanned.description).toBe('magnum')
  })

  test('is refused when the description is blank, before the model is reached', async () => {
    const result = await execute(
      `mutation { scanBeverage(imageBase64: "aGVsbG8=", description: "   ") { name } }`,
    )

    expect(errorCodeOf(result)).toBe('BAD_USER_INPUT')
    expect(scanned.calls).toBe(0)
  })
})

describe('identifying a beverage from a description', () => {
  test('returns the beverage and spends one scan', async () => {
    const result = await identify()

    expect(result.errors).toBeUndefined()
    expect(result.data?.identifyBeverage).toMatchObject({ name: 'Château Margaux' })
    expect(scanned.description).toBe('Château Margaux 2015')
    expect((await execute(`query { quota { used } }`)).data?.quota).toMatchObject({ used: 1 })
  })

  test('is refused with QUOTA_EXHAUSTED once the allowance is spent, like a scan', async () => {
    spentThisMonth(PREMIUM_MONTHLY_SCANS)

    expect(errorCodeOf(await identify())).toBe('QUOTA_EXHAUSTED')
    expect(scanned.calls).toBe(0)
  })

  test('a cached description spends nothing', async () => {
    cacheHit = true

    await identify()

    expect((await execute(`query { quota { used } }`)).data?.quota).toMatchObject({ used: 0 })
  })

  test('a failed model call spends nothing', async () => {
    scanFails = new Error('Gemini is down')

    expect(errorCodeOf(await identify())).toBe('SCAN_FAILED')
    expect((await execute(`query { quota { used } }`)).data?.quota).toMatchObject({ used: 0 })
  })

  test('is refused past the length a description needs', async () => {
    expect(errorCodeOf(await identify('a'.repeat(301)))).toBe('BAD_USER_INPUT')
    expect(scanned.calls).toBe(0)
  })
})

describe('decoupled scan enrichment', () => {
  test('scanBeverage forwards enrich: false for fast label-only responses', async () => {
    const result = await execute(
      `mutation { scanBeverage(imageBase64: "aGVsbG8=", enrich: false) { name recognized } }`,
    )

    expect(result.errors).toBeUndefined()
    expect(scanned.enrich).toBe(false)
  })

  test('enrichBeverage returns web metadata without spending a second scan', async () => {
    const result = await execute(
      `query {
        enrichBeverage(input: { name: "Château Margaux", beverageType: WINE, color: RED, vintage: 2018 }) {
          estimatedPrice
          drinkFrom
          drinkUntil
          grapeVarieties
          region
        }
      }`,
    )

    expect(result.errors).toBeUndefined()
    expect(result.data?.enrichBeverage).toMatchObject({
      estimatedPrice: 650,
      drinkFrom: 2026,
      drinkUntil: 2050,
      grapeVarieties: ['Cabernet Sauvignon', 'Merlot'],
      region: 'Bordeaux',
    })
    expect(scanned.enrichCalls).toBe(1)
    expect((await execute(`query { quota { used } }`)).data?.quota).toMatchObject({ used: 0 })
  })
})

const detect = () =>
  execute(
    `mutation { detectBottles(imageBase64: "aGVsbG8=") { count cases inCellar label { name recognized isCase caseSize } boxes { x width } } }`,
  )

const addKept = (wines: string) =>
  execute(`mutation { addDetectedBeverages(wines: ${wines}) { id name } }`)

const madiranTimes = (count: number) =>
  `{ name: "Madiran", beverageType: WINE, color: RED, domain: "Château Montus", vintage: 2016, count: ${count} }`
const tempier = `{ name: "Bandol Rosé", beverageType: WINE, color: ROSE, count: 1 }`

describe('detecting the bottles of a photo', () => {
  test('is refused without a subscription, before the model is called', async () => {
    lapse()

    expect(errorCodeOf(await detect())).toBe('PREMIUM_REQUIRED')
    expect(scanned.detections).toBe(0)
  })

  test('gathers the bottles of one wine and keeps the unreadable one apart', async () => {
    const result = await detect()

    expect(result.errors).toBeUndefined()
    expect(result.data?.detectBottles).toEqual([
      {
        count: 2,
        cases: 0,
        inCellar: 0,
        label: { name: 'Madiran', recognized: true, isCase: false, caseSize: null },
        boxes: [
          { x: 0, width: 0.2 },
          { x: 0.3, width: 0.2 },
        ],
      },
      {
        count: 1,
        cases: 0,
        inCellar: 0,
        label: { name: '', recognized: false, isCase: false, caseSize: null },
        boxes: [{ x: 0.6, width: 0.2 }],
      },
    ])
  })

  test('says which wines come in a case, and that its size is unknown', async () => {
    aShelf.push(
      { label: { ...aShelf[0].label, isCase: true, caseSize: 6 }, box: aShelf[0].box },
      { label: { ...aShelf[0].label, isCase: true }, box: aShelf[0].box },
    )
    const result = await detect().finally(() => aShelf.splice(-2))

    const wines = result.data?.detectBottles as object[]
    expect(wines).toMatchObject([
      { count: 2, cases: 0, label: { isCase: false } },
      { count: 6, cases: 1, label: { isCase: true, caseSize: 6 } },
      { count: 1, cases: 1, label: { isCase: true, caseSize: null } },
      { cases: 0, label: { recognized: false } },
    ])
  })

  test('spends no scan', async () => {
    await detect()

    expect((await execute(`query { quota { used } }`)).data?.quota).toMatchObject({ used: 0 })
  })

  test('counts the bottles of that wine already in a cellar', async () => {
    fake.seed('beverages', 'b1', {
      id: 'b1',
      userId,
      name: 'Madiran',
      producer: 'Chateau Montus',
      beverageType: 'wine',
      wine: { color: 'red', vintage: 2016 },
      searchIndex: ['madiran', 'incellar'],
      createdAt: new Date('2026-01-01'),
      updatedAt: new Date('2026-01-01'),
    })

    const result = await detect()

    expect((result.data?.detectBottles as unknown[])[0]).toMatchObject({ inCellar: 1 })
  })

  test('stops past twenty photos in a day', async () => {
    for (let i = 0; i < 20; i++) expect((await detect()).errors).toBeUndefined()

    expect(errorCodeOf(await detect())).toBe('DAILY_LIMIT_REACHED')
    expect(scanned.detections).toBe(20)
  })
})

describe('adding the wines kept from a photo', () => {
  test('writes one beverage per bottle and spends one scan per wine', async () => {
    const result = await addKept(`[${madiranTimes(3)}, ${tempier}]`)

    expect(result.errors).toBeUndefined()
    expect((result.data?.addDetectedBeverages as { name: string }[]).map((b) => b.name)).toEqual([
      'Madiran',
      'Madiran',
      'Madiran',
      'Bandol Rosé',
    ])
    expect(scanned.enrichCalls).toBe(2)
    expect((await execute(`query { quota { used } }`)).data?.quota).toMatchObject({ used: 2 })
  })

  test('writes every kept bottle in one batch, so a failure never leaves part of them', async () => {
    await addKept(`[${madiranTimes(3)}, ${tempier}]`)

    const adding = fake.batches.filter(({ ops }) =>
      ops.some(({ ref }) => ref.collection === 'beverages'),
    )
    expect(adding).toHaveLength(1)
    expect(adding[0].ops).toHaveLength(4)
  })

  test('writes what the web lookup found', async () => {
    const result = await execute(
      `mutation { addDetectedBeverages(wines: [${madiranTimes(1)}]) { region country } }`,
    )

    expect((result.data?.addDetectedBeverages as unknown[])[0]).toMatchObject({
      region: 'Bordeaux',
      country: 'France',
    })
  })

  test('is refused without a subscription', async () => {
    lapse()

    expect(errorCodeOf(await addKept(`[${madiranTimes(1)}]`))).toBe('PREMIUM_REQUIRED')
  })

  test('adds nothing when fewer scans are left than wines', async () => {
    spentThisMonth(PREMIUM_MONTHLY_SCANS - 1)

    expect(errorCodeOf(await addKept(`[${madiranTimes(2)}, ${tempier}]`))).toBe('QUOTA_EXHAUSTED')
    expect(fake.snapshot('beverages').size).toBe(0)
  })

  test('a refused list spends nothing', async () => {
    await addKept(`[{ name: "Madiran", beverageType: WINE, count: 1 }]`)

    expect((await execute(`query { quota { used } }`)).data?.quota).toMatchObject({ used: 0 })
  })

  test('refuses a wine without its color', async () => {
    const result = await addKept(`[{ name: "Madiran", beverageType: WINE, count: 1 }]`)

    expect(errorCodeOf(result)).toBe('BAD_USER_INPUT')
  })

  test('refuses more than sixty bottles at once', async () => {
    expect((await addKept(`[${madiranTimes(48)}, ${madiranTimes(12)}]`)).errors).toBeUndefined()
    expect(errorCodeOf(await addKept(`[${madiranTimes(61)}]`))).toBe('BAD_USER_INPUT')
  })
})

describe('a scan refused while the model is down', () => {
  const answered = (status: number) => Object.assign(new Error(`${status}`), { status })
  const reported = () => {
    const messages = spyOn(Sentry, 'captureMessage').mockReturnValue('')
    const errors = spyOn(Sentry, 'captureException').mockReturnValue('')
    messages.mockClear()
    errors.mockClear()
    return { messages, errors }
  }

  test('raises one same alert, whatever the outage', async () => {
    const { messages, errors } = reported()
    scanFails = answered(503)
    expect(errorCodeOf(await scan())).toBe('SCAN_FAILED')
    scanFails = new Error('no response', { cause: new DOMException('timeout', 'TimeoutError') })
    expect(errorCodeOf(await scan())).toBe('SCAN_FAILED')

    const alert = '[scan] model unavailable, scan refused'
    expect(messages.mock.calls.map(([message]) => message)).toEqual([alert, alert])
    expect(errors).not.toHaveBeenCalled()
  })

  test('is told apart from a failure of ours, reported with its error', async () => {
    const { messages, errors } = reported()
    const refused = answered(429)
    scanFails = refused
    await scan()

    expect(errors.mock.calls.map(([error]) => error)).toEqual([refused])
    expect(messages).not.toHaveBeenCalled()
  })
})
