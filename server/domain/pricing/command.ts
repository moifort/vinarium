import { withLookup } from '~/domain/pricing/business-rules'
import * as repository from '~/domain/pricing/infrastructure/repository'
import type { PriceHistory, WineKey } from '~/domain/pricing/types'
import type { Eur } from '~/domain/shared/types'

// Write down what the web answered for one wine, a price or nothing.
export const record = (
  key: WineKey,
  history: PriceHistory | undefined,
  price: Eur | undefined,
  now: Date,
) => repository.save(withLookup(history ?? { key, readings: [], lookedUpAt: now }, price, now))
