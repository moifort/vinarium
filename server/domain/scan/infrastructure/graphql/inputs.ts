import {
  BeverageSubtypeEnum,
  BeverageTypeEnum,
  WineColorEnum,
} from '~/domain/beverage/infrastructure/graphql/enums'
import { builder } from '~/domain/shared/graphql/builder'

export const EnrichBeverageInputType = builder.inputType('EnrichBeverageInput', {
  description:
    'Identified beverage details sent to `enrichBeverage` for asynchronous web enrichment ' +
    '(price, drinking window, grape varieties and missing origin fields).',
  fields: (t) => ({
    name: t.string({ required: true, description: 'Beverage name read from the label' }),
    beverageType: t.field({
      type: BeverageTypeEnum,
      required: true,
      description: 'Detected beverage family',
    }),
    color: t.field({
      type: WineColorEnum,
      required: false,
      description: 'Wine color (red, white, rose); essential to disambiguate estates',
    }),
    subtype: t.field({
      type: BeverageSubtypeEnum,
      required: false,
      description: 'Structured subtype when already known',
    }),
    domain: t.string({ required: false, description: 'Producer name when known' }),
    cuvee: t.string({ required: false, description: 'Cuvee name when known' }),
    vintage: t.int({ required: false, description: 'Vintage year when known' }),
    appellation: t.string({ required: false, description: 'Appellation when known' }),
    region: t.string({ required: false, description: 'Production region when known' }),
    country: t.string({ required: false, description: 'Country of origin when known' }),
    classification: t.string({ required: false, description: 'Classification when known' }),
    alcoholContent: t.float({ required: false, description: 'ABV in percent when known' }),
    grapeVarieties: t.stringList({
      required: false,
      description: 'Grape varieties read off the label',
    }),
    description: t.field({
      type: 'BottleDescription',
      required: false,
      description: 'Optional user note typed alongside the photo',
    }),
  }),
})
