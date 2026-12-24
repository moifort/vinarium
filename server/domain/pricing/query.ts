import { shownPrice } from '~/domain/beverage/business-rules'
import type { Beverage } from '~/domain/beverage/types'
import { trendOf, wineKeyOf } from '~/domain/pricing/business-rules'
import * as repository from '~/domain/pricing/infrastructure/repository'
import type { WineKey } from '~/domain/pricing/types'

// How the bottle's price moved since its entry; undefined while nothing can be
// compared. A bottle that never shows a price costs no read.
export const trend = async (beverage: Beverage) =>
  shownPrice(beverage) === undefined
    ? undefined
    : trendOf(beverage, await repository.findBy(wineKeyOf(beverage)))

// The histories of the given wines; one never looked up has none.
export const histories = (keys: WineKey[]) => repository.findAllOf(keys)
