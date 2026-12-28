import { shownPrice } from '~/domain/beverage/business-rules'
import type { Beverage } from '~/domain/beverage/types'
import { legacyWineKeyOf, trendOf, wineKeyOf } from '~/domain/pricing/business-rules'
import * as repository from '~/domain/pricing/infrastructure/repository'

// How the bottle's price moved since its entry; undefined while nothing can be
// compared. A bottle that never shows a price costs no read.
export const trend = async (beverage: Beverage) =>
  shownPrice(beverage) === undefined
    ? undefined
    : trendOf(beverage, (await histories([beverage]))[0])

// The histories of the given wines, one bottle standing for each; a wine never
// looked up has none.
export const histories = (wines: Beverage[]) =>
  repository.findAllOf(
    wines.map((wine) => ({ key: wineKeyOf(wine), legacyKey: legacyWineKeyOf(wine) })),
  )
