import { withLookup } from '~/domain/pricing/business-rules'
import * as repository from '~/domain/pricing/infrastructure/repository'
import type { WineKey } from '~/domain/pricing/types'
import type { Eur } from '~/domain/shared/types'

// Write down what the web answered for one wine, a price or nothing.
export const record = (key: WineKey, price: Eur | undefined, now: Date) =>
  repository.revise(key, (stored) =>
    withLookup(stored ?? { key, readings: [], lookedUpAt: now }, price, now),
  )
