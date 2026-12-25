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

const LabelCutEnum = builder.enumType('LabelCut', {
  description: 'How the top of the label is cut.',
  values: {
    STRAIGHT: { value: 'straight', description: 'A straight edge' },
    ARCHED: { value: 'arched', description: 'A rounded top' },
    CRENELLATED: { value: 'crenellated', description: 'The battlements of a castle' },
    NOTCHED: { value: 'notched', description: 'Corners cut inwards' },
    SCALLOPED: { value: 'scalloped', description: 'A row of small curves' },
    TORN: { value: 'torn', description: 'A torn or deckled edge' },
  } as const,
})

const LabelBandPlaceEnum = builder.enumType('LabelBandPlace', {
  description: 'Where the coloured band crosses the label.',
  values: {
    TOP: { value: 'top', description: 'Along the top edge' },
    MIDDLE: { value: 'middle', description: 'Between two areas of paper' },
    BOTTOM: { value: 'bottom', description: 'Along the bottom edge' },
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
    CLAVELIN: { value: 'clavelin', description: 'Short neck with a broad heavy body' },
    ALSACE: { value: 'alsace', description: 'Very tall Alsatian flute' },
    MOSEL: { value: 'mosel', description: 'Narrow flute with gradual shoulders' },
    TAPEREDROSE: {
      value: 'taperedRose',
      description: 'Wide curved shoulders tapering to a punted base',
    },
    RHONE: { value: 'rhone', description: 'Sloped shoulders and a long tapered neck' },
    PRESTIGE: { value: 'prestige', description: 'Wide sparkling bottle with a low shoulder' },
    PORT: { value: 'port', description: 'Short neck and pronounced straight shoulders' },
    ANTIQUE: { value: 'antique', description: 'Bulbous old wine bottle' },
    DECANTER: { value: 'decanter', description: 'Round fan-shaped decanter' },
    BOURBON: { value: 'bourbon', description: 'Flat flask with rounded corners' },
    APOTHECARY: { value: 'apothecary', description: 'Squat cylindrical apothecary flask' },
    MALT: { value: 'malt', description: 'Tall cylindrical malt bottle' },
    VODKA: { value: 'vodka', description: 'Tall straight spirit bottle' },
    RUM: { value: 'rum', description: 'Squat wide rum bottle' },
    TEQUILA: { value: 'tequila', description: 'Broad angular tequila bottle' },
    FACETED: { value: 'faceted', description: 'Cut glass flask with bevels' },
    BELGIAN: { value: 'belgian', description: 'Short beer bottle with two-stage shoulders' },
    STEINIE: { value: 'steinie', description: 'Short German beer bottle' },
    SWINGTOP: { value: 'swingTop', description: 'Tall beer bottle with reinforced neck' },
    TRAPPIST: { value: 'trappist', description: 'Rounded abbey beer bottle' },
    LARGEBEER: { value: 'largeBeer', description: 'Large corked beer bottle' },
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
    SWING: { value: 'swing', description: 'Ceramic swing top with a wire bail' },
    STOPPER: { value: 'stopper', description: 'Wide decanter stopper' },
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
    bodyWidth: t.expose('bodyWidth', {
      type: 'Int',
      nullable: true,
      description: 'Body diameter as a percentage of the full bottle height',
    }),
    neckWidth: t.expose('neckWidth', {
      type: 'Int',
      nullable: true,
      description: 'Neck diameter as a percentage of the full bottle height',
    }),
    shoulderStart: t.expose('shoulderStart', {
      type: 'Int',
      nullable: true,
      description: 'Top of shoulder from cap as a percentage of the full bottle height',
    }),
    shoulderEnd: t.expose('shoulderEnd', {
      type: 'Int',
      nullable: true,
      description: 'Bottom of shoulder from cap as a percentage of the full bottle height',
    }),
    capsuleHeight: t.expose('capsuleHeight', {
      type: 'Int',
      nullable: true,
      description: 'Height of cap or wrap as a percentage of the full bottle height',
    }),
    labelTop: t.expose('labelTop', {
      type: 'Int',
      nullable: true,
      description: 'Top of main label from cap as a percentage of the full bottle height',
    }),
    labelHeight: t.expose('labelHeight', {
      type: 'Int',
      nullable: true,
      description: 'Height of main label as a percentage of the full bottle height',
    }),
    labelWidth: t.expose('labelWidth', {
      type: 'Int',
      nullable: true,
      description: 'Width of main label as a percentage of glass width there',
    }),
    embossed: t.expose('embossed', {
      type: 'Boolean',
      nullable: true,
      description: 'Raised decoration on glass',
    }),
    directPrint: t.expose('directPrint', {
      type: 'Boolean',
      nullable: true,
      description: 'Main lettering printed directly on glass',
    }),
    neckLabel: t.expose('neckLabel', {
      type: 'Boolean',
      nullable: true,
      description: 'Main design on the neck instead of the body',
    }),
    unreadableLabel: t.expose('unreadableLabel', {
      type: 'Boolean',
      nullable: true,
      description: 'No reliable paper or lettering in this view',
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
    cut: t.expose('cut', {
      type: LabelCutEnum,
      nullable: true,
      description: 'How the top of the label is cut',
    }),
    bandColor: t.expose('bandColor', {
      type: 'HexColor',
      nullable: true,
      description: 'Colour of the band across the label',
    }),
    bandPlace: t.expose('bandPlace', {
      type: LabelBandPlaceEnum,
      nullable: true,
      description: 'Where the band crosses the label',
    }),
    titleSlant: t.expose('titleSlant', {
      type: 'Int',
      nullable: true,
      description: 'Degrees the name climbs to the right, negative when it goes down',
    }),
    titleMetallic: t.expose('titleMetallic', {
      type: 'Boolean',
      nullable: true,
      description: 'The name itself printed in gold or silver',
    }),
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
    bodyWidth: t.field({
      type: 'Int',
      description: 'Body diameter as a percentage of the full bottle height',
    }),
    neckWidth: t.field({
      type: 'Int',
      description: 'Neck diameter as a percentage of the full bottle height',
    }),
    shoulderStart: t.field({
      type: 'Int',
      description: 'Top of shoulder from cap as a percentage of the full bottle height',
    }),
    shoulderEnd: t.field({
      type: 'Int',
      description: 'Bottom of shoulder from cap as a percentage of the full bottle height',
    }),
    capsuleHeight: t.field({
      type: 'Int',
      description: 'Height of cap or wrap as a percentage of the full bottle height',
    }),
    labelTop: t.field({
      type: 'Int',
      description: 'Top of main label from cap as a percentage of the full bottle height',
    }),
    labelHeight: t.field({
      type: 'Int',
      description: 'Height of main label as a percentage of the full bottle height',
    }),
    labelWidth: t.field({
      type: 'Int',
      description: 'Width of main label as a percentage of glass width there',
    }),
    embossed: t.field({ type: 'Boolean', description: 'Raised decoration on glass' }),
    directPrint: t.field({
      type: 'Boolean',
      description: 'Main lettering printed directly on glass',
    }),
    neckLabel: t.field({
      type: 'Boolean',
      description: 'Main design on the neck instead of the body',
    }),
    unreadableLabel: t.field({
      type: 'Boolean',
      description: 'No reliable paper or lettering in this view',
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
    cut: t.field({ type: LabelCutEnum, description: 'How the top of the label is cut' }),
    bandColor: t.field({ type: 'HexColor', description: 'Colour of the band across the label' }),
    bandPlace: t.field({
      type: LabelBandPlaceEnum,
      description: 'Where the band crosses the label',
    }),
    titleSlant: t.field({
      type: 'Int',
      description: 'Degrees the name climbs to the right, negative when it goes down',
    }),
    titleMetallic: t.field({
      type: 'Boolean',
      description: 'The name itself printed in gold or silver',
    }),
  }),
})
