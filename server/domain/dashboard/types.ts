import type {
  Appellation,
  BeverageId,
  BeverageName,
  BeverageSubtype,
  BeverageType,
  Classification,
  Cuvee,
  LabelFamily,
  LabelTraits,
  Notes,
  Producer,
  WineColor,
} from '~/domain/beverage/types'
import type { CellarId } from '~/domain/cellar/types'
import type { JournalEventView } from '~/domain/journal/types'
import type { Country, Eur, Region, UserId, Year } from '~/domain/shared/types'

export type DashboardProjection = {
  userId: UserId
  scopeKey: string
  year: number
  builtAt: Date
  // The payload's shape: a projection packed before a field was added to the
  // view is rebuilt rather than served without it.
  shape?: number
  payload: string
}

export type DashboardStamp = {
  scopeKey: string
  changedAt: Date
}

export type VintageCount = { year: Year; count: number }

export type SubtypeCount = { subtype: BeverageSubtype; count: number }

export type CellarStatistics = {
  cellarId: CellarId
  // Slots taken in a grid, every bottle in an open cellar.
  occupied: number
  // The bottles standing in a grid without a slot: the cases set down whole.
  besideSlots: number
  red: number
  white: number
  rose: number
  sparkling: number
  unclassified: number
  spirits: number
  beers: number
  others: number
  // The known kinds of these spirits and beers; a bottle whose kind is unknown or
  // « other » is only in the count above.
  spiritTypes: SubtypeCount[]
  beerTypes: SubtypeCount[]
  vintages: VintageCount[]
  // When its newest bottle joined the collection: a move keeps that date. Absent
  // from an empty cellar.
  lastAddedAt?: Date
}

export type RebuyWine = {
  id: BeverageId
  name: BeverageName
  producer?: Producer
  color?: WineColor
  subtype?: BeverageSubtype
  appellation?: Appellation
  cuvee?: Cuvee
  vintage?: Year
  labelFamily: LabelFamily
  labelTraits?: LabelTraits
  rating?: number
  isFavorite: boolean
  estimatedPrice?: Eur
}

export type RebuyOffer = {
  merchant: string
  url: string
  euroCents: number
  checkedAt: Date
}

// Public merchant catalog snapshot cached per normalized producer in Firestore
// so RebuyOffers survives Cloud Run scale-to-zero without repeating external
// HTTP calls. Contains only public retail listings, never user or bottle IDs.
export type MerchantCatalogListing = {
  producer: string
  vintage: string
  color: string
  region: string
  cuvee: string
  euroCents: number
  url: string
}

export type MerchantCatalogRecord = {
  key: string
  products: MerchantCatalogListing[]
  checkedAt: Date
  expiresAt: Date
}

export type DashboardView = {
  rebuy: RebuyWine[]
  cellarStatistics: CellarStatistics[]
  bottleCount: number
  capacity: number
  totalValue: number
  readyToDrink: ReadyToDrinkWine[]
  // How many bottles are ready and how many wines are favorites in all, the
  // shortlists above being capped.
  readyToDrinkCount: number
  favoriteCount: number
  favorites: DashboardShelfWine[]
  recentTastings: DashboardShelfWine[]
  lastBottle?: LastBottle
  lastExit?: JournalEventView
  history: JournalEventView[]
}

export type DashboardShelfWine = {
  id: BeverageId
  name: BeverageName
  beverageType: BeverageType
  subtype?: BeverageSubtype
  producer?: Producer
  color?: WineColor
  vintage?: Year
  appellation?: Appellation
  // Where the wine comes from, as the wine sheet shows it: the app picks the
  // same landscape on the home and on the sheet.
  region?: Region
  country?: Country
  classification?: Classification
  labelFamily: LabelFamily
  labelTraits?: LabelTraits
  estimatedPrice?: Eur
  isFavorite: boolean
  tastingDate?: Date
  rating?: number
  // Where the wine stands when it is in the household's cellars: its own bottle,
  // else one identical to it. Absent once every such bottle is gone.
  cellarId?: CellarId
  position?: string
  hasSlot?: boolean
  drinkUntil?: Year
  // How many identical bottles the household's cellars hold (see sameWineKey).
  stock: number
}

export type ReadyToDrinkWine = {
  id: BeverageId
  name: BeverageName
  beverageType: BeverageType
  subtype?: BeverageSubtype
  producer?: Producer
  color?: WineColor
  vintage?: Year
  appellation?: Appellation
  // Where the wine comes from, as the wine sheet shows it: the app picks the
  // same landscape on the home and on the sheet.
  region?: Region
  country?: Country
  classification?: Classification
  labelFamily: LabelFamily
  labelTraits?: LabelTraits
  notes?: Notes
  // Whether the viewer flagged this wine as a favorite.
  isFavorite: boolean
  cellarId: CellarId
  position: string
  // False in an open cellar: the bottle is found by its cellar, not by `position`.
  hasSlot: boolean
  urgent: boolean
  drinkFrom?: Year
  drinkUntil?: Year
  estimatedPrice?: Eur
  // How many identical bottles the household's cellars hold (see sameWineKey).
  stock: number
}

export type LastBottle = {
  wine: {
    id: BeverageId
    name: BeverageName
    beverageType: BeverageType
    color?: WineColor
    vintage?: Year
  }
  cellarId: CellarId
  position: string
  // False in an open cellar: the bottle is found by its cellar, not by `position`.
  hasSlot: boolean
  date: Date
}
