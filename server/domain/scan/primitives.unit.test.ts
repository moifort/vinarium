import { describe, expect, test } from 'bun:test'
import {
  BottleDescription,
  extractJsonObject,
  MAX_BOTTLE_DESCRIPTION_LENGTH,
  parseDetectionResponse,
  parseEnrichResponse,
  parseMarketPrice,
  parseScanResponse,
  scanLanguageFrom,
} from '~/domain/scan/primitives'

describe('scanLanguageFrom', () => {
  test('reads the primary subtag of the first listed language', () => {
    expect(scanLanguageFrom('de-CH,de;q=0.9,en;q=0.8')).toBe('de')
    expect(scanLanguageFrom('ja-JP')).toBe('ja')
    expect(scanLanguageFrom('PT-BR')).toBe('pt')
  })

  test('keeps a bare supported language as-is', () => {
    expect(scanLanguageFrom('fr')).toBe('fr')
    expect(scanLanguageFrom('it')).toBe('it')
  })

  test('falls back to English for an unsupported or missing language', () => {
    expect(scanLanguageFrom('nl-NL')).toBe('en')
    expect(scanLanguageFrom('')).toBe('en')
    expect(scanLanguageFrom(undefined)).toBe('en')
  })
})

describe('parseScanResponse', () => {
  // Gemini answers an absent field with an explicit null, which the model must
  // not carry: an absent cuvee is no cuvee at all.
  test('keeps the cuvee read on the label and drops an absent one', () => {
    expect(
      parseScanResponse('{"name":"Puligny","beverageType":"wine","cuvee":"Les Pucelles"}').cuvee,
    ).toBe('Les Pucelles')
    expect(
      parseScanResponse('{"name":"Margaux","beverageType":"wine","cuvee":null}').cuvee,
    ).toBeUndefined()
  })
})

