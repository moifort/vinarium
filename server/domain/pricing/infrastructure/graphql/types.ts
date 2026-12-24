import { BeverageType } from '~/domain/beverage/infrastructure/graphql/types'
import * as PricingQuery from '~/domain/pricing/query'
import type { PriceReading, PriceTrend } from '~/domain/pricing/types'
import { builder } from '~/domain/shared/graphql/builder'

const PricePointType = builder.objectRef<PriceReading>('PricePoint').implement({
  description: 'What one bottle was worth on a day.',
  fields: (t) => ({
    price: t.expose('price', { type: 'Eur', description: 'Price of one bottle, in euros' }),
    at: t.expose('at', { type: 'DateTime', description: 'The day this price dates from' }),
  }),
})

const PriceTrendType = builder.objectRef<PriceTrend>('PriceTrend').implement({
  description:
    "How a bottle's price moved since it entered the cellar.\n\n" +
    'The market price is read once a month, one reading per wine.',
  fields: (t) => ({
    points: t.expose('points', {
      type: [PricePointType],
      description:
        'Oldest first, two at least: the price at entry (`purchase.price`), then each market ' +
        'reading, the last one being the current price',
    }),
  }),
})

builder.objectField(BeverageType, 'priceTrend', (t) =>
  t.field({
    type: PriceTrendType,
    nullable: true,
    description:
      'The price at entry against the current market price.\n\n' +
      'Null while there is nothing to compare: the bottle has left the cellar, it is a beer, it ' +
      'has no price at entry, or its first monthly reading has not come yet. One document read ' +
      'per wine: select it on one wine, never in a list.',
    resolve: async (beverage, _, { loaders }) => {
      const placed = await loaders.cellar.load({ id: beverage.id, userId: beverage.userId })
      return placed ? ((await PricingQuery.trend(beverage)) ?? null) : null
    },
  }),
)
