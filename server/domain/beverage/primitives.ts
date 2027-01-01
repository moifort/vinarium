import { make } from 'ts-brand'
import { z } from 'zod'
import type {
  Appellation as AppellationType,
  BeverageId as BeverageIdType,
  BeverageName as BeverageNameType,
  BeverageSort as BeverageSortType,
  BeverageStatus as BeverageStatusType,
  BeverageSubtype as BeverageSubtypeType,
  BeverageType as BeverageTypeType,
  Celsius as CelsiusType,
  Classification as ClassificationType,
  Cuvee as CuveeType,
  GrapeVariety as GrapeVarietyType,
  HexColor as HexColorType,
  LabelTraits as LabelTraitsType,
  Notes as NotesType,
  Producer as ProducerType,
  SortOrder as SortOrderType,
  WineColor as WineColorType,
} from '~/domain/beverage/types'

export const BeverageId = (value: unknown) => {
  const v = z.string().uuid().parse(value)
  return make<BeverageIdType>()(v)
}

export const randomBeverageId = () => BeverageId(crypto.randomUUID())

export const BeverageName = (value: unknown) => {
  const v = z.string().min(1).parse(value)
  return make<BeverageNameType>()(v)
}

export const Producer = (value: unknown) => {
  const v = z.string().min(1).parse(value)
  return make<ProducerType>()(v)
}

// Kept, not built on each call: a list checks one note per bottle.
const notesSchema = z.string().min(1)

export const Notes = (value: unknown) => {
  const v = notesSchema.parse(value)
  return make<NotesType>()(v)
}

export const Appellation = (value: unknown) => {
  const v = z.string().min(1).parse(value)
  return make<AppellationType>()(v)
}

export const Cuvee = (value: unknown) => {
  const v = z.string().min(1).parse(value)
  return make<CuveeType>()(v)
}

export const Classification = (value: unknown) => {
  const v = z.string().min(1).parse(value)
  return make<ClassificationType>()(v)
}

export const GrapeVariety = (value: unknown) => {
  const v = z.string().min(1).parse(value)
  return make<GrapeVarietyType>()(v)
}

export const Celsius = (value: unknown) => {
  const v = z
    .preprocess((v) => (typeof v === 'string' ? Number(v) : v), z.number().min(-50).max(100))
    .parse(value)
  return make<CelsiusType>()(v)
}

