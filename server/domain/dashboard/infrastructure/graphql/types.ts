import {
  BeverageSubtypeEnum,
  BeverageTypeEnum,
  LabelFamilyEnum,
  WineColorEnum,
} from '~/domain/beverage/infrastructure/graphql/enums'
import { LabelTraitsType } from '~/domain/beverage/infrastructure/graphql/label-traits'
import { RebuyWineType } from '~/domain/dashboard/infrastructure/graphql/rebuy'
import type {
  CellarStatistics,
  DashboardShelfWine,
  DashboardView,
  LastBottle,
  ReadyToDrinkWine,
  SubtypeCount,
  VintageCount,
} from '~/domain/dashboard/types'
import { JournalEventType } from '~/domain/journal/infrastructure/graphql/types'
import { builder } from '~/domain/shared/graphql/builder'

const FavoriteWineType = builder.objectRef<DashboardShelfWine>('FavoriteWine').implement({
  description:
    'A favorite or recently tasted beverage summarized for the dashboard.\n\n' +
    'Carries the identity fields plus the latest tasting metadata (`tastingDate`, `rating`) ' +
    'so the home screen can surface the highest-rated bottles without a second query.',
  fields: (t) => ({
    id: t.expose('id', { type: 'BeverageId', description: 'Identifier of the beverage' }),
    name: t.expose('name', { type: 'BeverageName', description: 'Display name of the beverage' }),
    beverageType: t.expose('beverageType', {
      type: BeverageTypeEnum,
      description: 'Beverage family (wine, spirit, beer, ...)',
    }),
    subtype: t.expose('subtype', {
      type: BeverageSubtypeEnum,
      nullable: true,
      description: 'Structured subtype (sparkling, ...); null when unset',
    }),
    producer: t.expose('producer', {
      type: 'Producer',
      nullable: true,
      description: 'Producer of the beverage (estate, distillery, brewery); null when unknown',
    }),
    color: t.expose('color', {
      type: WineColorEnum,
      nullable: true,
      description: 'Wine color (red, white, rose); null for non-wine beverages',
    }),
    vintage: t.expose('vintage', {
      type: 'Year',
      nullable: true,
      description: 'Vintage year; null when unknown or not applicable',
    }),
    appellation: t.expose('appellation', {
      type: 'Appellation',
      nullable: true,
      description: 'Appellation printed on the drawn label; null when unknown or not a wine',
    }),
    region: t.expose('region', {
      type: 'Region',
      nullable: true,
      description: 'Region the beverage comes from; null when unknown',
    }),
    country: t.expose('country', {
      type: 'Country',
      nullable: true,
      description: 'Country the beverage comes from; null when unknown',
    }),
    classification: t.expose('classification', {
      type: 'Classification',
      nullable: true,
      description:
        'Classification printed on the drawn label (Grand Cru Classé...); null when none',
    }),
    labelFamily: t.expose('labelFamily', {
      type: LabelFamilyEnum,
      description: 'House style the bottle label is drawn in',
    }),
    labelTraits: t.field({
      type: LabelTraitsType,
      nullable: true,
      description: 'What the real label looks like, when scanned: the app draws its closest look',
      resolve: (w) => w.labelTraits,
    }),
    estimatedPrice: t.expose('estimatedPrice', {
      type: 'Eur',
      nullable: true,
      description: 'Estimated unit value in euros; null when unpriced',
    }),
    isFavorite: t.exposeBoolean('isFavorite', {
      description: 'Whether this beverage is a favorite of the viewer',
    }),
    tastingDate: t.expose('tastingDate', {
      type: 'DateTime',
      nullable: true,
      description: 'Date of the most recent tasting note; null when never tasted',
    }),
    rating: t.exposeFloat('rating', {
      nullable: true,
      description: 'Rating from the latest tasting note; null when never rated',
    }),
    cellarId: t.expose('cellarId', {
      type: 'CellarId',
      nullable: true,
      description:
        'The cellar holding this wine, or an identical bottle of it; null when none is placed',
    }),
    position: t.exposeString('position', {
      nullable: true,
      description:
        'Cellar grid slot of this wine, or of an identical bottle; null when none is placed',
    }),
    hasSlot: t.exposeBoolean('hasSlot', {
      nullable: true,
      description:
        'Whether that bottle stands in the slot `position` names; false in an open cellar, ' +
        'null when none is placed',
    }),
    drinkUntil: t.expose('drinkUntil', {
      type: 'Year',
      nullable: true,
      description: 'Last recommended year to drink the wine; null when unknown',
    }),
    stock: t.exposeInt('stock', {
      description:
        'How many bottles of this wine (same producer, name and vintage) the cellars hold',
    }),
  }),
})

