import { afterEach, beforeEach, describe, expect, mock, test } from 'bun:test'
import { createHash } from 'node:crypto'
import { fakeDb, resetFakeFirestore } from '~/test/fake-firestore'

mock.module('~/system/firebase', () => ({ db: fakeDb }))
mock.module('~/system/config/index', () => ({ config: () => ({ googleApiKey: 'test-key' }) }))

const { Scan } = await import('~/domain/scan/index')
const { BottleDescription } = await import('~/domain/scan/primitives')

describe('scanWithCache', () => {
  let fake = resetFakeFirestore()

  beforeEach(() => {
    fake = resetFakeFirestore()
  })

  test('normalizes legacy cached results without beverageType to wine', async () => {
    const imageBuffer = Buffer.from('fake-jpeg-bytes')
    const imageHash = createHash('sha256').update(imageBuffer).digest('hex')
    // Cached before multi-beverage support: no beverageType field
    fake.seed('scan-cache', `${imageHash}~fr`, {
      imageHash,
      language: 'fr',
      result: { name: 'Château Margaux', color: 'red', vintage: 2018 },
      cachedAt: new Date(),
    })

    const { result } = await Scan.scanWithCache(imageBuffer, 'fr')

    expect(result.beverageType).toBe('wine')
    expect(result.name).toBe('Château Margaux')
    expect(result.color).toBe('red')
  })

  test('normalizes a legacy cached free-text style to a structured subtype', async () => {
    const imageBuffer = Buffer.from('other-fake-jpeg-bytes')
    const imageHash = createHash('sha256').update(imageBuffer).digest('hex')
    fake.seed('scan-cache', `${imageHash}~fr`, {
      imageHash,
      language: 'fr',
      result: { name: 'La Chouffe', beverageType: 'beer', style: 'Blonde forte' },
      cachedAt: new Date(),
    })

    const { result } = await Scan.scanWithCache(imageBuffer, 'fr')

    expect(result.beverageType).toBe('beer')
    expect(result.subtype).toBe('blonde')
  })

  test('normalizes a legacy cached sparkling color to white + sparkling subtype', async () => {
    const imageBuffer = Buffer.from('sparkling-fake-jpeg-bytes')
    const imageHash = createHash('sha256').update(imageBuffer).digest('hex')
    fake.seed('scan-cache', `${imageHash}~fr`, {
      imageHash,
      language: 'fr',
      result: { name: 'Crémant d’Alsace', beverageType: 'wine', color: 'sparkling' },
      cachedAt: new Date(),
    })

    const { result } = await Scan.scanWithCache(imageBuffer, 'fr')

    expect(result.color).toBe('white')
    expect(result.subtype).toBe('sparkling')
  })

  test('serves each language its own cache entry for the same image', async () => {
    const imageBuffer = Buffer.from('same-label-two-languages')
    const imageHash = createHash('sha256').update(imageBuffer).digest('hex')
    // The same label, cached once per language: a hit must return the entry
    // written in the caller's language, never the other one's text.
    fake.seed('scan-cache', `${imageHash}~fr`, {
      imageHash,
      language: 'fr',
      result: { name: 'Château Margaux', beverageType: 'wine', country: 'France' },
      cachedAt: new Date(),
    })
    fake.seed('scan-cache', `${imageHash}~ja`, {
      imageHash,
      language: 'ja',
      result: { name: 'シャトー・マルゴー', beverageType: 'wine', country: 'フランス' },
      cachedAt: new Date(),
    })

    const fr = await Scan.scanWithCache(imageBuffer, 'fr')
    const ja = await Scan.scanWithCache(imageBuffer, 'ja')

    expect(fr.cacheHit).toBe(true)
    expect(ja.cacheHit).toBe(true)
    expect(fr.result.country).toBe('France')
    expect(ja.result.country).toBe('フランス')
  })

  test('keys a photo sent with a description apart from the same photo alone', async () => {
    const imageBuffer = Buffer.from('label-with-a-note')
    const alone = createHash('sha256').update(imageBuffer).digest('hex')
    const withNote = createHash('sha256')
      .update(imageBuffer)
      .update('\u0000')
      .update('magnum')
      .digest('hex')
    fake.seed('scan-cache', `${alone}~fr`, {
      imageHash: alone,
      language: 'fr',
      result: { name: 'Château Margaux', beverageType: 'wine' },
      cachedAt: new Date(),
    })
    fake.seed('scan-cache', `${withNote}~fr`, {
      imageHash: withNote,
      language: 'fr',
      result: { name: 'Château Margaux (magnum)', beverageType: 'wine' },
      cachedAt: new Date(),
    })

    const plain = await Scan.scanWithCache(imageBuffer, 'fr')
    const noted = await Scan.scanWithCache(imageBuffer, 'fr', BottleDescription('magnum'))

    expect(plain.result.name).toBe('Château Margaux')
    expect(noted.result.name).toBe('Château Margaux (magnum)')
    expect(noted.cacheHit).toBe(true)
  })
})

