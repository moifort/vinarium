import { withLookup } from '~/domain/pricing/business-rules'
import * as repository from '~/domain/pricing/infrastructure/repository'
import type { PriceHistory, WineKey } from '~/domain/pricing/types'
import type { Eur } from '~/domain/shared/types'

// Write down what the web answered for one wine, a price or nothing.
// `known` is the history the pass read, perhaps under the wine's former key: it
// starts the current one, and what another pass stored since wins over it.
export const record = (
  key: WineKey,
  known: PriceHistory | undefined,
  price: Eur | undefined,
  now: Date,
) =>
  repository.revise(key, (stored) =>
    withLookup(stored ?? known ?? { key, readings: [], lookedUpAt: now }, price, now),
  )