const ReadyToDrinkWineType = builder.objectRef<ReadyToDrinkWine>('ReadyToDrinkWine').implement({
  description:
    'A cellared bottle that has entered its drinking window, surfaced on the dashboard.\n\n' +
    'The `urgent` flag marks bottles at risk of being kept past their peak, and `drinkUntil` ' +
    'is the last recommended year to drink them. Includes the cellar `position` so the bottle ' +
    'can be located at a glance.',
  fields: (t) => ({
    id: t.expose('id', { type: 'BeverageId', description: 'Identifier of the beverage' }),
    name: t.expose('name', { type: 'BeverageName', description: 'Display name of the beverage' }),
    beverageType: t.expose('beverageType', {
      type: BeverageTypeEnum,
      description: 'Beverage family (wine, spirit, beer, ...)',
    }),
    subtype: t.expose('subtype', {
      type: BeverageSubtypeEnum,
      nullable: true,
      description: 'Structured subtype (sparkling, ...); null when unset',
    }),
    producer: t.expose('producer', {
      type: 'Producer',
      nullable: true,
      description: 'Producer of the beverage (estate, distillery, brewery); null when unknown',
    }),
    color: t.expose('color', {
      type: WineColorEnum,
      nullable: true,
      description: 'Wine color; null for non-wine beverages',
    }),
    vintage: t.expose('vintage', {
      type: 'Year',
      nullable: true,
      description: 'Vintage year; null when unknown or not applicable',
    }),
    appellation: t.expose('appellation', {
      type: 'Appellation',
      nullable: true,
      description: 'Appellation printed on the drawn label; null when unknown or not a wine',
    }),
    region: t.expose('region', {
      type: 'Region',
      nullable: true,
      description: 'Region the beverage comes from; null when unknown',
    }),
    country: t.expose('country', {
      type: 'Country',
      nullable: true,
      description: 'Country the beverage comes from; null when unknown',
    }),
    classification: t.expose('classification', {
      type: 'Classification',
      nullable: true,
      description:
        'Classification printed on the drawn label (Grand Cru Classé...); null when none',
    }),
    labelFamily: t.expose('labelFamily', {
      type: LabelFamilyEnum,
      description: 'House style the bottle label is drawn in',
    }),
    labelTraits: t.field({
      type: LabelTraitsType,
      nullable: true,
      description: 'What the real label looks like, when scanned: the app draws its closest look',
      resolve: (w) => w.labelTraits,
    }),
    notes: t.expose('notes', {
      type: 'Notes',
      nullable: true,
      description: 'Free-text notes about the beverage; null when none',
    }),
    isFavorite: t.exposeBoolean('isFavorite', {
      description: 'True when the viewer flagged this wine as a favorite',
    }),
    cellarId: t.expose('cellarId', {
      type: 'CellarId',
      description: 'The cellar the bottle stands in, one of `cellars`.',
    }),
    position: t.exposeString('position', {
      description: 'Cellar grid slot where the bottle is stored',
    }),
    hasSlot: t.exposeBoolean('hasSlot', {
      description:
        'Whether the bottle stands in the slot `position` names; false in an open cellar',
    }),
    urgent: t.exposeBoolean('urgent', {
      description:
        'True when the bottle is near or past its drinking window and should be drunk soon',
    }),
    drinkFrom: t.expose('drinkFrom', {
      type: 'Year',
      nullable: true,
      description: 'First recommended year to drink the bottle; null when unknown',
    }),
    drinkUntil: t.expose('drinkUntil', {
      type: 'Year',
      nullable: true,
      description: 'Last recommended year to drink the bottle; null when unknown',
    }),
    estimatedPrice: t.expose('estimatedPrice', {
      type: 'Eur',
      nullable: true,
      description: 'Estimated unit value in euros; null when unpriced',
    }),
    stock: t.exposeInt('stock', {
      description:
        'How many bottles of this wine (same producer, name and vintage) the cellars hold',
    }),
  }),
})

