import type { LabelTraits } from '~/domain/beverage/types'
import { builder } from '~/domain/shared/graphql/builder'

export const LabelTypefaceEnum = builder.enumType('LabelTypeface', {
  description: 'The family of type the name on a label is set in.',
  values: {
    DIDONE: { value: 'didone', description: 'High-contrast serif, as Didot or Bodoni' },
    GARALDE: { value: 'garalde', description: 'Classic serif, as Baskerville or Garamond' },
    SCRIPT: { value: 'script', description: 'Joined, calligraphic script' },
    GEOMETRIC_SANS: { value: 'geometric-sans', description: 'Geometric sans, as Futura' },
    HUMANIST_SANS: { value: 'humanist-sans', description: 'Humanist sans, as Gill Sans or Optima' },
    SLAB: { value: 'slab', description: 'Slab serif, square-ended serifs' },
    BLACKLETTER: { value: 'blackletter', description: 'Gothic blackletter' },
    HAND: { value: 'hand', description: 'Hand-drawn or hand-written lettering' },
  } as const,
})

export const LabelEmblemEnum = builder.enumType('LabelEmblem', {
  description: 'The main picture a label carries, if any.',
  values: {
    CASTLE: { value: 'castle', description: 'A château or a building' },
    CREST: { value: 'crest', description: 'A coat of arms, a shield or a monogram' },
    KEYS: { value: 'keys', description: 'Crossed keys' },
    GRAPES: { value: 'grapes', description: 'A bunch of grapes or vine leaves' },
    MOUNTAINS: { value: 'mountains', description: 'Hills or mountains' },
    SUN: { value: 'sun', description: 'A sun' },
    STARS: { value: 'stars', description: 'Stars' },
    ILLUSTRATION: { value: 'illustration', description: 'Any other drawing: an animal, a figure' },
    NONE: { value: 'none', description: 'Type only, no picture' },
  } as const,
})

export const LabelShapeEnum = builder.enumType('LabelShape', {
  description: 'The outline of the label.',
  values: {
    PORTRAIT: { value: 'portrait', description: 'A rectangle taller than wide' },
    LANDSCAPE: { value: 'landscape', description: 'A rectangle wider than tall' },
    SQUARE: { value: 'square', description: 'A square' },
    OVAL: { value: 'oval', description: 'An oval or a circle' },
    SHIELD: { value: 'shield', description: 'A shield or an arched top' },
    IRREGULAR: { value: 'irregular', description: 'A cut-out or free shape' },
  } as const,
})

const BottleShapeEnum = builder.enumType('BottleShape', {
  description: 'Silhouette observed in the photo',
  values: {
    BORDEAUX: { value: 'bordeaux', description: 'High shoulders and straight sides' },
    BURGUNDY: { value: 'burgundy', description: 'Sloping shoulders and wide body' },
    FLUTE: { value: 'flute', description: 'Long narrow bottle' },
    PROVENCE: { value: 'provence', description: 'Waisted bottle' },
    CHAMPAGNE: { value: 'champagne', description: 'Heavy sparkling wine bottle' },
    ROUND: { value: 'round', description: 'Round straight-sided flask' },
    SQUARE: { value: 'square', description: 'Square flask with bevelled edges' },
    STUBBY: { value: 'stubby', description: 'Short rounded bottle' },
    LONGNECK: { value: 'longneck', description: 'Slim beer bottle with a long neck' },
  } as const,
})

const BottleClosureEnum = builder.enumType('BottleClosure', {
  description: 'Visible bottle closure',
  values: {
    CAPSULE: { value: 'capsule', description: 'Short wine capsule' },
    WAX: { value: 'wax', description: 'Wax seal' },
    FOIL: { value: 'foil', description: 'Long foil hood' },
    SCREW: { value: 'screw', description: 'Screw cap' },
    WOOD: { value: 'wood', description: 'Wooden stopper' },
    CROWN: { value: 'crown', description: 'Crimped crown cap' },
    CAGE: { value: 'cage', description: 'Cork with a wire cage' },
    CORK: { value: 'cork', description: 'Exposed cork' },
  } as const,
})

