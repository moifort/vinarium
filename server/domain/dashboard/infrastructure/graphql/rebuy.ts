import {
  BeverageSubtypeEnum,
  LabelFamilyEnum,
  WineColorEnum,
} from '~/domain/beverage/infrastructure/graphql/enums'
import { LabelTraitsType } from '~/domain/beverage/infrastructure/graphql/label-traits'
import { merchantOffer } from '~/domain/dashboard/infrastructure/merchant'
import type { RebuyOffer, RebuyWine } from '~/domain/dashboard/types'
import { builder } from '~/domain/shared/graphql/builder'

const RebuyOfferType = builder.objectRef<RebuyOffer>('RebuyOffer').implement({
  description:
    'An in-stock 75 cl retail listing for the exact wine and vintage, excluding delivery.',
  fields: (t) => ({
    merchant: t.exposeString('merchant', { description: 'Retailer name.' }),
    url: t.exposeString('url', { description: 'HTTPS product page on the retailer website.' }),
    euroCents: t.exposeInt('euroCents', {
      description: 'Price for one 75 cl bottle in euro cents including tax.',
    }),
    checkedAt: t.expose('checkedAt', {
      type: 'DateTime',
      description: 'Last successful catalog lookup.',
    }),
  }),
})

export const RebuyWineType = builder.objectRef<RebuyWine>('RebuyWine').implement({
  description:
    'An out-of-stock favorite or a wine the viewer tasted and rated at least four stars.',
  fields: (t) => ({
    id: t.expose('id', { type: 'BeverageId', description: 'Identifier of the original wine.' }),
    name: t.expose('name', { type: 'BeverageName', description: 'Wine name.' }),
    producer: t.expose('producer', {
      type: 'Producer',
      nullable: true,
      description: 'Estate on the label.',
    }),
    vintage: t.expose('vintage', {
      type: 'Year',
      nullable: true,
      description: 'Harvest year, when known.',
    }),
    cuvee: t.expose('cuvee', { type: 'Cuvee', nullable: true, description: 'Specific bottling.' }),
    appellation: t.expose('appellation', {
      type: 'Appellation',
      nullable: true,
      description: 'Wine appellation.',
    }),
    subtype: t.expose('subtype', {
      type: BeverageSubtypeEnum,
      nullable: true,
      description: 'Wine style.',
    }),
    color: t.expose('color', { type: WineColorEnum, nullable: true, description: 'Wine color.' }),
    labelFamily: t.expose('labelFamily', {
      type: LabelFamilyEnum,
      description: 'Style of the bottle artwork.',
    }),
    labelTraits: t.field({
      type: LabelTraitsType,
      nullable: true,
      description: 'Label design if scanned.',
      resolve: (w) => w.labelTraits,
    }),
    rating: t.exposeInt('rating', {
      nullable: true,
      description: 'Personal rating, one to five stars.',
    }),
    isFavorite: t.exposeBoolean('isFavorite', {
      description: 'Whether the viewer marked this wine as a favorite, regardless of rating.',
    }),
    estimatedPrice: t.expose('estimatedPrice', {
      type: 'Eur',
      nullable: true,
      description: 'Price saved on the wine record in euros. May be an estimate.',
    }),
    offer: t.field({
      type: RebuyOfferType,
      nullable: true,
      description: 'Optional merchant lookup, requested separately from the home feed.',
      resolve: merchantOffer,
    }),
  }),
})
