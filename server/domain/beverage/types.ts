import type { Brand } from 'ts-brand'
import type { Cellar, CellarBottle } from '~/domain/cellar/types'
import type { Comment } from '~/domain/comment/types'
import type { Gift } from '~/domain/gift/types'
import type { Recommendation } from '~/domain/recommendation/types'
import type {
  Country,
  Eur,
  Latitude,
  Longitude,
  Percentage,
  PlaceName,
  Region,
  UserId,
  Year,
} from '~/domain/shared/types'
import type { TastingNote } from '~/domain/tasting/types'

// What an update may erase. The names are the ones the API speaks, flat, because
// that is how the caller designates a field it wants emptied — the nesting of the
// stored document is the domain's business, not the caller's.
export type ErasableField =
  | 'alcoholContent'
  | 'producer'
  | 'region'
  | 'country'
  | 'subtype'
  | 'purchasePrice'
  | 'purchaseDate'
  | 'latitude'
  | 'longitude'
  | 'placeName'
  | 'color'
  | 'vintage'
  | 'appellation'
  | 'cuvee'
  | 'classification'
  | 'grapeVarieties'
  | 'servingTemperature'
  | 'drinkFrom'
  | 'drinkUntil'

export type BeverageId = Brand<string, 'BeverageId'>
export type BeverageName = Brand<string, 'BeverageName'>
export type Producer = Brand<string, 'Producer'>
export type Notes = Brand<string, 'Notes'>
// Beverage-scoped branded values.
export type Appellation = Brand<string, 'Appellation'>
// The specific bottling a producer names on the label, told apart from the
// estate and from the appellation: a "Domaine Leflaive, Puligny-Montrachet
// 1er Cru Les Pucelles" is the cuvee "Les Pucelles".
export type Cuvee = Brand<string, 'Cuvee'>
export type Classification = Brand<string, 'Classification'>
export type GrapeVariety = Brand<string, 'GrapeVariety'>
export type Celsius = Brand<number, 'Celsius'>
export type WineColor = 'red' | 'white' | 'rosé'

// The discriminant of the beverage union.
export type BeverageType = 'wine' | 'spirit' | 'beer' | 'sake' | 'cider' | 'other'

// Type-scoped subtypes: a structured refinement of a beverageType. Each type
// owns its own set (an IPA can only sit on a beer). 'sparkling' is shared by
// wine and sake (saké pétillant); 'other' is the escape hatch everywhere.
export type WineSubtype =
  'sparkling' | 'sweet' | 'late-harvest' | 'vin-jaune' | 'porto' | 'fortified' | 'other'
export type SpiritSubtype =
  | 'rum'
  | 'whisky'
  | 'gin'
  | 'vodka'
  | 'cognac'
  | 'armagnac'
  | 'tequila'
  | 'liqueur'
  | 'eau-de-vie'
  | 'other'
export type BeerSubtype =
  'blonde' | 'blanche' | 'amber' | 'brune' | 'ipa' | 'stout' | 'pils' | 'triple' | 'other'
export type SakeSubtype =
  'junmai' | 'ginjo' | 'daiginjo' | 'honjozo' | 'nigori' | 'sparkling' | 'other'
export type CiderSubtype = 'brut' | 'doux' | 'demi-sec' | 'poire' | 'other'
export type OtherSubtype = 'other'
// The aggregate union of every subtype — used by the flat GraphQL enum, the Zod
// scan schema and the subtype/type validation table.
export type BeverageSubtype =
  WineSubtype | SpiritSubtype | BeerSubtype | SakeSubtype | CiderSubtype | OtherSubtype

// The family of label a bottle is drawn with on the home screen: the house style
// of the wine's region or kind (a Bordeaux château, a Burgundy domaine, a
// Champagne shield...). Read from what the wine says of itself; the app draws
// the family and varies it per wine.
export type LabelFamily =
  | 'chateau'
  | 'burgundy'
  | 'champagne'
  | 'provence'
  | 'south'
  | 'alsace'
  | 'sweet'
  | 'natural'
  | 'italy'
  | 'spirit'
  | 'loire'
  | 'rhone'
  | 'spain'
  | 'portugal'
  | 'germany'
  | 'new-world'
  | 'sparkling'

