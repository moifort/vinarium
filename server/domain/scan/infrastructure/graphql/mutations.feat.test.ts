import { beforeEach, describe, expect, mock, test } from 'bun:test'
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
  enrichCalls: 0,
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
const aShelf = [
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
      options?: { enrich?: boolean },
    ) => {
      scanned.calls += 1
      scanned.description = description
      scanned.enrich = options?.enrich
      if (scanFails) throw scanFails
      return { result: aScanResult as unknown as ScanResult, cacheHit }
    },
    identifyWithCache: async (description: string) => {
      scanned.calls += 1
      scanned.description = description
      if (scanFails) throw scanFails
      return { result: aScanResult as unknown as ScanResult, cacheHit }
    },
    enrichBeverage: async () => {
      scanned.enrichCalls += 1
      if (scanFails) throw scanFails
      return { result: anEnrichment, cacheHit }
    },
    detectBottles: async () => {
      scanned.detections += 1
      if (scanFails) throw scanFails
      return { bottles: aShelf }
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
const { FREE_MONTHLY_SCANS, PREMIUM_MONTHLY_SCANS, WELCOME_SCANS, monthOf } =
  await import('~/domain/quota/business-rules')
const { QuotaCommand } = await import('~/domain/quota/command')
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
  scanned.detections = 0
  compedUserIds = []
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

const errorCodeOf = (result: Awaited<ReturnType<typeof execute>>) =>
  result.errors?.[0]?.extensions?.code

// Spend the whole free allowance the way a real month would.
const spendFreeAllowance = async () => {
  for (let i = 0; i < FREE_MONTHLY_SCANS; i++) await QuotaCommand.record(userId, 'free')
}

// Make this account Premium the way a verified purchase does.
const subscribe = async (expiresAt = new Date('2099-01-01T00:00:00.000Z')) => {
  fake.seed('entitlements', userId, {
    userId,
    productId: 'com.polyforms.vinarium.app.premium.yearly',
    originalTransactionId: '2000000900000001',
    appAccountToken: EntitlementQuery.tokenFor(userId) as string,
    expiresAt,
    updatedAt: new Date('2026-07-21T00:00:00.000Z'),
  })
}

describe('scanning within the free allowance', () => {
  test('returns the label and spends one scan', async () => {
    const result = await scan()

    expect(result.errors).toBeUndefined()
    expect(result.data?.scanBeverage).toMatchObject({ name: 'Château Margaux' })

    const quota = await execute(`query { quota { used remaining limit plan } }`)
    expect(quota.data?.quota).toMatchObject({
      used: 1,
      remaining: FREE_MONTHLY_SCANS - 1,
      limit: FREE_MONTHLY_SCANS,
      plan: 'FREE',
    })
  })

  test('lets the last scan of the allowance through', async () => {
    for (let i = 0; i < FREE_MONTHLY_SCANS - 1; i++) await QuotaCommand.record(userId, 'free')

    expect((await scan()).errors).toBeUndefined()
  })
})

describe('scanning on the scans granted at onboarding', () => {
  test('goes through once the month is spent', async () => {
    await QuotaCommand.grantWelcomeCredit(userId)
    await spendFreeAllowance()

    expect((await scan()).errors).toBeUndefined()
  })

  test('is what the allowance reports, month and grant apart', async () => {
    await QuotaCommand.grantWelcomeCredit(userId)
    await spendFreeAllowance()

    await scan()

    const quota = await execute(
      `query { quota { used remaining welcomeRemaining totalRemaining } }`,
    )
    expect(quota.data?.quota).toMatchObject({
      used: FREE_MONTHLY_SCANS,
      remaining: 0,
      welcomeRemaining: WELCOME_SCANS - 1,
      totalRemaining: WELCOME_SCANS - 1,
    })
  })

  test('is refused only once the grant is spent too', async () => {
    await QuotaCommand.grantWelcomeCredit(userId)
    await spendFreeAllowance()
    for (let i = 0; i < WELCOME_SCANS; i++) await QuotaCommand.record(userId, 'free')

    expect(errorCodeOf(await scan())).toBe('QUOTA_EXHAUSTED')
  })
})

describe('scanning once the free allowance is spent', () => {
  test('is refused with QUOTA_EXHAUSTED', async () => {
    await spendFreeAllowance()

    const result = await scan()

    expect(errorCodeOf(result)).toBe('QUOTA_EXHAUSTED')
  })

  test('never reaches the model, so it costs nothing to refuse', async () => {
    await spendFreeAllowance()

    await scan()

    expect(scanned.calls).toBe(0)
  })
})

describe('scanning as a subscriber', () => {
  test('goes through well past the free allowance', async () => {
    await subscribe()
    await spendFreeAllowance()

    const result = await scan()

    expect(result.errors).toBeUndefined()
    expect((await execute(`query { quota { plan } }`)).data?.quota).toMatchObject({
      plan: 'PREMIUM',
    })
  })

  test('falls back to the free allowance once the subscription has expired', async () => {
    await subscribe(new Date('2026-01-01T00:00:00.000Z'))
    await spendFreeAllowance()

    expect(errorCodeOf(await scan())).toBe('QUOTA_EXHAUSTED')
  })

  test('goes through for a comped account, which never bought anything', async () => {
    compedUserIds = [userId]
    await spendFreeAllowance()

    expect((await scan()).errors).toBeUndefined()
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
  // The plan, the month's counter and the granted balance, then the counter
  // again inside the transaction that spends it — that last one is the price of
  // counting two scans that land together as two. All keyed reads: gating a scan
  // must never scan a collection.
  // Until migration 0011 has run, the month's quota is looked up under its legacy
  // id too: one query for the gate, billed like the keyed read it replaces, and
  // one more keyed read when the spend finds no document under the current id.
  test('costs four keyed document reads and no collection scan', async () => {
    await scan()

    expect(fake.docReads).toBe(4)
    expect(fake.queryReads).toBe(1)
  })

  // Seeded rather than spent through the command: spending it would have read
  // the same counters first, and a request-memoized read is not billed twice.
  test('refusing a scan costs only the three gate reads', async () => {
    fake.seed('ai-quotas', `${userId}~${monthOf(new Date())}`, {
      userId,
      month: monthOf(new Date()),
      scans: FREE_MONTHLY_SCANS,
    })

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
    await spendFreeAllowance()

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
    `mutation { detectBottles(imageBase64: "aGVsbG8=") { count inCellar label { name recognized } boxes { x width } } }`,
  )

const addKept = (wines: string) =>
  execute(`mutation { addDetectedBeverages(wines: ${wines}) { id name } }`)

const madiranTimes = (count: number) =>
  `{ name: "Madiran", beverageType: WINE, color: RED, domain: "Château Montus", vintage: 2016, count: ${count} }`
const tempier = `{ name: "Bandol Rosé", beverageType: WINE, color: ROSE, count: 1 }`

describe('detecting the bottles of a photo', () => {
  test('is refused on the free plan, before the model is called', async () => {
    expect(errorCodeOf(await detect())).toBe('PREMIUM_REQUIRED')
    expect(scanned.detections).toBe(0)
  })

  test('gathers the bottles of one wine and keeps the unreadable one apart', async () => {
    await subscribe()

    const result = await detect()

    expect(result.errors).toBeUndefined()
    expect(result.data?.detectBottles).toEqual([
      {
        count: 2,
        inCellar: 0,
        label: { name: 'Madiran', recognized: true },
        boxes: [
          { x: 0, width: 0.2 },
          { x: 0.3, width: 0.2 },
        ],
      },
      {
        count: 1,
        inCellar: 0,
        label: { name: '', recognized: false },
        boxes: [{ x: 0.6, width: 0.2 }],
      },
    ])
  })

  test('spends no scan', async () => {
    await subscribe()

    await detect()

    expect((await execute(`query { quota { used } }`)).data?.quota).toMatchObject({ used: 0 })
  })

  test('counts the bottles of that wine already in a cellar', async () => {
    await subscribe()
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
    await subscribe()
    for (let i = 0; i < 20; i++) expect((await detect()).errors).toBeUndefined()

    expect(errorCodeOf(await detect())).toBe('DAILY_LIMIT_REACHED')
    expect(scanned.detections).toBe(20)
  })
})

describe('adding the wines kept from a photo', () => {
  test('writes one beverage per bottle and spends one scan per wine', async () => {
    await subscribe()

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

  test('writes what the web lookup found', async () => {
    await subscribe()

    const result = await execute(
      `mutation { addDetectedBeverages(wines: [${madiranTimes(1)}]) { region country } }`,
    )

    expect((result.data?.addDetectedBeverages as unknown[])[0]).toMatchObject({
      region: 'Bordeaux',
      country: 'France',
    })
  })

  test('is refused on the free plan', async () => {
    expect(errorCodeOf(await addKept(`[${madiranTimes(1)}]`))).toBe('PREMIUM_REQUIRED')
  })

  test('adds nothing when fewer scans are left than wines', async () => {
    await subscribe()
    for (let i = 0; i < PREMIUM_MONTHLY_SCANS - 1; i++) await QuotaCommand.record(userId, 'premium')

    expect(errorCodeOf(await addKept(`[${madiranTimes(2)}, ${tempier}]`))).toBe('QUOTA_EXHAUSTED')
    expect(fake.snapshot('beverages').size).toBe(0)
  })

  test('refuses a wine without its color', async () => {
    await subscribe()

    const result = await addKept(`[{ name: "Madiran", beverageType: WINE, count: 1 }]`)

    expect(errorCodeOf(result)).toBe('BAD_USER_INPUT')
  })

  test('refuses more than twenty-four bottles at once', async () => {
    await subscribe()

    expect(errorCodeOf(await addKept(`[${madiranTimes(25)}]`))).toBe('BAD_USER_INPUT')
  })
})
