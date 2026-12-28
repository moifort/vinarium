import type { Brand } from 'ts-brand'
import type { BeverageSubtype, BeverageType, LabelTraits, WineColor } from '~/domain/beverage/types'
import type { Language } from '~/domain/shared/language'
import type { UserId } from '~/domain/shared/types'

export type ImageHash = Brand<string, 'ImageHash'>

// What the caller types about a bottle: on its own, enough for the AI to name
// it without a photo ("Grange des Pères 2016 rouge"); alongside a photo, what
// the label does not show ("bought 45 € at the estate, magnum").
export type BottleDescription = Brand<string, 'BottleDescription'>

// The language the AI writes its free-text values in. Driven by the caller's
// `Accept-Language`, it also partitions the scan cache: the same label scanned
// in two languages yields two entries (see infrastructure/repository).
export type ScanLanguage = Language

export type ScanResult = {
  // Whether the image was a recognizable beverage label. False signals the
  // client to show the "no result" screen rather than an empty review form.
  recognized: boolean
  name: string
  beverageType: BeverageType
  color?: WineColor
  subtype?: BeverageSubtype
  alcoholContent?: number
  domain?: string
  vintage?: number
  appellation?: string
  cuvee?: string
  region?: string
  country?: string
  grapeVarieties?: string[]
  classification?: string
  drinkFrom?: number
  drinkUntil?: number
  estimatedPrice?: number
  // What the label looks like, read off the photo; absent for a typed
  // description, and on results cached before the scan read it.
  labelTraits?: LabelTraits
  // The photo shows a wine case holding one wine, rather than a bottle.
  isCase?: true
  // How many bottles that case holds; absent when neither printed nor countable.
  caseSize?: number
}

export type EnrichResult = {
  subtype?: BeverageSubtype
  domain?: string
  cuvee?: string
  alcoholContent?: number
  estimatedPrice?: number
  drinkFrom?: number
  drinkUntil?: number
  grapeVarieties?: string[]
  region?: string
  country?: string
  classification?: string
  appellation?: string
}

export type EnrichBeverageInput = {
  name: string
  beverageType: BeverageType
  color?: WineColor
  subtype?: BeverageSubtype
  domain?: string
  cuvee?: string
  vintage?: number
  appellation?: string
  region?: string
  country?: string
  classification?: string
  alcoholContent?: number
  grapeVarieties?: string[]
  description?: BottleDescription
}

export type CachedScanResult = {
  imageHash: ImageHash
  language: ScanLanguage
  result: ScanResult
  cachedAt: Date
  /** The label was read alone: the web was never asked about this bottle. */
  awaitsWeb?: boolean
}

export type CachedEnrichment = {
  key: ImageHash
  language: ScanLanguage
  result: EnrichResult
  cachedAt: Date
}

// Where a bottle stands on a multi-bottle photo, as fractions of the image the
// app sent (0 to 1 from the top-left corner), so the app can cut its label out.
export type BottleBox = { x: number; y: number; width: number; height: number }

// One bottle read off a photo of several. An unreadable label stays in the list
// with `recognized: false`, so the reader can name it from its crop.
export type DetectedBottle = { label: ScanResult; box: BottleBox }

// The bottles of one photo that are the same wine, gathered on one line of the
// checklist: a case of six is one wine with `count` 6. `inCellar` counts the
// reader's bottles of that wine already standing in a cellar. Wine cases have a
// line of their own, apart from the loose bottles of the same wine: `cases` says
// how many, `count` the bottles they hold together, one per case when the label
// carries no `caseSize`.
export type DetectedWine = {
  label: ScanResult
  count: number
  cases: number
  boxes: BottleBox[]
  inCellar: number
}

// A wine the reader kept from the checklist, as they left it: the label read
// (maybe corrected), and how many bottles of it to add.
export type KeptWine = { label: ScanResult; count: number }

// How many multi-bottle photos an account sent on one day: the detection costs
// a vision call but spends no scan, so this is its anti-abuse ceiling.
export type DetectionDay = { userId: UserId; day: string; detections: number }