const LastBottleWineType = builder.objectRef<LastBottle['wine']>('LastBottleWine').implement({
  description:
    'Identity of the beverage referenced by `LastBottle`.\n\n' +
    'A trimmed projection carrying only the fields the dashboard needs to name and color the ' +
    'most recently placed bottle.',
  fields: (t) => ({
    id: t.expose('id', { type: 'BeverageId', description: 'Identifier of the beverage' }),
    name: t.expose('name', { type: 'BeverageName', description: 'Display name of the beverage' }),
    beverageType: t.expose('beverageType', {
      type: BeverageTypeEnum,
      description: 'Beverage family (wine, spirit, beer, ...)',
    }),
    color: t.expose('color', {
      type: WineColorEnum,
      nullable: true,
      description: 'Wine color; null for non-wine beverages',
    }),
    vintage: t.expose('vintage', {
      type: 'Year',
      nullable: true,
      description: 'Vintage year; null when unknown or not applicable',
    }),
  }),
})

const LastBottleType = builder.objectRef<LastBottle>('LastBottle').implement({
  description:
    'The most recently placed bottle in the cellar.\n\n' +
    'Pairs the beverage identity with where and when it was stored, letting the dashboard echo ' +
    'the last add-to-cellar action.',
  fields: (t) => ({
    wine: t.field({
      type: LastBottleWineType,
      description: 'The beverage this bottle holds',
      resolve: (b) => b.wine,
    }),
    cellarId: t.expose('cellarId', {
      type: 'CellarId',
      description: 'The cellar the bottle stands in, one of `cellars`.',
    }),
    position: t.exposeString('position', {
      description: 'Cellar grid slot where the bottle was placed',
    }),
    hasSlot: t.exposeBoolean('hasSlot', {
      description:
        'Whether the bottle stands in the slot `position` names; false in an open cellar',
    }),
    date: t.expose('date', {
      type: 'DateTime',
      description: 'When the bottle was added to the cellar',
    }),
  }),
})

const VintageCountType = builder.objectRef<VintageCount>('VintageCount').implement({
  description: 'Wine bottles of one known vintage.',
  fields: (t) => ({
    year: t.expose('year', { type: 'Year', description: 'Harvest year.' }),
    count: t.exposeInt('count', { description: 'Number of bottles of this vintage.' }),
  }),
})

const SubtypeCountType = builder.objectRef<SubtypeCount>('SubtypeCount').implement({
  description: 'Bottles of one known kind (whisky, gin, IPA, ...).',
  fields: (t) => ({
    subtype: t.expose('subtype', { type: BeverageSubtypeEnum, description: 'The kind.' }),
    count: t.exposeInt('count', { description: 'Number of bottles of this kind.' }),
  }),
})

const CellarStatisticsType = builder.objectRef<CellarStatistics>('CellarStatistics').implement({
  description: 'Bottles of one cellar, counted by kind: every bottle is in exactly one count.',
  fields: (t) => ({
    cellarId: t.expose('cellarId', {
      type: 'CellarId',
      description: 'Identifier in the household’s cellars.',
    }),
    occupied: t.exposeInt('occupied', {
      description: 'Slots occupied by any beverage; every bottle of an open cellar.',
    }),
    besideSlots: t.exposeInt('besideSlots', {
      description: 'Bottles standing in a cellar with slots without taking one (whole cases).',
    }),
    red: t.exposeInt('red', { description: 'Still red wines.' }),
    white: t.exposeInt('white', { description: 'Still white wines.' }),
    rose: t.exposeInt('rose', { description: 'Still rosé wines.' }),
    sparkling: t.exposeInt('sparkling', { description: 'Sparkling wines of any color.' }),
    unclassified: t.exposeInt('unclassified', {
      description: 'Still wines without a known color.',
    }),
    spirits: t.exposeInt('spirits', { description: 'Spirits (rum, whisky, gin, ...).' }),
    beers: t.exposeInt('beers', { description: 'Beers.' }),
    others: t.exposeInt('others', {
      description: 'Every other beverage: sake, cider and the ones that fit no kind.',
    }),
    spiritTypes: t.field({
      type: [SubtypeCountType],
      description:
        'The known kinds of the spirits. Those without a kind are missing, so the counts may add ' +
        'up to less than `spirits`.',
      resolve: (stats) => stats.spiritTypes,
    }),
    beerTypes: t.field({
      type: [SubtypeCountType],
      description: 'The known kinds of the beers, on the same terms as `spiritTypes`.',
      resolve: (stats) => stats.beerTypes,
    }),
    vintages: t.field({
      type: [VintageCountType],
      description: 'Wines with a known vintage, grouped by year.',
      resolve: (stats) => stats.vintages,
    }),
    lastAddedAt: t.expose('lastAddedAt', {
      type: 'DateTime',
      nullable: true,
      description:
        'When the newest bottle standing here joined the collection. Moving a bottle keeps its ' +
        'date; null for an empty cellar.',
    }),
  }),
})