// How a drinker sorts a bottle: the style where it says more than the color
// (a champagne is bubbles before it is white), the color for a still wine, the
// type for everything else. Every beverage falls into exactly one.
export type BeverageKind =
  'red' | 'white' | 'rosé' | 'sparkling' | 'sweet' | 'beer' | 'spirit' | 'sake' | 'cider' | 'other'

// The sorts a beverage document answers by itself, and the viewer's own stars,
// which live on their tasting notes.
export type BeverageStoredSort =
  'createdAt' | 'updatedAt' | 'vintage' | 'region' | 'color' | 'price'
export type BeverageSort = BeverageStoredSort | 'rating'
export type SortOrder = 'asc' | 'desc'
export type BeverageStatus = 'in-cellar' | 'consumed' | 'gifted' | 'recommended'
// Which view of the beverage list is shown, and an optional lifecycle filter on it.
export type BeverageListMode = 'all' | 'favorites' | 'gifted' | 'recommended'
export type BeverageStatusFilter = 'all' | 'in-cellar' | 'consumed'

// The years a wine is at its best — either bound may stand alone (a wine to
// drink "from 2028" with no upper bound, or "before 2030" with no lower one).
export type DrinkWindow = { from?: Year; until?: Year }

// Where the bottle was bought. A coordinate pair always travels together; the
// place name may exist without them (a shop typed by hand) and vice-versa.
export type Place = { latitude?: Latitude; longitude?: Longitude; name?: PlaceName }

// What the bottle cost and when it was acquired (a native Date, not a string).
export type Purchase = { price?: Eur; date?: Date }

// Fields that belong to a wine and to no other beverage type.
export type WineDetails = {
  color?: WineColor
  vintage?: Year
  appellation?: Appellation
  cuvee?: Cuvee
  classification?: Classification
  grapeVarieties?: GrapeVariety[]
  drinkWindow?: DrinkWindow
  servingTemperature?: Celsius
}

// What a label looks like, as the scan reads it off the photo: its colours,
// its type, its ornaments. The app draws the bottle with the closest of its
// label looks, so a wine on the shelf resembles the bottle in the cellar.
// Stored raw rather than as a chosen look: a look added to the app later is
// matched against every label already read.
export type HexColor = Brand<string, 'HexColor'>
export type LabelTypeface =
  | 'didone'
  | 'garalde'
  | 'script'
  | 'geometric-sans'
  | 'humanist-sans'
  | 'slab'
  | 'blackletter'
  | 'hand'
export type LabelEmblem =
  'castle' | 'crest' | 'keys' | 'grapes' | 'mountains' | 'sun' | 'stars' | 'illustration' | 'none'
export type LabelShape = 'portrait' | 'landscape' | 'square' | 'oval' | 'shield' | 'irregular'
export type LabelCut = 'straight' | 'arched' | 'crenellated' | 'notched' | 'scalloped' | 'torn'
export type LabelBandPlace = 'top' | 'middle' | 'bottom'
export type BottleShape =
  | 'bordeaux'
  | 'burgundy'
  | 'flute'
  | 'provence'
  | 'champagne'
  | 'round'
  | 'square'
  | 'stubby'
  | 'longneck'
  | 'clavelin'
  | 'alsace'
  | 'mosel'
  | 'taperedRose'
  | 'rhone'
  | 'prestige'
  | 'port'
  | 'antique'
  | 'decanter'
  | 'bourbon'
  | 'apothecary'
  | 'malt'
  | 'vodka'
  | 'rum'
  | 'tequila'
  | 'faceted'
  | 'belgian'
  | 'steinie'
  | 'swingTop'
  | 'trappist'
  | 'largeBeer'
