import {
  BeverageSubtypeEnum,
  BeverageTypeEnum,
  WineColorEnum,
} from '~/domain/beverage/infrastructure/graphql/enums'
import { LabelTraitsType } from '~/domain/beverage/infrastructure/graphql/label-traits'
import type { BottleBox, DetectedWine, EnrichResult, ScanResult } from '~/domain/scan/types'
import { builder } from '~/domain/shared/graphql/builder'

export const ScanResultType = builder.objectRef<ScanResult>('ScanResult').implement({
  description:
    'Structured beverage details extracted by AI from a bottle-label image or a typed description.\n\n' +
    'Produced by `scanBeverage`, where the label photo is read by a vision model (Gemini), ' +
    'or by `identifyBeverage`, where a typed description is; when a beverage is identified, ' +
    'it is enriched with a web search. All fields except ' +
    '`recognized`, `name` and `beverageType` are best-effort and may be null. Check `recognized` ' +
    'first: when false the extraction failed to identify a beverage and the other fields are ' +
    'placeholders, so the client should show a "no result" screen instead of a review form.\n\n' +
    '```graphql\n' +
    'mutation {\n' +
    '  scanBeverage(imageBase64: "<jpeg-base64>") {\n' +
    '    recognized\n' +
    '    name\n' +
    '    beverageType\n' +
    '    color\n' +
    '    vintage\n' +
    '    appellation\n' +
    '    estimatedPrice\n' +
    '  }\n' +
    '}\n' +
    '```',
  fields: (t) => ({
    recognized: t.exposeBoolean('recognized', {
      description:
        'True when a beverage label was identified. False signals the client to show the ' +
        '"no result" screen; the remaining fields are then meaningless placeholders.',
    }),
    name: t.exposeString('name', {
      description: 'Beverage name read from the label; empty string when not recognized',
    }),
    beverageType: t.expose('beverageType', {
      type: BeverageTypeEnum,
      description: 'Detected beverage family (wine, spirit, beer, ...); defaults to wine',
    }),
    color: t.expose('color', {
      type: WineColorEnum,
      nullable: true,
      description: 'Wine color (red, white, rose); null for non-wine beverages',
    }),
    subtype: t.expose('subtype', {
      type: BeverageSubtypeEnum,
      nullable: true,
      description: 'Structured subtype consistent with the beverage type; null when uncertain',
    }),
    alcoholContent: t.exposeFloat('alcoholContent', {
      nullable: true,
      description: 'Alcohol by volume in percent; null when not visible or estimable',
    }),
    domain: t.exposeString('domain', {
      nullable: true,
      description: 'Producer (domain, distillery, brewery or kura); null when unknown',
    }),
    vintage: t.exposeInt('vintage', {
      nullable: true,
      description: 'Vintage year read from the label; null when absent',
    }),
    appellation: t.exposeString('appellation', {
      nullable: true,
      description: 'Appellation (e.g. Bordeaux, Bourgogne); null when unknown',
    }),
    cuvee: t.exposeString('cuvee', {
      nullable: true,
      description:
        'Cuvee: the bottling the producer names on the label, apart from the estate and ' +
        'the appellation; null for a non-wine or when the label names none',
    }),
    region: t.exposeString('region', {
      nullable: true,
      description: 'Production region; null when unknown',
    }),
    country: t.exposeString('country', {
      nullable: true,
      description: 'Country of origin; null when unknown',
    }),
    grapeVarieties: t.exposeStringList('grapeVarieties', {
      nullable: true,
      description: 'Grape varieties mentioned; null or empty when none identified',
    }),
    classification: t.exposeString('classification', {
      nullable: true,
      description: 'Official classification (e.g. Grand Cru, AOC, IGP); null when unknown',
    }),
    drinkFrom: t.exposeInt('drinkFrom', {
      nullable: true,
      description: 'Estimated first year the wine can be enjoyed; null when not estimable',
    }),
    drinkUntil: t.exposeInt('drinkUntil', {
      nullable: true,
      description: 'Estimated last year the wine should be drunk; null when not estimable',
    }),
    estimatedPrice: t.exposeFloat('estimatedPrice', {
      nullable: true,
      description: 'Estimated market price in euros; null when not estimable',
    }),
    labelTraits: t.field({
      type: LabelTraitsType,
      nullable: true,
      description:
        'What the photographed label looks like (colours, type, ornaments). Pass it on to ' +
        '`addBeverage` so the bottle is drawn with its closest label; null for a typed ' +
        'description or when no label is visible',
      resolve: (r) => r.labelTraits,
    }),
    isCase: t.boolean({
      description: 'True when the photo shows a wine case holding one wine, not a bottle',
      resolve: (r) => r.isCase ?? false,
    }),
    caseSize: t.exposeInt('caseSize', {
      nullable: true,
      description:
        'How many bottles the case holds; null for a bottle, and for a case whose number is ' +
        'neither printed nor countable: ask the reader',
    }),
  }),
})

