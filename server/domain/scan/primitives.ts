import { sortBy } from 'lodash-es'
import { make } from 'ts-brand'
import { z } from 'zod'
import { retainedSubtype } from '~/domain/beverage/business-rules'
import { pureColor, subtypeFromLegacy } from '~/domain/beverage/legacy-mapping'
import { BEVERAGE_SUBTYPE_VALUES, LabelTraits } from '~/domain/beverage/primitives'
import { boxFromGrid, MAX_CASE_SIZE, titleSlantFrom } from '~/domain/scan/business-rules'
import type {
  BottleDescription as BottleDescriptionType,
  DetectedBottle,
  EnrichResult,
  ImageHash as ImageHashType,
  ScanResult,
} from '~/domain/scan/types'
import { languageFrom } from '~/domain/shared/language'
import { Eur } from '~/domain/shared/primitives'

export const ImageHash = (value: unknown) => {
  const v = z
    .string()
    .regex(/^[0-9a-f]{64}$/)
    .parse(value)
  return make<ImageHashType>()(v)
}

// Long enough for a name, a vintage and a few words of context; short enough
// that it stays a description and not a document pasted into the prompt.
export const MAX_BOTTLE_DESCRIPTION_LENGTH = 300

export const BottleDescription = (value: unknown) => {
  const v = z.string().trim().min(1).max(MAX_BOTTLE_DESCRIPTION_LENGTH).parse(value)
  return make<BottleDescriptionType>()(v)
}

// The scan's output language is the app's shared language, resolved from
// `Accept-Language` the same way everywhere.
export const scanLanguageFrom = languageFrom

const nullToUndefined = <T>(schema: z.ZodNullable<z.ZodType<T>>) =>
  schema.transform((v) => v ?? undefined)

// A hallucinated out-of-enum subtype must degrade to "no subtype", never fail
// the whole parse (the rest of the scan is still valuable).
const lenientSubtype = z
  .enum(BEVERAGE_SUBTYPE_VALUES)
  .nullish()
  .catch(undefined)
  .transform((v) => v ?? undefined)

// A blurred label can accompany an excellent outline. Older clients need a
// complete printable label. New clients replace this neutral paper with the
// regional palette. No visible container detail means no custom artwork.
const neutralPrint = {
  metallic: false,
  typeface: 'garalde',
  capitals: false,
  frame: false,
  band: false,
  emblem: 'none',
  shape: 'portrait',
}
const unreadablePrint = {
  ...neutralPrint,
  paper: '#f5efdf',
  ink: '#372b20',
  accent: undefined,
  cut: undefined,
  bandColor: undefined,
  bandPlace: undefined,
  titleSlant: undefined,
  titleMetallic: undefined,
  unreadableLabel: true,
}
const lenientLabelTraits = z.unknown().transform((v) => {
  if (!v || typeof v !== 'object' || Array.isArray(v)) return undefined
  if (!('unreadableLabel' in v && v.unreadableLabel === true)) {
    try {
      return LabelTraits({ ...neutralPrint, ...v })
    } catch {
      // Retain independently validated container observations below.
    }
  }
  const fallback = LabelTraits({ ...v, ...unreadablePrint })
  const observed = Object.entries(fallback).some(
    ([key, value]) => !Object.hasOwn(unreadablePrint, key) && value !== false,
  )
  return observed ? fallback : undefined
})

// Gemini's structured output marks absent fields as explicit null (the prompt
// instructs it to), so every optional field must accept null and coerce it away.
// The input side still accepts the legacy cache shape (5-value color enum,
// free-text style) and normalizes it to the current model in the transform.
export const ScanResultSchema = z
  .object({
    // Legacy cache entries predate this field; absent means the scan succeeded,
    // so they default to recognized.
    recognized: z.boolean().default(true),
    name: z.string(),
    // Absent on results cached before multi-beverage support: those are all wines.
    beverageType: z.enum(['wine', 'spirit', 'beer', 'sake', 'cider', 'other']).default('wine'),
    color: nullToUndefined(
      z.enum(['red', 'white', 'rosé', 'sparkling', 'sweet']).nullable(),
    ).optional(),
    subtype: lenientSubtype.optional(),
    style: nullToUndefined(z.string().nullable()).optional(),
    alcoholContent: nullToUndefined(z.number().nullable()).optional(),
    domain: nullToUndefined(z.string().nullable()).optional(),
    vintage: nullToUndefined(z.number().int().nullable()).optional(),
    appellation: nullToUndefined(z.string().nullable()).optional(),
    cuvee: nullToUndefined(z.string().nullable()).optional(),
    region: nullToUndefined(z.string().nullable()).optional(),
    country: nullToUndefined(z.string().nullable()).optional(),
    grapeVarieties: nullToUndefined(z.array(z.string()).nullable()).optional(),
    classification: nullToUndefined(z.string().nullable()).optional(),
    drinkFrom: nullToUndefined(z.number().int().nullable()).optional(),
    drinkUntil: nullToUndefined(z.number().int().nullable()).optional(),
    estimatedPrice: nullToUndefined(z.number().nullable()).optional(),
    labelTraits: lenientLabelTraits.optional(),
    isCase: z.boolean().nullish().catch(undefined),
    // A number out of range is a number not read: the reader is asked for it.
    caseSize: z.number().int().min(1).max(MAX_CASE_SIZE).nullish().catch(undefined),
  })
  .transform(({ style, labelTraits, isCase, caseSize, ...raw }) => ({
    ...raw,
    ...(labelTraits ? { labelTraits } : {}),
    ...(isCase ? { isCase: true as const, ...(caseSize ? { caseSize } : {}) } : {}),
    color: pureColor(raw.color),
    // retainedSubtype also guards against a model answer incoherent with the
    // beverage type (a 'junmai' beer) — better no subtype than a nonsensical one.
    subtype: retainedSubtype(
      raw.beverageType,
      raw.subtype ?? subtypeFromLegacy({ style, color: raw.color }),
    ),
  }))