export type BottleClosure =
  'capsule' | 'wax' | 'foil' | 'screw' | 'wood' | 'crown' | 'cage' | 'cork' | 'swing' | 'stopper'
export type LabelTraits = {
  bottleShape?: BottleShape
  glassColor?: HexColor
  liquidColor?: HexColor
  closure?: BottleClosure
  closureColor?: HexColor
  ribbed?: boolean
  thickBase?: boolean
  neckBandColor?: HexColor
  bodyWidth?: number
  neckWidth?: number
  shoulderStart?: number
  shoulderEnd?: number
  capsuleHeight?: number
  labelTop?: number
  labelHeight?: number
  labelWidth?: number
  embossed?: boolean
  directPrint?: boolean
  neckLabel?: boolean
  unreadableLabel?: boolean
  paper: HexColor
  ink: HexColor
  accent?: HexColor
  metallic: boolean
  typeface: LabelTypeface
  capitals: boolean
  frame: boolean
  band: boolean
  emblem: LabelEmblem
  shape: LabelShape
  /** How the top of the paper is cut. */
  cut?: LabelCut
  bandColor?: HexColor
  bandPlace?: LabelBandPlace
  /** Degrees the name climbs to the right, negative when it goes down, 0 when level. */
  titleSlant?: number
  /** The name itself is in gold or silver, whatever the ink of the other lines. */
  titleMetallic?: boolean
}

// Fields shared by every beverage, whatever its type.
type BeverageBase = {
  id: BeverageId
  userId: UserId
  name: BeverageName
  alcoholContent?: Percentage
  producer?: Producer
  region?: Region
  country?: Country
  purchase?: Purchase
  place?: Place
  labelTraits?: LabelTraits
  /**
   * Every term this wine can be found by, written ahead of time so Firestore can
   * search it (see `server/domain/search/tokens.ts`). Optional: a wine written
   * before the index existed simply has none until it is reindexed.
   */
  searchIndex?: string[]
  createdAt: Date
  updatedAt: Date
}

// The discriminated union: the beverageType selects the member, each member
// carries its own type-scoped subtype, and only `wine` carries a details object.
export type BeverageVariant =
  | { beverageType: 'wine'; subtype?: WineSubtype; wine: WineDetails }
  | { beverageType: 'spirit'; subtype?: SpiritSubtype }
  | { beverageType: 'beer'; subtype?: BeerSubtype }
  | { beverageType: 'sake'; subtype?: SakeSubtype }
  | { beverageType: 'cider'; subtype?: CiderSubtype }
  | { beverageType: 'other'; subtype?: OtherSubtype }

export type Beverage = BeverageBase & BeverageVariant

// The write shape accepted by commands: the mutable base fields plus the
// variant-carried subtype and wine details. Identity/timestamps are set by the
// command, and beverageType is passed alongside (add) or merged in (update).
export type BeverageData = {
  alcoholContent?: Percentage
  producer?: Producer
  region?: Region
  country?: Country
  purchase?: Purchase
  place?: Place
  labelTraits?: LabelTraits
  subtype?: BeverageSubtype
  wine?: WineDetails
}

// Read model for the wine list: every wine the viewer may see plus its satellites,
// gzipped, validated against a per-scope stamp. It answers the unpaginated subset
// views (`in-cellar`, `consumed`, `favorites`, `gifted`, `recommended`) that
// WinesScreen opens in parallel, and the pages by kind or by rating.
export type LibraryProjection = {
  userId: UserId
  scopeKey: string
  builtAt: Date
  shape?: number
  payload: string
}

export type LibraryStamp = {
  scopeKey: string
  changedAt: Date
}

export type LibrarySnapshot = {
  beverages: Beverage[]
  cellars: Cellar[]
  placements: CellarBottle[]
  tastings: TastingNote[]
  gifts: Gift[]
  recommendations: Recommendation[]
  comments: Comment[]
}