export const BeverageEnrichmentType = builder
  .objectRef<EnrichResult>('BeverageEnrichment')
  .implement({
    description:
      'Web-enriched beverage metadata returned by `enrichBeverage`: market price, drinking window, ' +
      'grape varieties and missing origin or producer details. Every field is best-effort and may ' +
      'be null.',
    fields: (t) => ({
      subtype: t.expose('subtype', {
        type: BeverageSubtypeEnum,
        nullable: true,
        description: 'Structured subtype consistent with the beverage type; null when uncertain',
      }),
      domain: t.exposeString('domain', {
        nullable: true,
        description: 'Producer (domain, distillery, brewery or kura); null when unknown',
      }),
      cuvee: t.exposeString('cuvee', {
        nullable: true,
        description: 'Cuvee name distinct from producer and appellation; null when unknown',
      }),
      alcoholContent: t.exposeFloat('alcoholContent', {
        nullable: true,
        description: 'Alcohol by volume in percent; null when unknown',
      }),
      estimatedPrice: t.exposeFloat('estimatedPrice', {
        nullable: true,
        description: 'Estimated market price in euros; null when unknown',
      }),
      drinkFrom: t.exposeInt('drinkFrom', {
        nullable: true,
        description: 'Estimated first year the wine can be enjoyed; null when unknown',
      }),
      drinkUntil: t.exposeInt('drinkUntil', {
        nullable: true,
        description: 'Estimated last year the wine should be drunk; null when unknown',
      }),
      grapeVarieties: t.exposeStringList('grapeVarieties', {
        nullable: true,
        description: 'Primary grape varieties; null or empty when unknown',
      }),
      region: t.exposeString('region', {
        nullable: true,
        description: 'Production region; null when unknown',
      }),
      country: t.exposeString('country', {
        nullable: true,
        description: 'Country of origin; null when unknown',
      }),
      classification: t.exposeString('classification', {
        nullable: true,
        description: 'Official classification (e.g. Grand Cru, AOC, IGP); null when unknown',
      }),
      appellation: t.exposeString('appellation', {
        nullable: true,
        description: 'Appellation (e.g. Bordeaux, Bourgogne); null when unknown',
      }),
    }),
  })

export const BottleBoxType = builder.objectRef<BottleBox>('BottleBox').implement({
  description:
    'Where a bottle stands on a multi-bottle photo, as fractions of the image that was sent ' +
    '(0 to 1 from its top-left corner). The app cuts the label out of the photo with it.',
  fields: (t) => ({
    x: t.exposeFloat('x', { description: 'Left edge, fraction of the image width' }),
    y: t.exposeFloat('y', { description: 'Top edge, fraction of the image height' }),
    width: t.exposeFloat('width', { description: 'Width, fraction of the image width' }),
    height: t.exposeFloat('height', { description: 'Height, fraction of the image height' }),
  }),
})

export const DetectedWineType = builder.objectRef<DetectedWine>('DetectedWine').implement({
  description:
    'One wine found on a multi-bottle photo by `detectBottles`: the bottles of the photo that ' +
    'carry the same label (same name, producer, vintage and colour), gathered on one line. An ' +
    'unreadable label is a wine of its own with `label.recognized` false, for the reader to name.',
  fields: (t) => ({
    label: t.field({
      type: ScanResultType,
      resolve: (wine) => wine.label,
      description: 'The label as read, not yet enriched from the web',
    }),
    count: t.exposeInt('count', {
      description:
        'How many bottles of it the photo shows, those inside its cases included. A case of ' +
        'unknown size (`label.caseSize` null) counts for one',
    }),
    cases: t.exposeInt('cases', {
      description:
        'How many wine cases these bottles come in, all of `label.caseSize`; 0 for loose ' +
        'bottles, which never share a line with a case of the same wine',
    }),
    boxes: t.field({
      type: [BottleBoxType],
      resolve: (wine) => wine.boxes,
      description: 'Where each of those bottles stands on the photo',
    }),
    inCellar: t.exposeInt('inCellar', {
      description: "How many of the reader's bottles of this wine already stand in a cellar",
    }),
  }),
})