describe('identifyWithCache', () => {
  let fake = resetFakeFirestore()

  beforeEach(() => {
    fake = resetFakeFirestore()
  })

  test('serves the same entry whatever the case and spacing of the description', async () => {
    const key = createHash('sha256')
      .update('text:')
      .update('\u0000')
      .update('grange des pères 2016')
      .digest('hex')
    fake.seed('scan-cache', `${key}~fr`, {
      imageHash: key,
      language: 'fr',
      result: {
        name: 'Grange des Pères',
        beverageType: 'wine',
        vintage: 2016,
        labelTraits: {
          paper: '#ffffff',
          ink: '#000000',
          metallic: false,
          typeface: 'garalde',
          capitals: false,
          frame: true,
          band: false,
          emblem: 'castle',
          shape: 'portrait',
          closure: 'wax',
        },
      },
      cachedAt: new Date(),
    })

    const { result, cacheHit } = await Scan.identifyWithCache(
      BottleDescription('Grange  des Pères\n2016'),
      'fr',
    )

    expect(result).not.toHaveProperty('labelTraits')
    expect(result.name).toBe('Grange des Pères')
    expect(result.vintage).toBe(2016)
    expect(cacheHit).toBe(true)
  })
})

describe('a label kept without its price', () => {
  const HOUR_MS = 60 * 60 * 1000
  const image = Buffer.from('unpriced-label')
  const imageKey = createHash('sha256').update(image).digest('hex')
  const textKey = createHash('sha256')
    .update('text:')
    .update('\u0000')
    .update('lagavulin 16')
    .digest('hex')
  const realFetch = globalThis.$fetch
  let fake = resetFakeFirestore()
  let asked: string[] = []
  let answer: () => unknown

  const seedAged = (key: string, ageMs: number, result: object = {}) =>
    fake.seed('scan-cache', `${key}~fr`, {
      imageHash: key,
      language: 'fr',
      result: { name: 'Lagavulin 16', beverageType: 'spirit', ...result },
      cachedAt: new Date(Date.now() - ageMs),
    })

  beforeEach(() => {
    fake = resetFakeFirestore()
    asked = []
    answer = () => ({
      candidates: [{ content: { parts: [{ text: '{"estimatedPrice": 89.9}' }] } }],
    })
    globalThis.$fetch = (async (url: string) => {
      asked.push(url)
      return answer()
    }) as unknown as typeof $fetch
  })

  afterEach(() => {
    globalThis.$fetch = realFetch
  })

  test('is priced again past the day, without reading the label again', async () => {
    seedAged(imageKey, 25 * HOUR_MS)

    const { result, cacheHit, searched } = await Scan.scanWithCache(image, 'fr')

    expect(result.estimatedPrice).toBe(89.9)
    expect(cacheHit).toBe(true)
    expect(searched).toBe(true)
    expect(asked).toHaveLength(1)
    expect(asked[0]).toContain('flash-lite')
    expect(fake.snapshot('scan-cache').get(`${imageKey}~fr`)).toMatchObject({
      result: { name: 'Lagavulin 16', estimatedPrice: 89.9 },
    })
  })

  test('counts a price of zero as none', async () => {
    seedAged(imageKey, 25 * HOUR_MS, { estimatedPrice: 0 })

    expect((await Scan.scanWithCache(image, 'fr')).result.estimatedPrice).toBe(89.9)
  })

  test('is priced again past the day when typed rather than photographed', async () => {
    seedAged(textKey, 25 * HOUR_MS)

    const { result, cacheHit, searched } = await Scan.identifyWithCache(
      BottleDescription('Lagavulin 16'),
      'fr',
    )

    expect(result.estimatedPrice).toBe(89.9)
    expect(cacheHit).toBe(true)
    expect(searched).toBe(true)
    expect(asked).toHaveLength(1)
  })

  test('is asked at most once a day, even when the lookup fails', async () => {
    seedAged(imageKey, 25 * HOUR_MS)
    answer = () => {
      throw new Error('offline')
    }

    const first = await Scan.scanWithCache(image, 'fr')
    await Scan.scanWithCache(image, 'fr')

    expect(first.result.name).toBe('Lagavulin 16')
    expect(first.searched).toBe(false)
    expect(asked).toHaveLength(1)
  })

  test.each([
    ['within the day', HOUR_MS, {}, {}],
    ['once priced', 400 * 24 * HOUR_MS, { estimatedPrice: 75 }, {}],
    ['with no web lookup left', 25 * HOUR_MS, {}, { webSearch: false }],
    ['when the app asks for the label alone', 25 * HOUR_MS, {}, { enrich: false }],
  ])('asks the web nothing %s', async (_when, age, result, options) => {
    seedAged(imageKey, age, result)

    expect(await Scan.scanWithCache(image, 'fr', undefined, options)).toMatchObject({
      cacheHit: true,
      searched: false,
    })
    expect(asked).toHaveLength(0)
  })
})