export const DashboardType = builder.objectRef<DashboardView>('Dashboard').implement({
  description:
    'Read-only home-screen summary of the current user cellar and activity.\n\n' +
    'Aggregates cellar counters, the estimated total value, drink-window alerts, favorites and ' +
    'recent journal activity into a single payload so the app home screen loads in one request. ' +
    'Every field is derived; nothing here is directly mutable.\n\n' +
    '```graphql\n' +
    'query {\n' +
    '  dashboard {\n' +
    '    bottleCount\n' +
    '    capacity\n' +
    '    totalValue\n' +
    '    readyToDrink { name urgent drinkUntil }\n' +
    '    favorites { name rating }\n' +
    '    lastBottle { wine { name } position date }\n' +
    '  }\n' +
    '}\n' +
    '```',
  fields: (t) => ({
    rebuy: t.field({
      type: [RebuyWineType],
      description:
        'Up to three distinct wines to buy again, absent from every cellar in the household.',
      resolve: (dashboard) => dashboard.rebuy,
    }),
    cellarStatistics: t.field({
      type: [CellarStatisticsType],
      description: 'All household cellars, including empty ones, in cellar order.',
      resolve: (dashboard) => dashboard.cellarStatistics,
    }),
    bottleCount: t.exposeInt('bottleCount', {
      description: 'Number of bottles currently stored in the cellar',
    }),
    capacity: t.exposeInt('capacity', {
      description: 'Total cellar capacity (number of grid spots)',
    }),
    totalValue: t.exposeFloat('totalValue', {
      description: 'Sum of the estimated values of all cellared bottles, in euros',
    }),
    readyToDrink: t.field({
      type: [ReadyToDrinkWineType],
      description: 'Cellared bottles that have entered their drinking window',
      resolve: (d) => d.readyToDrink,
    }),
    readyToDrinkCount: t.exposeInt('readyToDrinkCount', {
      description:
        'How many cellared bottles are in their drinking window, `readyToDrink` being capped',
    }),
    favoriteCount: t.exposeInt('favoriteCount', {
      description: 'How many wines the user flagged as favorites, `favorites` being capped',
    }),
    recentTastings: t.field({
      type: [FavoriteWineType],
      description:
        'The viewer’s five most recent dated tastings, newest first, including unrated beverages',
      resolve: (d) => d.recentTastings,
    }),
    favorites: t.field({
      type: [FavoriteWineType],
      description: 'Wines the user flagged as favorites',
      resolve: (d) => d.favorites,
    }),
    lastBottle: t.field({
      type: LastBottleType,
      nullable: true,
      description: 'The most recently placed bottle; null when the cellar is empty',
      resolve: (d) => d.lastBottle,
    }),
    lastExit: t.field({
      type: JournalEventType,
      nullable: true,
      description:
        'The most recent journal event that removed a bottle from the cellar; null when none',
      resolve: (d) => d.lastExit,
    }),
    history: t.field({
      type: [JournalEventType],
      description: 'Recent journal events, most recent first',
      resolve: (d) => d.history,
    }),
  }),
})
