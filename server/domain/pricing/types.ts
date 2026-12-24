import type { Brand } from 'ts-brand'
import type { Eur } from '~/domain/shared/types'

/** What names a wine in the price book, whoever holds a bottle of it. */
export type WineKey = Brand<string, 'WineKey'>

/** What one bottle was worth on a day. */
export type PriceReading = { price: Eur; at: Date }

// The market prices read for one wine, oldest first. Shared by everyone who holds
// a bottle of it: the web lookup behind a reading is paid once, and the document
// names no user. `lookedUpAt` moves even when nothing was found, so a wine without
// a market price is not looked up again every night.
export type PriceHistory = { key: WineKey; readings: PriceReading[]; lookedUpAt: Date }

/** How a bottle's price moved since it was added: the price at entry first, then
 *  each market reading. Never fewer than two points. */
export type PriceTrend = { points: PriceReading[] }
