import type { Brand } from 'ts-brand'
import type { BeverageSubtype, BeverageType, LabelTraits, WineColor } from '~/domain/beverage/types'
import type { Language } from '~/domain/shared/language'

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
}

export type CachedEnrichment = {
  key: ImageHash
  language: ScanLanguage
  result: EnrichResult
  cachedAt: Date
}