const hexColor = z
  .string()
  .regex(/^#[0-9a-fA-F]{6}$/)
  .transform((hex) => make<HexColorType>()(hex.toLowerCase()))

export const HexColor = (value: unknown) => hexColor.parse(value)

export const LABEL_TYPEFACES = [
  'didone',
  'garalde',
  'script',
  'geometric-sans',
  'humanist-sans',
  'slab',
  'blackletter',
  'hand',
] as const
export const LABEL_EMBLEMS = [
  'castle',
  'crest',
  'keys',
  'grapes',
  'mountains',
  'sun',
  'stars',
  'illustration',
  'none',
] as const
export const LABEL_SHAPES = [
  'portrait',
  'landscape',
  'square',
  'oval',
  'shield',
  'irregular',
] as const

export const LABEL_CUTS = [
  'straight',
  'arched',
  'crenellated',
  'notched',
  'scalloped',
  'torn',
] as const
export const LABEL_BAND_PLACES = ['top', 'middle', 'bottom'] as const
export const MAX_TITLE_SLANT = 30

export const BOTTLE_SHAPES = [
  'bordeaux',
  'burgundy',
  'flute',
  'provence',
  'champagne',
  'round',
  'square',
  'stubby',
  'longneck',
  'clavelin',
  'alsace',
  'mosel',
  'taperedRose',
  'rhone',
  'prestige',
  'port',
  'antique',
  'decanter',
  'bourbon',
  'apothecary',
  'malt',
  'vodka',
  'rum',
  'tequila',
  'faceted',
  'belgian',
  'steinie',
  'swingTop',
  'trappist',
  'largeBeer',
] as const
export const BOTTLE_CLOSURES = [
  'capsule',
  'wax',
  'foil',
  'screw',
  'wood',
  'crown',
  'cage',
  'cork',
  'swing',
  'stopper',
] as const

const readInt = (min: number, max: number) =>
  z.number().int().min(min).max(max).optional().catch(undefined)

export const LabelTraitsSchema = z.object({
  paper: hexColor,
  ink: hexColor,
  accent: hexColor.nullish().transform((v) => v ?? undefined),
  metallic: z.boolean(),
  typeface: z.enum(LABEL_TYPEFACES),
  capitals: z.boolean(),
  frame: z.boolean(),
  band: z.boolean(),
  emblem: z.enum(LABEL_EMBLEMS),
  shape: z.enum(LABEL_SHAPES),
  // Absent on a label read before the scan looked for them: one that cannot be
  // read leaves the rest of the label untouched.
  cut: z.enum(LABEL_CUTS).optional().catch(undefined),
  bandColor: hexColor.optional().catch(undefined),
  bandPlace: z.enum(LABEL_BAND_PLACES).optional().catch(undefined),
  titleSlant: readInt(-MAX_TITLE_SLANT, MAX_TITLE_SLANT),
  titleMetallic: z.boolean().optional().catch(undefined),
  // An unreadable bottle detail must not discard the rest of the scan.
  bottleShape: z.enum(BOTTLE_SHAPES).optional().catch(undefined),
  glassColor: hexColor.optional().catch(undefined),
  liquidColor: hexColor.optional().catch(undefined),
  closure: z.enum(BOTTLE_CLOSURES).optional().catch(undefined),
  closureColor: hexColor.optional().catch(undefined),
  ribbed: z.boolean().optional().catch(undefined),
  thickBase: z.boolean().optional().catch(undefined),
  neckBandColor: hexColor.optional().catch(undefined),
  bodyWidth: readInt(12, 76),
  neckWidth: readInt(3, 24),
  shoulderStart: readInt(10, 49),
  shoulderEnd: readInt(22, 72),
  capsuleHeight: readInt(2, 38),
  labelTop: readInt(10, 87),
  labelHeight: readInt(6, 66),
  labelWidth: readInt(20, 100),
  embossed: z.boolean().optional().catch(undefined),
  directPrint: z.boolean().optional().catch(undefined),
  neckLabel: z.boolean().optional().catch(undefined),
  unreadableLabel: z.boolean().optional().catch(undefined),
})

export const LabelTraits = (value: unknown): LabelTraitsType => {
  const traits = LabelTraitsSchema.parse(value)
  if (
    traits.shoulderStart !== undefined &&
    traits.shoulderEnd !== undefined &&
    traits.shoulderEnd < traits.shoulderStart + 4
  ) {
    delete traits.shoulderStart
    delete traits.shoulderEnd
  }
  if (
    traits.bodyWidth !== undefined &&
    traits.neckWidth !== undefined &&
    traits.neckWidth >= traits.bodyWidth
  ) {
    delete traits.neckWidth
  }
  if (
    traits.labelTop !== undefined &&
    traits.labelHeight !== undefined &&
    traits.labelTop + traits.labelHeight > 99
  ) {
    delete traits.labelTop
    delete traits.labelHeight
  }
  // Never send undefined fields to Firestore.
  for (const key of Object.keys(traits) as (keyof typeof traits)[]) {
    if (traits[key] === undefined) delete traits[key]
  }
  return traits
}

export const WineColor = (value: unknown) =>
  z.enum(['red', 'white', 'rosé']).parse(value) as WineColorType

export const BeverageType = (value: unknown) =>
  z.enum(['wine', 'spirit', 'beer', 'sake', 'cider', 'other']).parse(value) as BeverageTypeType

// Per-type subtype sets — the single source of truth. The Zod enums below and
// SUBTYPES_BY_BEVERAGE (business-rules) both derive from these, and the flat
// aggregate (reused by the scan schema) is their deduplicated union.
export const WINE_SUBTYPES = [
  'sparkling',
  'sweet',
  'late-harvest',
  'vin-jaune',
  'porto',
  'fortified',
  'other',
] as const
export const SPIRIT_SUBTYPES = [
  'rum',
  'whisky',
  'gin',
  'vodka',
  'cognac',
  'armagnac',
  'tequila',
  'liqueur',
  'eau-de-vie',
  'other',
] as const
export const BEER_SUBTYPES = [
  'blonde',
  'blanche',
  'amber',
  'brune',
  'ipa',
  'stout',
  'pils',
  'triple',
  'other',
] as const
export const SAKE_SUBTYPES = [
  'junmai',
  'ginjo',
  'daiginjo',
  'honjozo',
  'nigori',
  'sparkling',
  'other',
] as const
export const CIDER_SUBTYPES = ['brut', 'doux', 'demi-sec', 'poire', 'other'] as const
export const OTHER_SUBTYPES = ['other'] as const

export const WineSubtype = (value: unknown) => z.enum(WINE_SUBTYPES).parse(value)
export const SpiritSubtype = (value: unknown) => z.enum(SPIRIT_SUBTYPES).parse(value)
export const BeerSubtype = (value: unknown) => z.enum(BEER_SUBTYPES).parse(value)
export const SakeSubtype = (value: unknown) => z.enum(SAKE_SUBTYPES).parse(value)
export const CiderSubtype = (value: unknown) => z.enum(CIDER_SUBTYPES).parse(value)

// Flat aggregate of every subtype (deduplicated) — the scan schema reuses it.
export const BEVERAGE_SUBTYPE_VALUES = [
  ...WINE_SUBTYPES,
  ...SPIRIT_SUBTYPES,
  ...BEER_SUBTYPES,
  ...SAKE_SUBTYPES,
  ...CIDER_SUBTYPES,
].filter((value, index, all) => all.indexOf(value) === index) as [
  BeverageSubtypeType,
  ...BeverageSubtypeType[],
]

export const BeverageSubtype = (value: unknown) =>
  z.enum(BEVERAGE_SUBTYPE_VALUES).parse(value) as BeverageSubtypeType

export const BeverageSort = (value: unknown) =>
  z
    .enum(['createdAt', 'updatedAt', 'vintage', 'region', 'color', 'price', 'rating'])
    .parse(value) as BeverageSortType

export const SortOrder = (value: unknown) => z.enum(['asc', 'desc']).parse(value) as SortOrderType

export const BeverageStatus = (value: unknown) =>
  z.enum(['in-cellar', 'consumed', 'gifted', 'recommended']).parse(value) as BeverageStatusType
