import { groupBy, range, sortBy } from 'lodash-es'
import { sameWineKey, wineDetails } from '~/domain/beverage/business-rules'
import type { Beverage } from '~/domain/beverage/types'
import type {
  CellarBottle,
  CellarCol,
  CellarCuvee,
  CellarId,
  CellarRow,
  PlacedBottleWithWine,
} from '~/domain/cellar/types'
import { wordTokens } from '~/domain/search/tokens'
import { withoutAccents } from '~/utils/slug'

// The cellar a bottle actually stands in. A bottle names its cellar, but that
// name only holds within the household that owns the cellar: a bottle placed
// before there could be several cellars names none, and one whose owner has
// since joined or left a household names a cellar the new household does not
// hold. Both stand in the primary cellar — exactly where a bottle followed its
// owner before cellars had names, so nothing moves and nothing is stranded.
export const effectiveCellarId = (
  bottle: CellarBottle,
  cellarIds: ReadonlySet<CellarId>,
  primaryId: CellarId,
): CellarId =>
  bottle.cellarId !== undefined && cellarIds.has(bottle.cellarId) ? bottle.cellarId : primaryId

// The first empty slot of a grid, reading row by row from the top left. A slotless
// bottle takes none.
export const firstFreeSlot = (
  bottles: Pick<CellarBottle, 'row' | 'col' | 'slotless'>[],
  rows: number,
  cols: number,
): { row: number; col: number } | undefined => {
  const occupied = new Set(
    bottles.filter(({ slotless }) => !slotless).map(({ row, col }) => `${row},${col}`),
  )
  return range(rows)
    .flatMap((row) => range(cols).map((col) => ({ row, col })))
    .find(({ row, col }) => !occupied.has(`${row},${col}`))
}

// Where the next bottle of an open cellar ranks: after every other. Two bottles
// placed at the same instant may share a rank, which only leaves their order open.
export const nextRank = (bottles: Pick<CellarBottle, 'row' | 'col'>[]) => ({
  row: 0,
  col: Math.max(-1, ...bottles.map(({ col }) => col)) + 1,
})

export const isOutsideGrid = (
  { rows, cols }: { rows: number; cols: number },
  row: CellarRow,
  col: CellarCol,
) => row >= rows || col >= cols

// The placed bottles grouped by wine, one cuvée per sameWineKey. Cuvées read in
// the order of their name, then their vintage; a cuvée's slots read cellar by
// cellar in the household's order, then row by row.
export const cuveesOf = (
  bottles: PlacedBottleWithWine[],
  cellarOrder: readonly CellarId[],
): CellarCuvee[] => {
  const rank = (id: CellarId) => {
    const index = cellarOrder.indexOf(id)
    return index === -1 ? cellarOrder.length : index
  }
  const cuvees = Object.entries(groupBy(bottles, (bottle) => sameWineKey(bottle.wine))).map(
    ([key, group]): CellarCuvee => {
      const ordered = sortBy(
        group,
        (bottle) => rank(bottle.cellarId),
        ({ row }) => row,
        ({ col }) => col,
      )
      const slots = ordered.map(
        ({ beverageId, cellarId, row, col, rowLabel, colLabel, hasSlot, wine }) => ({
          beverageId,
          cellarId,
          row,
          col,
          rowLabel,
          colLabel,
          hasSlot,
          price: wine.purchase?.price,
        }),
      )
      return { key, wine: ordered[0].wine, slots }
    },
  )
  return sortBy(
    cuvees,
    ({ wine }) => wine.name.toLocaleLowerCase('fr'),
    ({ wine }) => (wine.beverageType === 'wine' ? (wine.wine.vintage ?? 0) : 0),
    ({ key }) => key,
  )
}

// The slot a search names, as read on the cellar: "A1", "a01" and "A 1" are all row A,
// column 1. Undefined when the search is anything else.
const slotNamed = (search: string) => {
  const [, row, col] = search.trim().match(/^([a-z])[\s-]?0*([1-9]\d{0,2})$/i) ?? []
  return row && col ? { rowLabel: row.toUpperCase(), colLabel: Number(col) } : undefined
}

// Whether one of the cuvée's bottles stands in the slot the search names. A slotless
// bottle never does, whatever its rank.
const standsInSlotNamed = (cuvee: CellarCuvee, search: string) => {
  const slot = slotNamed(search)
  return (
    slot !== undefined &&
    cuvee.slots.some(
      ({ rowLabel, colLabel, hasSlot }) =>
        hasSlot && rowLabel === slot.rowLabel && colLabel === slot.colLabel,
    )
  )
}

// Whether a cuvée answers a search typed on the cave screen: every word must be
// found in its name, producer, appellation, region, vintage or one of its cellars'
// names. Case, accents and spacing are ignored. A slot ("A1", "A01") finds the bottle
// standing there.
export const cuveeMatches = (
  cuvee: CellarCuvee,
  search: string,
  cellarNames: ReadonlyMap<CellarId, string>,
) => {
  const fold = (text: string) => withoutAccents(text).toLowerCase()
  const words = fold(search).split(/\s+/).filter(Boolean)
  if (words.length === 0 || standsInSlotNamed(cuvee, search)) return true
  const { wine } = cuvee
  const details = wine.beverageType === 'wine' ? wine.wine : undefined
  const haystack = fold(
    [
      wine.name,
      wine.producer,
      details?.appellation,
      details?.cuvee,
      wine.region,
      details?.vintage?.toString(),
      ...new Set(cuvee.slots.map(({ cellarId }) => cellarNames.get(cellarId))),
    ]
      .filter(Boolean)
      .join(' '),
  )
  return words.every((word) => haystack.includes(word))
}

// Common wine-label words that appear across dozens of bottles in a cellar and
// make poor search anchors when a more distinctive word is available.
const GENERIC_WINE_WORDS = new Set([
  'chateau',
  'domaine',
  'clo',
  'cuvee',
  'maison',
  'cave',
  'vignoble',
  'vin',
  'grand',
  'cru',
  'reserve',
  'premier',
  'saint',
  'sainte',
  'cote',
  'haut',
  'petit',
  'vieux',
  'vieille',
  'blanc',
  'rouge',
  'rose',
])

// The most selective `searchIndex` token guaranteed to be shared by every
// indexed beverage with the same `sameWineKey`. Prefers the longest distinctive
// word from the name or producer, falling back to any word, the vintage, or
// the beverage type.
export const cuveeSearchTerm = (beverage: Beverage): string => {
  const words = [...wordTokens(beverage.name), ...wordTokens(beverage.producer)]
  const pool = words.filter((word) => !GENERIC_WINE_WORDS.has(word))
  const longest = (pool.length > 0 ? pool : words).reduce<string | undefined>(
    (best, word) => (best === undefined || word.length > best.length ? word : best),
    undefined,
  )
  if (longest) return longest
  const vintage = wineDetails(beverage)?.vintage
  if (vintage !== undefined) return String(vintage)
  return `type:${beverage.beverageType}`
}
