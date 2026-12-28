import { createHash } from 'node:crypto'
import { shownPrice, wineDetails } from '~/domain/beverage/business-rules'
import type { Beverage } from '~/domain/beverage/types'
import { WineKey } from '~/domain/pricing/primitives'
import type { PriceHistory, PriceReading, PriceTrend } from '~/domain/pricing/types'
import type { Eur } from '~/domain/shared/types'
import { foldedText } from '~/utils/slug'

const DAY_MS = 24 * 60 * 60 * 1000

/** How long a price stands before it is looked up again. The first reading waits as
 *  long: two estimates a day apart would only show the noise between them. */
export const DAYS_BETWEEN_READINGS = 30

/** Most web lookups one day makes, all accounts together. */
export const MAX_LOOKUPS_PER_DAY = 40

/** Ten years of monthly readings: what one wine keeps. */
const MAX_READINGS = 120

/** A reading further than this from the last one, up or down, is another bottle
 *  (a magnum, a case, another cuvée), never a month of market. */
const LARGEST_MONTHLY_FACTOR = 3

/** The same bottling whoever wrote it down: accents, case and spacing set aside.
 *  Every detail the price is looked up with is in the key, so a history is only
 *  shared between bottles described the same way. */
export const wineKeyOf = (beverage: Beverage) => {
  const wine = wineDetails(beverage)
  return keyOf([
    ...identityOf(beverage),
    beverage.subtype,
    wine?.appellation,
    wine?.classification,
    beverage.region,
    beverage.country,
    beverage.alcoholContent,
  ])
}

/** The key a history was written under before 2026-12-28. Read where the current
 *  one holds nothing, so a wine keeps its curve; removable once every followed wine
 *  has been looked up again, a month later. */
export const legacyWineKeyOf = (beverage: Beverage) => keyOf(identityOf(beverage))

const identityOf = (beverage: Beverage) => {
  const wine = wineDetails(beverage)
  return [
    beverage.beverageType,
    beverage.name,
    beverage.producer,
    wine?.cuvee,
    wine?.color,
    wine?.vintage,
  ]
}

const keyOf = (details: (string | number | undefined)[]) => {
  const parts = details.map((part) => foldedText(String(part ?? '')).replace(/\s+/g, ' '))
  return WineKey(createHash('sha256').update(parts.join('\u0000')).digest('hex'))
}

const daysAfter = (date: Date, days: number) => new Date(date.getTime() + days * DAY_MS)

/** Whether a bottle has been held long enough for its price to be followed. */
export const isFollowed = (beverage: Beverage, now: Date) =>
  shownPrice(beverage) !== undefined && daysAfter(beverage.createdAt, DAYS_BETWEEN_READINGS) <= now

// Half a day of slack: a nightly pass running a few minutes earlier than the one
// of a month ago would otherwise wait one more night, every month.
export const isDue = (history: PriceHistory | undefined, now: Date) =>
  !history || daysAfter(history.lookedUpAt, DAYS_BETWEEN_READINGS - 0.5) <= now

/** How many lookups the day has left, from the histories already read that day. */
export const lookupsLeft = (histories: PriceHistory[], now: Date) => {
  const day = now.toISOString().slice(0, 10)
  const made = histories.filter(({ lookedUpAt }) => lookedUpAt.toISOString().startsWith(day))
  return Math.max(0, MAX_LOOKUPS_PER_DAY - made.length)
}

const sameBottle = (one: Eur, other: Eur) =>
  one <= other * LARGEST_MONTHLY_FACTOR && one >= other / LARGEST_MONTHLY_FACTOR

/** The history once a lookup answered: the price added when it is one, the date
 *  moved either way. A price too far from the last reading is set aside, and two in
 *  a row that agree with each other outweigh it: the first reading of a wine is
 *  compared with nothing, so a magnum read there would refuse every right price
 *  after it, for good. */
export const withLookup = (
  { refused, ...history }: PriceHistory,
  price: Eur | undefined,
  now: Date,
): PriceHistory => {
  const lookedUp = { ...history, lookedUpAt: now }
  if (price === undefined || price <= 0) return { ...lookedUp, ...(refused && { refused }) }
  const reading: PriceReading = { price, at: now }
  const settled = (readings: PriceReading[]) => ({
    ...lookedUp,
    readings: readings.slice(-MAX_READINGS),
  })
  const last = history.readings.at(-1)
  if (!last || sameBottle(price, last.price)) return settled([...history.readings, reading])
  if (!refused || !sameBottle(price, refused.price)) return { ...lookedUp, refused: reading }
  // A lone reading nothing ever confirmed was the stray one. Several had confirmed
  // each other: they stay, and the price has moved.
  const confirmed = history.readings.length > 1 ? history.readings : []
  return settled([...confirmed, refused, reading])
}

/** The bottle's price from its entry to today. Absent while there is nothing to
 *  compare: no price at entry, a beer, or no reading since the bottle came in. */
export const trendOf = (
  beverage: Beverage,
  history: PriceHistory | undefined,
): PriceTrend | undefined => {
  const price = shownPrice(beverage)
  if (price === undefined) return undefined
  const since = daysAfter(beverage.createdAt, DAYS_BETWEEN_READINGS)
  const readings = (history?.readings ?? []).filter(({ at }) => at >= since)
  if (readings.length === 0) return undefined
  const { createdAt, purchase } = beverage
  const entry: PriceReading = {
    price,
    // Bought before it was added here: what was paid dates from the purchase.
    at: purchase?.date && purchase.date < createdAt ? purchase.date : createdAt,
  }
  return { points: [entry, ...readings] }
}
