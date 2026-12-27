import type { Brand } from 'ts-brand'
import type { Beverage, BeverageId } from '~/domain/beverage/types'
import type { Eur, PersonName, UserId } from '~/domain/shared/types'
import type { TastingNote } from '~/domain/tasting/types'

export type CellarRows = Brand<number, 'CellarRows'>
export type CellarCols = Brand<number, 'CellarCols'>
export type CellarZones = Brand<number, 'CellarZones'>
export type CellarRow = Brand<number, 'CellarRow'>
export type CellarCol = Brand<number, 'CellarCol'>
export type CellarRowLabel = Brand<string, 'CellarRowLabel'>
export type CellarColLabel = Brand<number, 'CellarColLabel'>
export type CellarId = Brand<string, 'CellarId'>
export type CellarName = Brand<string, 'CellarName'>

// `cellarId` names the grid the bottle stands in. Absent (every bottle placed
// before there could be several cellars), or naming a cellar the viewer's
// household does not hold (the owner joined or left a household since), it means
// the household's primary cellar: see `effectiveCellarId`.
export type CellarBottle = {
  userId: UserId
  beverageId: BeverageId
  cellarId?: CellarId
  row: CellarRow
  col: CellarCol
  // Placed in an open cellar, or left in its case on the floor of a grid one: `row`
  // and `col` only rank the bottle among the others
  // there, they are never shown. The mark follows the bottle rather than the cellar,
  // so one that falls back to the primary cellar is not read as standing in A1.
  slotless?: true
  createdAt: Date
  updatedAt: Date
}

export type CellarBottleView = CellarBottle & {
  rowLabel: CellarRowLabel
  colLabel: CellarColLabel
  hasSlot: boolean
}

// A beverage paired with its owner — enough to read its bottle at the exact
// `${userId}_${id}` slot, no household scan (a bottle always sits at its owner's).
export type OwnedBeverage = { id: BeverageId; userId: UserId }

// Who a shared-cellar bottle belongs to. In a solo cellar every bottle is the
// viewer's own; in a household, bottles carry the owner's name for a badge.
export type CellarBottleOwner = {
  userId: UserId
  displayName?: PersonName
  isMine: boolean
}

// A placed bottle joined with the wine it holds and its owner — what the cave
// screen and the dashboard display side by side.
export type CellarBottleWithWine = CellarBottleView & {
  wine: Beverage
  owner: CellarBottleOwner
}

// A bottle read across the household's cellars, its cellar resolved: past this
// point `cellarId` is neither absent nor stale (see effectiveCellarId).
export type PlacedBottleWithWine = CellarBottleWithWine & { cellarId: CellarId }

// One bottle of a cuvée, located: the slot it stands in, the bottle to open and what
// that very bottle cost, two bottles of one wine being bought at different prices.
export type CuveeSlot = {
  beverageId: BeverageId
  cellarId: CellarId
  row: CellarRow
  col: CellarCol
  rowLabel: CellarRowLabel
  colLabel: CellarColLabel
  hasSlot: boolean
  price?: Eur
}

// The placed bottles of one wine (see sameWineKey), across the household's
// cellars: what the cave screen shows as one card and the wine's page as its stock.
// `wine` is its first bottle in slot order, the one the card opens.
export type CellarCuvee = { key: string; wine: Beverage; slots: CuveeSlot[] }

// The physical dimensions of a cellar grid. `zones` records the cooler's
// temperature zones (1..3), captured at onboarding — stored for later use, not
// yet consumed by the grid.
export type CellarConfig = { rows: CellarRows; cols: CellarCols; zones: CellarZones }

// How a cellar stores its bottles: a grid of slots, or open, a cupboard where the
// bottles stand without any slot.
export type CellarLayout = 'grid' | 'open'

// What a new cellar is made of: a grid has dimensions, an open cellar has none.
export type NewCellarStorage = ({ layout: 'grid' } & CellarConfig) | { layout: 'open' }

// A cellar as stored. Every household (or solo account) has a primary cellar,
// keyed by its scope (`hh_<householdId>` or `usr_<userId>`), sized at onboarding
// and falling back to DEFAULT_CELLAR_SIZE until then — the document predates
// multiple cellars, so it may carry neither a name nor a scope. Every further
// cellar has a random id and records the scope it belongs to. `layout` is absent on
// a grid. An open cellar still carries dimensions, OPEN_CELLAR_SIZE, for the apps
// released before it existed.
export type StoredCellar = CellarConfig & {
  layout?: CellarLayout
  scopeKey?: string
  name?: CellarName
  createdAt?: Date
}

// A cellar as the household sees it. An unnamed primary cellar is named by the
// app, in the reader's language.
export type Cellar = CellarConfig & {
  id: CellarId
  layout: CellarLayout
  name?: CellarName
  isPrimary: boolean
  isConfigured: boolean
}

// Premium buys more cellars, not unlimited ones: every cellar costs a read on
// each placement, so their number stays bounded.
export const MAX_CELLARS = 10

export const DEFAULT_CELLAR_SIZE = { rows: 6, cols: 8, zones: 1 } as const

// Read model for the cellar screens (CellarOverview, CellarCuvees, CellarGrid):
// gzipped snapshot of the household's cellars, placed bottles with their wines,
// and the viewer's tasting notes for those bottles, validated against a scope stamp.
export type CellarProjection = {
  userId: UserId
  scopeKey: string
  builtAt: Date
  shape?: number
  payload: string
}

export type CellarStamp = {
  scopeKey: string
  changedAt: Date
}

export type CellarViewSnapshot = {
  cellars: Cellar[]
  bottles: PlacedBottleWithWine[]
  tastings: TastingNote[]
}