describe('a label read without the web', () => {
  const image = Buffer.from('label-read-alone')
  const realFetch = globalThis.$fetch
  let asked: string[] = []

  // The price printed on the label must not pass for a bottle already looked up.
  const label = { recognized: true, name: 'Clos Rouge', beverageType: 'wine', color: 'red' }
  const web = { estimatedPrice: 30, drinkFrom: 2027, drinkUntil: 2035 }

  const visionCalls = () => asked.filter((url) => !url.includes('flash-lite')).length

  beforeEach(() => {
    resetFakeFirestore()
    asked = []
    globalThis.$fetch = (async (url: string) => {
      asked.push(url)
      const answer = url.includes('flash-lite') ? web : { ...label, estimatedPrice: 25 }
      return { candidates: [{ content: { parts: [{ text: JSON.stringify(answer) }] } }] }
    }) as unknown as typeof $fetch
  })

  afterEach(() => {
    globalThis.$fetch = realFetch
  })

  test.each([
    ['for the app that enriches afterwards', { enrich: false }],
    ['with no web lookup left', { webSearch: false }],
  ])('is not read again when the same photo comes back, %s', async (_when, options) => {
    const first = await Scan.scanWithCache(image, 'fr', undefined, options)
    const again = await Scan.scanWithCache(image, 'fr', undefined, options)

    expect(first).toMatchObject({ cacheHit: false, searched: false })
    expect(again).toMatchObject({ cacheHit: true, searched: false })
    expect(again.result).toEqual(first.result)
    expect(asked).toHaveLength(1)
  })

  // iOS 1.9 and 1.10 on iOS 27.3 sent some photos twice within 0.2 s.
  test('is read once when the same photo is sent twice at the same moment', async () => {
    const [first, twin] = await Promise.all([
      Scan.scanWithCache(image, 'fr', undefined, { enrich: false }),
      Scan.scanWithCache(image, 'fr', undefined, { enrich: false }),
    ])

    expect(first).toMatchObject({ cacheHit: false, searched: false })
    expect(twin).toMatchObject({ cacheHit: true, searched: false })
    expect(twin.result).toEqual(first.result)
    expect(asked).toHaveLength(1)
  })

  test('is read for each language, note or other photo sent at the same moment', async () => {
    await Promise.all([
      Scan.scanWithCache(image, 'fr', undefined, { enrich: false }),
      Scan.scanWithCache(image, 'en', undefined, { enrich: false }),
      Scan.scanWithCache(image, 'fr', BottleDescription('magnum'), { enrich: false }),
      Scan.scanWithCache(Buffer.from('another-label'), 'fr', undefined, { enrich: false }),
    ])

    expect(visionCalls()).toBe(4)
  })

  test('is looked up on the web once when two lookups of the bottle run together', async () => {
    const bottle = { name: 'Clos Rouge', beverageType: 'wine', color: 'red' } as const
    const [first, twin] = await Promise.all([
      Scan.enrichBeverage(bottle, 'fr'),
      Scan.enrichBeverage(bottle, 'fr'),
    ])

    expect(first).toMatchObject({ cacheHit: false, searched: true })
    expect(twin).toMatchObject({ cacheHit: true, searched: false })
    expect(twin.result).toEqual(first.result)
    expect(asked).toHaveLength(1)
  })

  test('is identified once when the same name is sent twice at the same moment', async () => {
    globalThis.$fetch = (async (url: string) => {
      asked.push(url)
      return { candidates: [{ content: { parts: [{ text: JSON.stringify(label) }] } }] }
    }) as unknown as typeof $fetch
    const answers = await Promise.all([
      Scan.identifyWithCache(BottleDescription('Clos Rouge'), 'fr'),
      Scan.identifyWithCache(BottleDescription('clos  rouge'), 'fr'),
    ])

    expect(answers.map(({ cacheHit }) => cacheHit)).toEqual([false, true])
    expect(answers[1].result).toEqual(answers[0].result)
    expect(asked).toHaveLength(1)
  })

  test('is looked up at once when the web is asked for, then kept complete', async () => {
    await Scan.scanWithCache(image, 'fr', undefined, { enrich: false })

    const enriched = await Scan.scanWithCache(image, 'fr')
    const again = await Scan.scanWithCache(image, 'fr')

    expect(enriched).toMatchObject({ cacheHit: true, searched: true })
    expect(enriched.result).toMatchObject({ estimatedPrice: 25, drinkFrom: 2027 })
    expect(again).toMatchObject({ cacheHit: true, searched: false })
    expect(again.result).toEqual(enriched.result)
    expect(visionCalls()).toBe(1)
    expect(asked).toHaveLength(2)
  })

  test('is not kept when nothing was recognized, so another try starts over', async () => {
    label.recognized = false
    try {
      await Scan.scanWithCache(image, 'fr', undefined, { enrich: false })
      await Scan.scanWithCache(image, 'fr', undefined, { enrich: false })
    } finally {
      label.recognized = true
    }

    expect(visionCalls()).toBe(2)
  })
})