export const LabelTraitsType = builder.objectRef<LabelTraits>('LabelTraits').implement({
  description:
    "What a bottle's label looks like, as the scan reads it off the photo.\n\n" +
    'The app draws visible details and falls back to the regional or beverage style. Absent on a beverage ' +
    'added by hand, named in words, or scanned before the scan read it.',
  fields: (t) => ({
    bottleShape: t.expose('bottleShape', {
      type: BottleShapeEnum,
      nullable: true,
      description: 'Visible bottle silhouette, independent of the label',
    }),
    glassColor: t.expose('glassColor', {
      type: 'HexColor',
      nullable: true,
      description: 'Tint of the glass itself, #ffffff for clear glass',
    }),
    liquidColor: t.expose('liquidColor', {
      type: 'HexColor',
      nullable: true,
      description: 'Colour of the visible contents',
    }),
    closure: t.expose('closure', {
      type: BottleClosureEnum,
      nullable: true,
      description: 'Visible closure or covering',
    }),
    closureColor: t.expose('closureColor', {
      type: 'HexColor',
      nullable: true,
      description: 'Main colour of the closure',
    }),
    ribbed: t.expose('ribbed', {
      type: 'Boolean',
      nullable: true,
      description: 'Visible vertical fluting on the glass',
    }),
    thickBase: t.expose('thickBase', {
      type: 'Boolean',
      nullable: true,
      description: 'Visibly thick glass bottom',
    }),
    neckBandColor: t.expose('neckBandColor', {
      type: 'HexColor',
      nullable: true,
      description: 'Main colour of a separate neck label',
    }),
    paper: t.expose('paper', { type: 'HexColor', description: 'Colour of the paper' }),
    ink: t.expose('ink', { type: 'HexColor', description: 'Colour of the main text' }),
    accent: t.expose('accent', {
      type: 'HexColor',
      nullable: true,
      description: 'Second colour of the type or ornaments, when there is one',
    }),
    metallic: t.exposeBoolean('metallic', { description: 'Gold, silver or foil printing' }),
    typeface: t.expose('typeface', {
      type: LabelTypefaceEnum,
      description: 'Type of the name',
    }),
    capitals: t.exposeBoolean('capitals', { description: 'The name set in capitals' }),
    frame: t.exposeBoolean('frame', { description: 'A drawn frame or border' }),
    band: t.exposeBoolean('band', { description: 'A coloured band across the label' }),
    emblem: t.expose('emblem', { type: LabelEmblemEnum, description: 'Main picture' }),
    shape: t.expose('shape', { type: LabelShapeEnum, description: 'Outline of the label' }),
  }),
})

export const LabelTraitsInput = builder.inputType('LabelTraitsInput', {
  description: 'What the label looks like, passed on from the scan result as it came.',
  fields: (t) => ({
    bottleShape: t.field({
      type: BottleShapeEnum,
      description: 'Visible bottle silhouette, independent of the label',
    }),
    glassColor: t.field({
      type: 'HexColor',
      description: 'Tint of the glass itself, #ffffff for clear glass',
    }),
    liquidColor: t.field({ type: 'HexColor', description: 'Colour of the visible contents' }),
    closure: t.field({ type: BottleClosureEnum, description: 'Visible closure or covering' }),
    closureColor: t.field({ type: 'HexColor', description: 'Main colour of the closure' }),
    ribbed: t.field({ type: 'Boolean', description: 'Visible vertical fluting on the glass' }),
    thickBase: t.field({ type: 'Boolean', description: 'Visibly thick glass bottom' }),
    neckBandColor: t.field({
      type: 'HexColor',
      description: 'Main colour of a separate neck label',
    }),
    paper: t.field({ type: 'HexColor', required: true, description: 'Colour of the paper' }),
    ink: t.field({ type: 'HexColor', required: true, description: 'Colour of the main text' }),
    accent: t.field({ type: 'HexColor', description: 'Second colour, when there is one' }),
    metallic: t.boolean({ required: true, description: 'Gold, silver or foil printing' }),
    typeface: t.field({ type: LabelTypefaceEnum, required: true, description: 'Type of the name' }),
    capitals: t.boolean({ required: true, description: 'The name set in capitals' }),
    frame: t.boolean({ required: true, description: 'A drawn frame or border' }),
    band: t.boolean({ required: true, description: 'A coloured band across the label' }),
    emblem: t.field({ type: LabelEmblemEnum, required: true, description: 'Main picture' }),
    shape: t.field({ type: LabelShapeEnum, required: true, description: 'Outline of the label' }),
  }),
})
