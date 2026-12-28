import {
  Appellation,
  Classification,
  Cuvee,
  GrapeVariety,
  MAX_TITLE_SLANT,
  Producer,
} from '~/domain/beverage/primitives'
import type { Beverage, BeverageData } from '~/domain/beverage/types'
import type { BottleBox, DetectedBottle, DetectedWine, ScanResult } from '~/domain/scan/types'
import { Country, Eur, Percentage, Region, Year } from '~/domain/shared/primitives'

/** Most bottles one photo is read for: a full case and its neighbours. */
export const MAX_BOTTLES_PER_PHOTO = 24

/** Most multi-bottle photos one account sends in a day. Detection spends no
 *  scan of the allowance, so this ceiling is what bounds its vision calls. */
export const MAX_DETECTIONS_PER_DAY = 20

/** Most bottles added from one photo, all wines together: five cases of twelve. */
export const MAX_BOTTLES_PER_ADD = 60

/** Most bottles one case is read for: past it, the number was misread. */
export const MAX_CASE_SIZE = 24

const normalized = (value?: string | number): string =>
  value === undefined
    ? ''
    : String(value)
        .normalize('NFKD')
        .replace(/[\u0300-\u036f]/g, '')
        .toLocaleLowerCase('fr')
        .replace(/[^a-z0-9]+/g, ' ')
        .trim()

/** What makes two labels the same wine: the same name, producer, vintage and
 *  colour. Two vintages of one cuvée are two wines; a case is one. */
export const sameWineKey = (label: ScanResult): string =>
  [label.beverageType, label.name, label.domain, label.vintage, label.color]
    .map(normalized)
    .join('|')

/** The bottles of a photo gathered into wines, in the order they were read. A case
 *  is never gathered with loose bottles, nor with a case of another size.
 *  Every unreadable label stays a line of its own, after the readable ones: it
 *  has nothing to be matched on, and the reader names each one apart. */
export const gatheredWines = (bottles: DetectedBottle[]): Omit<DetectedWine, 'inCellar'>[] => {
  const readable = new Map<string, { label: ScanResult; boxes: BottleBox[] }>()
  const unreadable: { label: ScanResult; boxes: BottleBox[] }[] = []
  for (const { label, box } of bottles) {
    if (!label.recognized || label.name.trim() === '') {
      unreadable.push({ label, boxes: [box] })
      continue
    }
    const key = [sameWineKey(label), label.isCase, label.caseSize].join('|')
    const wine = readable.get(key)
    if (wine) wine.boxes.push(box)
    else readable.set(key, { label, boxes: [box] })
  }
  return [...readable.values(), ...unreadable].map(({ label, boxes }) => ({
    label,
    boxes,
    count: boxes.length * (label.caseSize ?? 1),
    cases: label.isCase ? boxes.length : 0,
  }))
}

/** How many of the reader's bottles of this wine already stand in a cellar.
 *  One beverage is one bottle; the `incellar` mark is written on its search index. */
export const bottlesInCellar = (label: ScanResult, owned: Beverage[]): number => {
  if (!label.recognized) return 0
  const key = sameWineKey(label)
  return owned.filter(
    (beverage) =>
      beverage.searchIndex?.includes('incellar') === true && sameWineKey(asLabel(beverage)) === key,
  ).length
}

const asLabel = (beverage: Beverage): ScanResult => ({
  recognized: true,
  name: beverage.name,
  beverageType: beverage.beverageType,
  domain: beverage.producer,
  vintage: beverage.beverageType === 'wine' ? beverage.wine.vintage : undefined,
  color: beverage.beverageType === 'wine' ? beverage.wine.color : undefined,
})

/**
 * How much a label's name climbs, in degrees. The model reads an angle badly and a
 * position well: it gives the foot of the first and last letters of the name, as
 * [y, x, y, x] on its 0 to 1000 grid, and those of a line it reads as level, which
 * takes out the tilt of the hand holding the phone. `ratio` is the photo's width over
 * its height, the grid being square on any photo. Under eight degrees the two lines
 * are within the error of the reading: the name is level.
 */
export const titleSlantFrom = (
  title: readonly [number, number, number, number],
  level: readonly [number, number, number, number] | undefined,
  ratio: number,
): number | undefined => {
  const angle = ([y1, x1, y2, x2]: readonly [number, number, number, number]) =>
    x2 - x1 < 20 ? undefined : (Math.atan2(y1 - y2, (x2 - x1) * ratio) * 180) / Math.PI
  const read = angle(title)
  if (read === undefined) return undefined
  const slant = Math.round(read - ((level && angle(level)) ?? 0))
  if (Math.abs(slant) < 8) return 0
  return Math.min(MAX_TITLE_SLANT, Math.max(-MAX_TITLE_SLANT, slant))
}