describe('BottleDescription', () => {
  test('keeps what was typed, without the surrounding blanks', () => {
    expect<string>(BottleDescription('  Grange des Pères 2016 rouge \n')).toBe(
      'Grange des Pères 2016 rouge',
    )
  })

  test('refuses a description with nothing in it', () => {
    expect(() => BottleDescription('')).toThrow()
    expect(() => BottleDescription('   ')).toThrow()
  })

  test('refuses a description past the length a description needs', () => {
    expect(BottleDescription('a'.repeat(MAX_BOTTLE_DESCRIPTION_LENGTH))).toHaveLength(
      MAX_BOTTLE_DESCRIPTION_LENGTH,
    )
    expect(() => BottleDescription('a'.repeat(MAX_BOTTLE_DESCRIPTION_LENGTH + 1))).toThrow()
  })

  const traits = {
    paper: '#F3EAD6',
    ink: '#3a2c1c',
    accent: null,
    metallic: false,
    typeface: 'garalde',
    capitals: true,
    frame: true,
    band: false,
    emblem: 'castle',
    shape: 'portrait',
  }

  test('keeps the label traits read off the photo, colours in lower case', () => {
    const parsed = parseScanResponse(
      JSON.stringify({ name: 'Talbot', beverageType: 'wine', labelTraits: traits }),
    )
    expect(parsed.labelTraits as unknown).toEqual({
      paper: '#f3ead6',
      ink: '#3a2c1c',
      metallic: false,
      typeface: 'garalde',
      capitals: true,
      frame: true,
      band: false,
      emblem: 'castle',
      shape: 'portrait',
    })
  })

  test('keeps the band, the cut and the slant of the name, the lines only as an angle', () => {
    const labelTraits = {
      ...traits,
      band: true,
      cut: 'crenellated',
      bandColor: '#1D2325',
      bandPlace: 'bottom',
      titleLine: [520, 442, 427, 672],
      levelLine: [632, 470, 634, 646],
      titleMetallic: true,
    }
    const photo = { name: 'La Tour', beverageType: 'wine', labelTraits }
    const read = parseScanResponse(JSON.stringify(photo), 1569 / 1600)
    expect(read.labelTraits).toMatchObject({
      cut: 'crenellated',
      bandColor: '#1d2325',
      bandPlace: 'bottom',
      titleSlant: 23,
      titleMetallic: true,
    })
    expect(read.labelTraits).not.toHaveProperty('titleLine')
    expect(read.labelTraits).not.toHaveProperty('levelLine')

    const detected = parseDetectionResponse(
      JSON.stringify({ bottles: [{ ...photo, box_2d: [0, 0, 800, 200] }] }),
      1569 / 1600,
    )
    expect(detected[0].label.labelTraits).toEqual(read.labelTraits)
  })

  test('drops a cut, a band or a line it cannot read and keeps the rest of the label', () => {
    const read = parseScanResponse(
      JSON.stringify({
        name: 'Talbot',
        labelTraits: {
          ...traits,
          cut: 'wavy',
          bandColor: 'navy',
          bandPlace: null,
          titleLine: [1],
          titleMetallic: null,
        },
      }),
      1,
    )
    expect(read.labelTraits).toMatchObject({ paper: '#f3ead6', emblem: 'castle' })
    for (const key of ['cut', 'bandColor', 'bandPlace', 'titleSlant', 'titleMetallic']) {
      expect(read.labelTraits).not.toHaveProperty(key)
    }
  })

  test('retains observed bottle details independently of an unreadable closure or tint', () => {
    const labelTraits = {
      ...traits,
      bottleShape: 'square',
      glassColor: 'clear',
      liquidColor: '#AD6714',
      closure: 'unknown',
      closureColor: null,
      thickBase: true,
      ribbed: false,
    }
    const photo = { name: 'Cairn', beverageType: 'spirit', labelTraits }
    const single = parseScanResponse(JSON.stringify(photo))
    expect(single.labelTraits).toMatchObject({
      bottleShape: 'square',
      liquidColor: '#ad6714',
      thickBase: true,
      ribbed: false,
      paper: '#f3ead6',
    })
    for (const key of ['glassColor', 'closure', 'closureColor']) {
      expect(single.labelTraits).not.toHaveProperty(key)
    }
    const multi = parseDetectionResponse(
      JSON.stringify({
        bottles: [
          { ...photo, box_2d: [0, 0, 800, 200] },
          { ...photo, box_2d: [0, 300, 800, 500], labelTraits: traits },
        ],
      }),
    )
    expect(multi[0].label.labelTraits).toEqual(single.labelTraits)
    expect(multi[1].label.labelTraits).not.toHaveProperty('bottleShape')
  })

  test.each([
    [
      { isCase: true, caseSize: 6 },
      { isCase: true, caseSize: 6 },
    ],
    [{ isCase: true, caseSize: null }, { isCase: true }],
    [{ isCase: true, caseSize: 750 }, { isCase: true }],
    [{ isCase: false, caseSize: 6 }, {}],
    [{ isCase: null, caseSize: null }, {}],
    [{}, {}],
  ])('reads the case %j as %j, the same once cached', (read, kept) => {
    const caseOf = (value: object) => {
      const { isCase, caseSize } = parseScanResponse(JSON.stringify(value))
      return { isCase, caseSize }
    }
    const parsed = parseScanResponse(
      JSON.stringify({ name: 'Talbot', beverageType: 'wine', ...read }),
    )
    expect(caseOf(parsed) as object).toEqual(kept)
    expect('isCase' in parsed).toBe('isCase' in kept)
  })

  test('keeps reliable geometry when the paper is unreadable, even on a group photo', () => {
    const labelTraits = {
      bottleShape: 'swingTop',
      closure: 'swing',
      unreadableLabel: true,
      bodyWidth: 31,
      shoulderStart: 38,
      shoulderEnd: 57,
      embossed: true,
      paper: 'shadow',
    }
    const photo = { name: 'Pils', beverageType: 'beer', labelTraits }
    const single = parseScanResponse(JSON.stringify(photo))
    expect(single.labelTraits).toMatchObject({ ...labelTraits, paper: '#f5efdf' })
    const group = parseDetectionResponse(
      JSON.stringify({
        bottles: [
          { ...photo, box_2d: [0, 0, 800, 200] },
          { ...photo, box_2d: [0, 300, 800, 500], labelTraits: { unreadableLabel: true } },
        ],
      }),
    )
    expect(group[0].label.labelTraits).toEqual(single.labelTraits)
    expect(group[1].label.labelTraits).toBeUndefined()
  })

  test('drops only implausible measurements and keeps legible artwork', () => {
    const labelTraits = {
      ...traits,
      bottleShape: 'taperedRose',
      directPrint: false,
      labelTop: 79,
      labelHeight: 40,
      labelWidth: 48,
      shoulderStart: 34,
      shoulderEnd: 30,
      bodyWidth: 20,
      neckWidth: 23,
      capsuleHeight: 4.8,
      embossed: 'maybe',
    }
    const result = parseScanResponse(JSON.stringify({ name: 'Rosé', labelTraits }))
    expect(result.labelTraits).toMatchObject({
      bottleShape: 'taperedRose',
      directPrint: false,
      labelWidth: 48,
      bodyWidth: 20,
      paper: '#f3ead6',
    })
    for (const key of [
      'labelTop',
      'labelHeight',
      'shoulderStart',
      'shoulderEnd',
      'neckWidth',
      'capsuleHeight',
      'embossed',
    ]) {
      expect(result.labelTraits).not.toHaveProperty(key)
    }
  })

  test('keeps printed colours and a reliable outline when the smaller motifs are missing', () => {
    const photo = { name: 'Clos', labelTraits: { paper: '#18191A', ink: '#E8DACB', shape: 'oval' } }
    const result = parseScanResponse(JSON.stringify(photo))
    expect(result.labelTraits).toMatchObject({
      paper: '#18191a',
      ink: '#e8dacb',
      shape: 'oval',
      emblem: 'none',
      frame: false,
    })
    expect(result.labelTraits).not.toHaveProperty('bottleShape')
  })

  // A label described wrong must not cost the scan: the wine stays, drawn with
  // the look its region picks.
  test('drops label traits it cannot read and keeps the rest of the scan', () => {
    const parsed = parseScanResponse(
      JSON.stringify({
        name: 'Talbot',
        beverageType: 'wine',
        labelTraits: { ...traits, typeface: 'comic-sans' },
      }),
    )
    expect(parsed.name).toBe('Talbot')
    expect(parsed).not.toHaveProperty('labelTraits')
    expect(
      parseScanResponse('{"name":"Talbot","beverageType":"wine","labelTraits":null}'),
    ).not.toHaveProperty('labelTraits')
  })
})