const lenientInt = z
  .number()
  .nullable()
  .transform((v) => (v === null ? undefined : Math.round(v)))

export const EnrichSchema = z.object({
  subtype: lenientSubtype.optional(),
  domain: nullToUndefined(z.string().nullable()).optional(),
  cuvee: nullToUndefined(z.string().nullable()).optional(),
  alcoholContent: nullToUndefined(z.number().nullable()).optional(),
  estimatedPrice: nullToUndefined(z.number().nullable()).optional(),
  drinkFrom: lenientInt.optional(),
  drinkUntil: lenientInt.optional(),
  grapeVarieties: nullToUndefined(z.array(z.string()).nullable()).optional(),
  region: nullToUndefined(z.string().nullable()).optional(),
  country: nullToUndefined(z.string().nullable()).optional(),
  classification: nullToUndefined(z.string().nullable()).optional(),
  appellation: nullToUndefined(z.string().nullable()).optional(),
})

// Pulls the first balanced JSON object out of a model reply that may carry
// markdown fences, commentary or trailing prose (common with grounded search).
export const extractJsonObject = (raw: string): string | null => {
  const start = raw.indexOf('{')
  if (start === -1) return null
  let depth = 0
  let inString = false
  let escaped = false
  for (let i = start; i < raw.length; i++) {
    const ch = raw[i]
    if (inString) {
      if (escaped) {
        escaped = false
      } else if (ch === '\\') {
        escaped = true
      } else if (ch === '"') {
        inString = false
      }
      continue
    }
    if (ch === '"') {
      inString = true
    } else if (ch === '{') {
      depth += 1
    } else if (ch === '}') {
      depth -= 1
      if (depth === 0) return raw.slice(start, i + 1)
    }
  }
  return null
}

const parseJsonObject = (text: string): unknown => {
  try {
    return JSON.parse(text)
  } catch {
    const extracted = extractJsonObject(text)
    if (!extracted) throw new SyntaxError('No JSON object found in model response')
    // Strip trailing commas before } or ] that grounded replies occasionally emit.
    const cleaned = extracted.replace(/,\s*([}\]])/g, '$1')
    return JSON.parse(cleaned)
  }
}

const GridLine = z.tuple([z.number(), z.number(), z.number(), z.number()])
const TitleLines = z.object({
  labelTraits: z.object({
    titleLine: GridLine,
    levelLine: GridLine.optional().catch(undefined),
  }),
})

// The two lines the model points at become the slant of the name: the traits kept
// with a wine say how its label looks, not where it stood in the photo.
const withTitleSlant = (reading: unknown, ratio: number | undefined): unknown => {
  const lines = TitleLines.safeParse(reading)
  if (!lines.success || ratio === undefined) return reading
  const { titleLine, levelLine } = lines.data.labelTraits
  const { labelTraits, ...rest } = reading as { labelTraits: object }
  return {
    ...rest,
    labelTraits: { ...labelTraits, titleSlant: titleSlantFrom(titleLine, levelLine, ratio) },
  }
}

export const parseScanResponse = (text: string, ratio?: number): ScanResult => {
  const parsed = parseJsonObject(text)
  return ScanResultSchema.parse(withTitleSlant(parsed, ratio))
}

export const parseEnrichResponse = (text: string): EnrichResult => {
  const parsed = parseJsonObject(text)
  return EnrichSchema.parse(parsed)
}

// The market price is the median of the offers read: one shop far off the others
// does not move it. No offer, no price.
export const parseMarketPrice = (text: string | undefined) => {
  const { prices } = z
    .object({ prices: z.array(z.number().nonnegative()) })
    .parse(parseJsonObject(text ?? ''))
  const offers = sortBy(prices.filter((price) => price > 0))
  const middle = Math.floor(offers.length / 2)
  const upper = offers[middle]
  if (upper === undefined) return undefined
  const lower = offers.length % 2 ? upper : (offers[middle - 1] ?? upper)
  return Eur(Math.round((lower + upper) * 50) / 100)
}

const GridBox = z.tuple([z.number(), z.number(), z.number(), z.number()])

// A multi-bottle reply: one entry per bottle, each the fields of a single label
// plus where the bottle stands. An entry that does not parse is dropped alone,
// and a bottle without a usable box is dropped too: the app could not cut it out.
export const parseDetectionResponse = (text: string, ratio?: number): DetectedBottle[] => {
  const parsed = z.object({ bottles: z.array(z.unknown()) }).parse(parseJsonObject(text))
  return parsed.bottles.flatMap((entry) => {
    const box = GridBox.safeParse((entry as { box_2d?: unknown } | null)?.box_2d)
    const label = ScanResultSchema.safeParse(withTitleSlant(entry, ratio))
    if (!box.success || !label.success) return []
    const bottleBox = boxFromGrid(box.data)
    if (bottleBox.width <= 0 || bottleBox.height <= 0) return []
    return [{ label: label.data, box: bottleBox }]
  })
}
