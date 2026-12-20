import { groupBy, range, sortBy } from 'lodash-es'
import { sameWineKey } from '~/domain/beverage/business-rules'
import type {
  CellarBottle,
  CellarCol,
  CellarCuvee,
  CellarId,
  CellarRow,
  PlacedBottleWithWine,
} from '~/domain/cellar/types'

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

// The first empty slot of a grid, reading row by row from the top left.
export const firstFreeSlot = (
  bottles: Pick<CellarBottle, 'row' | 'col'>[],
  rows: number,
  cols: number,
): { row: number; col: number } | undefined => {
  const occupied = new Set(bottles.map(({ row, col }) => `${row},${col}`))
  return range(rows)
    .flatMap((row) => range(cols).map((col) => ({ row, col })))
    .find(({ row, col }) => !occupied.has(`${row},${col}`))
}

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
      const slots = ordered.map(({ beverageId, cellarId, row, col, rowLabel, colLabel }) => ({
        beverageId,
        cellarId,
        row,
        col,
        rowLabel,
        colLabel,
      }))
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

// Whether a cuvée answers a search typed on the cave screen: every word must be
// found in its name, producer, appellation, region, vintage or one of its cellars'
// names. Case, accents and spacing are ignored.
export const cuveeMatches = (
  cuvee: CellarCuvee,
  search: string,
  cellarNames: ReadonlyMap<CellarId, string>,
) => {
  const fold = (text: string) =>
    text
      .normalize('NFD')
      .replace(/\p{Diacritic}/gu, '')
      .toLowerCase()
  const words = fold(search).split(/\s+/).filter(Boolean)
  if (words.length === 0) return true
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