describe('parseEnrichResponse', () => {
  test('accepts null grapeVarieties instead of throwing away the whole enrichment', () => {
    const parsed = parseEnrichResponse(
      JSON.stringify({
        estimatedPrice: 48,
        drinkFrom: 2025,
        drinkUntil: 2035,
        grapeVarieties: null,
        region: 'Bordeaux',
      }),
    )
    expect(parsed.estimatedPrice).toBe(48)
    expect(parsed.drinkFrom).toBe(2025)
    expect(parsed.drinkUntil).toBe(2035)
    expect(parsed.grapeVarieties).toBeUndefined()
    expect(parsed.region).toBe('Bordeaux')
  })

  test('extracts a JSON object wrapped in prose, fences, trailing commas or extra braces', () => {
    const raw = `Voici le résultat :\n\`\`\`json\n{\n  "estimatedPrice": 35,\n  "region": "Bourgogne",\n}\n\`\`\`\nNote: {source: web}`
    expect(extractJsonObject(raw)).toContain('"estimatedPrice": 35')
    const parsed = parseEnrichResponse(raw)
    expect(parsed.estimatedPrice).toBe(35)
    expect(parsed.region).toBe('Bourgogne')
  })
})

describe('parseDetectionResponse', () => {
  test('reads each bottle with its box, and drops one without a usable box', () => {
    const bottles = parseDetectionResponse(
      JSON.stringify({
        bottles: [
          {
            box_2d: [100, 0, 900, 200],
            recognized: true,
            name: 'Madiran',
            beverageType: 'wine',
            color: 'red',
          },
          { box_2d: [100, 300, 900, 300], recognized: true, name: 'Flat', beverageType: 'wine' },
          { recognized: true, name: 'No box', beverageType: 'wine' },
          { box_2d: [100, 500, 900, 700], recognized: false, name: '', beverageType: 'wine' },
        ],
      }),
    )

    expect(bottles.map((bottle) => bottle.label.name)).toEqual(['Madiran', ''])
    expect(bottles[0].box).toEqual({ x: 0, y: 0.1, width: 0.2, height: 0.8 })
  })
})

describe('parseMarketPrice', () => {
  const answer = (...prices: number[]) =>
    `* Au Bec Fin : 29,95 €\n* Nicolas : 32 €\n\n\`\`\`json\n${JSON.stringify({ prices })}\n\`\`\``

  test('takes the median of the offers, whatever the order they were read in', () => {
    expect(parseMarketPrice(answer(77, 29.95, 32))).toBe(32 as never)
    expect(parseMarketPrice(answer(40, 30, 100, 20))).toBe(35 as never)
    expect(parseMarketPrice(answer(29.9))).toBe(29.9 as never)
  })

  test('sets a zero aside', () => {
    expect(parseMarketPrice(answer(0, 30))).toBe(30 as never)
  })

  test('answers nothing when no offer was found', () => {
    expect(parseMarketPrice(answer())).toBeUndefined()
    expect(parseMarketPrice(answer(0))).toBeUndefined()
  })

  test('refuses an answer without its closing list', () => {
    expect(() => parseMarketPrice('* Nicolas : 32 €')).toThrow()
  })
})