/**
 * Width over height of a JPEG, read from its frame header. The app draws every photo
 * upright before sending it, so there is no rotation to undo.
 */
export const jpegRatio = (jpeg: Buffer): number | undefined => {
  if (jpeg[0] !== 0xff || jpeg[1] !== 0xd8) return undefined
  let at = 2
  while (at + 9 < jpeg.length && jpeg[at] === 0xff) {
    const marker = jpeg[at + 1] ?? 0
    // Any number of 0xff may come before a marker.
    if (marker === 0xff) {
      at += 1
      continue
    }
    // SOF0 to SOF15 hold the size, but for the three tables sharing their range.
    if (marker >= 0xc0 && marker <= 0xcf && ![0xc4, 0xc8, 0xcc].includes(marker)) {
      const height = jpeg.readUInt16BE(at + 5)
      const width = jpeg.readUInt16BE(at + 7)
      return width > 0 && height > 0 ? width / height : undefined
    }
    at += 2 + jpeg.readUInt16BE(at + 2)
  }
  return undefined
}

/** A box the model drew, in its 0 to 1000 `[ymin, xmin, ymax, xmax]` grid,
 *  turned into fractions of the image, clamped inside it. */
export const boxFromGrid = ([ymin, xmin, ymax, xmax]: [
  number,
  number,
  number,
  number,
]): BottleBox => {
  const clamp = (value: number) => Math.min(1, Math.max(0, value / 1000))
  const top = clamp(Math.min(ymin, ymax))
  const left = clamp(Math.min(xmin, xmax))
  return {
    x: left,
    y: top,
    width: clamp(Math.max(xmin, xmax)) - left,
    height: clamp(Math.max(ymin, ymax)) - top,
  }
}

// A value the model read is kept only when it is a valid value of its brand: an
// alcohol content of 140 or a vintage of 20 is dropped, the rest of the wine stays.
const valid = <T>(make: (value: unknown) => T, value: unknown): T | undefined => {
  if (value === undefined || value === null) return undefined
  try {
    return make(value)
  } catch {
    return undefined
  }
}

const compact = <T extends Record<string, unknown>>(object: T): T | undefined => {
  const kept = Object.fromEntries(Object.entries(object).filter(([, v]) => v !== undefined)) as T
  return Object.keys(kept).length > 0 ? kept : undefined
}

/** What a kept wine is written as: the label read and enriched, every field
 *  checked against its brand. The estimated market price fills the bottle's
 *  price, as the review form of a single scan does: the reader corrects it with
 *  what they paid. */
export const beverageDataOf = (label: ScanResult): BeverageData => {
  const grapes = (label.grapeVarieties ?? [])
    .map((grape) => valid(GrapeVariety, grape))
    .filter((grape) => grape !== undefined)
  const drinkWindow = compact({
    from: valid(Year, label.drinkFrom),
    until: valid(Year, label.drinkUntil),
  })
  const wine = compact({
    color: label.color,
    vintage: valid(Year, label.vintage),
    appellation: valid(Appellation, label.appellation),
    cuvee: valid(Cuvee, label.cuvee),
    classification: valid(Classification, label.classification),
    grapeVarieties: grapes.length > 0 ? grapes : undefined,
    drinkWindow,
  })
  return {
    ...compact({
      alcoholContent: valid(Percentage, label.alcoholContent),
      producer: valid(Producer, label.domain),
      region: valid(Region, label.region),
      country: valid(Country, label.country),
      subtype: label.subtype,
      labelTraits: label.labelTraits,
      // A price of zero is a lookup that found nothing, never a free bottle.
      purchase: compact({ price: valid(Eur, label.estimatedPrice || undefined) }),
    }),
    ...(label.beverageType === 'wine' ? { wine: wine ?? {} } : {}),
  }
}

const UNAVAILABLE_STATUSES = new Set([500, 502, 503, 504])

/** The model's own outage, or an answer that took too long: nothing here can fix it.
 *  An enrichment that does without is only counted in the logs; a refused scan warns,
 *  since the reader is stopped. A 429 or a 4xx is ours (a spent
 *  quota, a request the model refuses) and always alerts. ofetch wraps a timeout in an error
 *  of its own, hence the cause. */
export const modelUnavailable = (error: unknown): boolean => {
  if (!(error instanceof Error)) return false
  const { statusCode, status = statusCode } = error as { statusCode?: number; status?: number }
  if (status !== undefined) return UNAVAILABLE_STATUSES.has(status)
  const names = [error.name, (error.cause as { name?: string } | undefined)?.name]
  return names.includes('TimeoutError') || names.includes('AbortError')
}