describe('enrichBeverage', () => {
  let fake = resetFakeFirestore()

  beforeEach(() => {
    fake = resetFakeFirestore()
  })

  test('hits the shared bottle cache regardless of case, accents or extra spaces', async () => {
    const key = Scan.enrichmentCacheKey({
      name: 'Château Margaux',
      beverageType: 'wine',
      color: 'red',
      vintage: 2018,
      appellation: 'Margaux',
    })
    fake.seed('scan-enrichment-cache', `${key}~fr`, {
      key,
      language: 'fr',
      result: {
        estimatedPrice: 650,
        drinkFrom: 2026,
        drinkUntil: 2050,
        grapeVarieties: ['Cabernet Sauvignon', 'Merlot'],
      },
      cachedAt: new Date(),
    })

    const { result, cacheHit } = await Scan.enrichBeverage(
      {
        name: '  chateau   MARGAUX ',
        beverageType: 'wine',
        color: 'red',
        vintage: 2018,
        appellation: 'margaux',
      },
      'fr',
    )

    expect(cacheHit).toBe(true)
    expect(result.estimatedPrice).toBe(650)
    expect(result.drinkFrom).toBe(2026)
    expect(result.grapeVarieties).toEqual(['Cabernet Sauvignon', 'Merlot'])
    // One lookup by id, under the id and its legacy one until migration 0011 has
    // run: a single query billed like the keyed read it replaces.
    expect(fake.docReads).toBe(0)
    expect(fake.queryReads).toBe(1)
  })

  describe('a cached lookup that found no price', () => {
    const lagavulin = { name: 'Lagavulin 16', beverageType: 'spirit' as const }
    const HOUR_MS = 60 * 60 * 1000
    const realFetch = globalThis.$fetch
    let calls = 0

    const seedAged = (ageMs: number) => {
      const key = Scan.enrichmentCacheKey(lagavulin)
      fake.seed('scan-enrichment-cache', `${key}~fr`, {
        key,
        language: 'fr',
        result: { country: 'Écosse' },
        cachedAt: new Date(Date.now() - ageMs),
      })
    }

    beforeEach(() => {
      calls = 0
      globalThis.$fetch = (async () => {
        calls++
        return { candidates: [{ content: { parts: [{ text: '{"estimatedPrice": 89.9}' }] } }] }
      }) as unknown as typeof $fetch
    })

    afterEach(() => {
      globalThis.$fetch = realFetch
    })

    test('answers for the day, so a rescan pays nothing', async () => {
      seedAged(HOUR_MS)

      const { result, cacheHit, searched } = await Scan.enrichBeverage(lagavulin, 'fr')

      expect(cacheHit).toBe(true)
      expect(searched).toBe(false)
      expect(result.country).toBe('Écosse')
      expect(calls).toBe(0)
    })

    test('is looked up again past the day', async () => {
      seedAged(25 * HOUR_MS)

      const { result, cacheHit, searched } = await Scan.enrichBeverage(lagavulin, 'fr')

      expect(cacheHit).toBe(false)
      expect(searched).toBe(true)
      expect(result.estimatedPrice).toBe(89.9)
      expect(calls).toBe(1)
    })

    test('still answers past the day once no web lookup is left', async () => {
      seedAged(25 * HOUR_MS)

      const { result, searched } = await Scan.enrichBeverage(lagavulin, 'fr', { webSearch: false })

      expect(result.country).toBe('Écosse')
      expect(searched).toBe(false)
      expect(calls).toBe(0)
    })

    test.each([
      ['an answer nobody can read is a lookup all the same', () => 'Introuvable.', true],
      ['a call that never got an answer is not one', () => Promise.reject(new Error('503')), false],
    ])('%s', async (_what, text, searched) => {
      globalThis.$fetch = (async () => ({
        candidates: [{ content: { parts: [{ text: await text() }] } }],
      })) as unknown as typeof $fetch

      expect(await Scan.enrichBeverage(lagavulin, 'fr')).toMatchObject({ result: {}, searched })
    })
  })

  test.each([
    ['subtype', { subtype: 'sweet' }],
    ['classification', { classification: 'Grand Cru' }],
    ['region', { region: 'Bordeaux' }],
    ['country', { country: 'France' }],
    ['alcohol content', { alcoholContent: 13.5 }],
    ['grape varieties', { grapeVarieties: ['Merlot'] }],
  ])('an answer asked with another %s is not shared', async (_what, detail) => {
    const realFetch = globalThis.$fetch
    const prompts: string[] = []
    globalThis.$fetch = (async (
      _url: string,
      { body }: { body: { contents: { parts: { text: string }[] }[] } },
    ) => {
      prompts.push(body.contents[0].parts[0].text)
      const text = JSON.stringify({ estimatedPrice: prompts.length * 10 })
      return { candidates: [{ content: { parts: [{ text }] } }] }
    }) as unknown as typeof $fetch
    try {
      const petrus = { name: 'Pétrus', beverageType: 'wine' as const, color: 'red' as const }
      await Scan.enrichBeverage({ ...petrus, ...detail } as typeof petrus, 'fr')
      const plain = await Scan.enrichBeverage(petrus, 'fr')
      const again = await Scan.enrichBeverage(petrus, 'fr')

      expect(prompts[0]).not.toBe(prompts[1])
      expect(plain).toMatchObject({ cacheHit: false, result: { estimatedPrice: 20 } })
      expect(again).toMatchObject({ cacheHit: true, result: { estimatedPrice: 20 } })
    } finally {
      globalThis.$fetch = realFetch
    }
  })

  test('keys red and white wines of the same estate apart in the enrichment cache', () => {
    const redKey = Scan.enrichmentCacheKey({
      name: 'Châteauneuf-du-Pape',
      beverageType: 'wine',
      domain: 'Château de Beaucastel',
      color: 'red',
      vintage: 2020,
    })
    const whiteKey = Scan.enrichmentCacheKey({
      name: 'Châteauneuf-du-Pape',
      beverageType: 'wine',
      domain: 'Château de Beaucastel',
      color: 'white',
      vintage: 2020,
    })

    expect(redKey).not.toBe(whiteKey)
  })

  test('mergeEnrichment preserves label ABV and user-provided price while filling web metadata', () => {
    const merged = Scan.mergeEnrichment(
      {
        recognized: true,
        name: 'Domaine de la Côte',
        beverageType: 'wine',
        color: 'red',
        domain: 'Domaine de la Côte',
        alcoholContent: 13.5,
        estimatedPrice: 45,
      },
      {
        domain: 'Autre Domaine',
        alcoholContent: 14.2,
        estimatedPrice: 68,
        drinkFrom: 2025,
        drinkUntil: 2033,
        grapeVarieties: ['Pinot Noir'],
        region: 'Californie',
        country: 'États-Unis',
      },
    )

    expect(merged.domain).toBe('Domaine de la Côte')
    expect(merged.alcoholContent).toBe(13.5)
    expect(merged.estimatedPrice).toBe(45)
    expect(merged.drinkFrom).toBe(2025)
    expect(merged.drinkUntil).toBe(2033)
    expect(merged.grapeVarieties).toEqual(['Pinot Noir'])
    expect(merged.region).toBe('Californie')
  })
})
