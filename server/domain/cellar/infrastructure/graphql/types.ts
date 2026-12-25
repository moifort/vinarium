import { BeverageType } from '~/domain/beverage/infrastructure/graphql/types'
import { CellarQuery, slotCount } from '~/domain/cellar/query'
import type {
  Cellar,
  CellarBottle,
  CellarBottleOwner,
  CellarBottleView,
  CellarBottleWithWine,
  CellarCuvee,
  CellarId,
  CuveeSlot,
} from '~/domain/cellar/types'
import { builder } from '~/domain/shared/graphql/builder'

export const CellarLayoutEnum = builder.enumType('CellarLayout', {
  description: 'How a cellar stores its bottles: in the slots of a grid, or without any slot.',
  values: {
    GRID: { value: 'grid', description: 'Rows and columns: each bottle stands in one slot.' },
    OPEN: {
      value: 'open',
      description:
        'A cupboard: the bottles stand there without a slot. Its `rows` and `cols` mean ' +
        'nothing, and it has no capacity.',
    },
  } as const,
})

export const CellarBottleOwnerType = builder
  .objectRef<CellarBottleOwner>('CellarBottleOwner')
  .implement({
    description:
      'Who a cellar bottle belongs to within a shared cellar.\n\n' +
      "In a solo cellar every bottle is the viewer's own; in a household, each bottle carries its owner so the UI can badge a housemate's wine. Attached to `CellarBottleWithWine`.",
    fields: (t) => ({
      userId: t.expose('userId', {
        type: 'UserId',
        description: 'Stable id of the member who owns this bottle.',
      }),
      displayName: t.expose('displayName', {
        type: 'PersonName',
        nullable: true,
        description: "Owner's display name, shown as a badge; null for the viewer's own bottles.",
      }),
      isMine: t.exposeBoolean('isMine', {
        description: 'Whether the bottle belongs to the viewer (no owner badge shown).',
      }),
    }),
  })

export const CellarBottleType = builder.objectRef<CellarBottleView>('CellarBottle').implement({
  description:
    'A bottle occupying a single slot of the cellar grid.\n\n' +
    "Identifies the wine plus its 0-based `row`/`col` coordinates and the human-facing `rowLabel`/`colLabel` derived from them. Exposed as `Beverage.cellar` (the bottle's physical slot), resolved through a per-request loader so a page of wines costs one cellar read, not one per wine.\n\n" +
    '```graphql\n' +
    '{ beverage(id: "...") { cellar { rowLabel colLabel } } }\n' +
    '```',
  fields: (t) => ({
    beverageId: t.expose('beverageId', {
      type: 'BeverageId',
      description: 'Id of the wine occupying this slot.',
    }),
    cellarId: t.field({
      type: 'CellarId',
      description: 'The cellar this slot belongs to, one of `cellars`.',
      resolve: (bottle, _, { userId }) => CellarQuery.cellarOf(userId, bottle),
    }),
    row: t.exposeInt('row', { description: 'Grid row index, 0-based (top to bottom).' }),
    col: t.exposeInt('col', { description: 'Grid column index, 0-based (left to right).' }),
    rowLabel: t.exposeString('rowLabel', {
      description: 'Human-facing row label derived from `row` (A, B, C, ...).',
    }),
    colLabel: t.exposeInt('colLabel', {
      description: 'Human-facing column label derived from `col` (1-based number).',
    }),
    hasSlot: t.exposeBoolean('hasSlot', {
      description:
        'Whether the bottle stands in a slot. False in an open cellar, where `row`, `col` and ' +
        'their labels only rank the bottle and are never shown.',
    }),
    createdAt: t.expose('createdAt', {
      type: 'DateTime',
      description: 'When the bottle was first placed in the cellar.',
    }),
    updatedAt: t.expose('updatedAt', {
      type: 'DateTime',
      description: 'When the bottle was last moved or updated.',
    }),
  }),
})

export const CellarBottleWithWineType = builder
  .objectRef<CellarBottleWithWine>('CellarBottleWithWine')
  .implement({
    description:
      'A placed cellar bottle joined with the wine it holds and its owner.\n\n' +
      'What the cave screen and dashboard render side by side: the slot coordinates, the full `Beverage`, and the `owner` badge. Returned in pages by `cellarBottles`.',
    fields: (t) => ({
      beverageId: t.expose('beverageId', {
        type: 'BeverageId',
        description: 'Id of the wine occupying this slot.',
      }),
      cellarId: t.field({
        type: 'CellarId',
        description: 'The cellar this slot belongs to, one of `cellars`.',
        resolve: (bottle, _, { userId }) => bottle.cellarId ?? CellarQuery.cellarOf(userId, bottle),
      }),
      row: t.exposeInt('row', { description: 'Grid row index, 0-based.' }),
      col: t.exposeInt('col', { description: 'Grid column index, 0-based.' }),
      rowLabel: t.exposeString('rowLabel', {
        description: 'Human-facing row label derived from `row` (A, B, C, ...).',
      }),
      colLabel: t.exposeInt('colLabel', {
        description: 'Human-facing column label derived from `col` (1-based number).',
      }),
      hasSlot: t.exposeBoolean('hasSlot', {
        description:
          'Whether the bottle stands in a slot. False in an open cellar, where `row`, `col` and ' +
          'their labels only rank the bottle and are never shown.',
      }),
      createdAt: t.expose('createdAt', {
        type: 'DateTime',
        description: 'When the bottle was first placed in the cellar.',
      }),
      wine: t.field({
        type: BeverageType,
        description: 'The full wine held in this slot.',
        resolve: (b) => b.wine,
      }),
      owner: t.field({
        type: CellarBottleOwnerType,
        description: 'Which household member the bottle belongs to.',
        resolve: (b) => b.owner,
      }),
    }),
  })

export const CellarBottlesType = builder
  .objectRef<{ items: CellarBottleWithWine[]; hasMore: boolean }>('CellarBottles')
  .implement({
    description:
      'A page of placed cellar bottles joined with their wine.\n\n' +
      'Cursor-paginated result of `cellarBottles`, ordered by grid position.',
    fields: (t) => ({
      items: t.field({
        type: [CellarBottleWithWineType],
        description: 'The bottles in this page, in grid order.',
        resolve: ({ items }) => items,
      }),
      hasMore: t.exposeBoolean('hasMore', {
        description: 'Whether more bottles are available after this page.',
      }),
    }),
  })

export const CellarInfoType = builder
  .objectRef<{
    rows: number
    cols: number
    zones: number
    capacity: number
    placedCount: number
  }>('CellarInfo')
  .implement({
    description:
      'Dimensions and current usage of the cellar grid.\n\n' +
      'The configured grid size (`rows` x `cols`), its temperature `zones`, the total `capacity`, and how many slots are currently filled (`placedCount`). Also returned as the success arm of `ReconfigureCellarResult`.',
    fields: (t) => ({
      rows: t.exposeInt('rows', { description: 'Number of grid rows.' }),
      cols: t.exposeInt('cols', { description: 'Number of slots per row.' }),
      zones: t.exposeInt('zones', { description: 'Number of temperature zones (1..3).' }),
      capacity: t.exposeInt('capacity', {
        description: 'Total number of slots (`rows` x `cols`); 0 for an open cellar.',
      }),
      placedCount: t.exposeInt('placedCount', {
        description: 'How many slots currently hold a bottle.',
      }),
    }),
  })

export const CellarReconfigureBlockedType = builder
  .objectRef<{ outOfBounds: number }>('CellarReconfigureBlocked')
  .implement({
    description:
      'Reconfiguration refused because bottles would fall outside the requested grid.\n\n' +
      'Returned as the failure arm of `ReconfigureCellarResult` when shrinking the grid would strand already-placed bottles; the caller must move or remove them first.',
    fields: (t) => ({
      outOfBoundsCount: t.exposeInt('outOfBounds', {
        description: 'How many placed bottles would fall outside the new grid.',
      }),
    }),
  })

// Success returns the updated grid; refusal returns the count of stranded bottles.
export const ReconfigureCellarResultUnion = builder.unionType('ReconfigureCellarResult', {
  description:
    'Outcome of reconfiguring the cellar grid.\n\n' +
    'Resolves to `CellarInfo` on success (the updated grid) or `CellarReconfigureBlocked` when the new dimensions would strand placed bottles.',
  types: [CellarInfoType, CellarReconfigureBlockedType],
  resolveType: (value) => ('outOfBounds' in value ? 'CellarReconfigureBlocked' : 'CellarInfo'),
})

export const CellarPositionType = builder
  .objectRef<{
    cellarId: CellarId
    row: CellarBottle['row']
    col: CellarBottle['col']
    rowLabel: string
    colLabel: number
  }>('CellarPosition')
  .implement({
    description:
      'A suggested free slot for placing the next bottle.\n\n' +
      'Returned by `suggestCellarPosition`: the first available grid coordinate with its human-facing labels, or null when the cellar is full.',
    fields: (t) => ({
      cellarId: t.expose('cellarId', {
        type: 'CellarId',
        description: 'The cellar the free slot belongs to.',
      }),
      row: t.exposeInt('row', { description: 'Grid row index, 0-based.' }),
      col: t.exposeInt('col', { description: 'Grid column index, 0-based.' }),
      rowLabel: t.exposeString('rowLabel', {
        description: 'Human-facing row label derived from `row` (A, B, C, ...).',
      }),
      colLabel: t.exposeInt('colLabel', {
        description: 'Human-facing column label derived from `col` (1-based number).',
      }),
    }),
  })

export const CellarType = builder.objectRef<Cellar>('Cellar').implement({
  description:
    'One cellar of the household: a named grid of slots, or an open one without slots.\n\n' +
    'Every household has a primary cellar, the one sized at onboarding; Premium adds more. ' +
    'Listed by `cellars`, the primary first. A bottle stands in exactly one cellar ' +
    '(`CellarBottle.cellarId`).',
  fields: (t) => ({
    id: t.expose('id', { type: 'CellarId', description: 'Stable id of the cellar.' }),
    name: t.expose('name', {
      type: 'CellarName',
      nullable: true,
      description:
        'Name given by the household; null for a primary cellar never named, which the app ' +
        "names in the reader's language.",
    }),
    isPrimary: t.exposeBoolean('isPrimary', {
      description:
        'Whether this is the primary cellar: it cannot be deleted, and receives every bottle ' +
        'that names no cellar of the household.',
    }),
    isConfigured: t.exposeBoolean('isConfigured', {
      description:
        'Whether the grid has been saved. An unsaved primary cellar uses default dimensions.',
    }),
    layout: t.expose('layout', {
      type: CellarLayoutEnum,
      description: 'Whether the bottles stand in slots (`GRID`) or not (`OPEN`).',
    }),
    rows: t.exposeInt('rows', { description: 'Number of grid rows.' }),
    cols: t.exposeInt('cols', { description: 'Number of slots per row.' }),
    zones: t.exposeInt('zones', { description: 'Number of temperature zones (1..3).' }),
    capacity: t.int({
      description: 'Total number of slots (`rows` x `cols`); 0 for an open cellar.',
      resolve: slotCount,
    }),
    placedCount: t.int({
      description:
        'How many slots currently hold a bottle.\n\n' +
        "Counted only when selected: it scans the household's bottles once per request, " +
        'so a caller that only names a cellar or draws its grid leaves it out.',
      resolve: (cellar, _, { userId }) => CellarQuery.placedCount(userId, cellar.id),
    }),
  }),
})

// Extend BeverageType with the cellar nested field, batched by the per-request loader.
builder.objectField(BeverageType, 'cellar', (t) =>
  t.field({
    type: CellarBottleType,
    nullable: true,
    description:
      "The bottle's physical slot in the cellar grid.\n\n" +
      'Exposed as `Beverage.cellar`; null when the bottle is not currently placed in the cellar grid. Resolved through a per-request loader (no N+1).',
    resolve: async (wine, _, { loaders }) =>
      (await loaders.cellar.load({ id: wine.id, userId: wine.userId })) ?? null,
  }),
)

export const CuveeSlotType = builder.objectRef<CuveeSlot>('CuveeSlot').implement({
  description:
    'Where one bottle of a cuvée stands.\n\n' +
    'The cellar, the 0-based `row`/`col` and their labels, and the bottle to open. Listed by `CellarCuvee.slots` and `cuveeSlots`.',
  fields: (t) => ({
    beverageId: t.expose('beverageId', {
      type: 'BeverageId',
      description: 'The bottle standing in this slot.',
    }),
    cellarId: t.expose('cellarId', {
      type: 'CellarId',
      description: 'The cellar the slot belongs to, one of `cellars`.',
    }),
    row: t.exposeInt('row', { description: 'Grid row index, 0-based.' }),
    col: t.exposeInt('col', { description: 'Grid column index, 0-based.' }),
    rowLabel: t.exposeString('rowLabel', {
      description: 'Human-facing row label derived from `row` (A, B, C, ...).',
    }),
    colLabel: t.exposeInt('colLabel', {
      description: 'Human-facing column label derived from `col` (1-based number).',
    }),
    hasSlot: t.exposeBoolean('hasSlot', {
      description:
        'Whether the bottle stands in a slot. False in an open cellar, where `row`, `col` and ' +
        'their labels only rank the bottle and are never shown.',
    }),
    price: t.expose('price', {
      type: 'Eur',
      nullable: true,
      description:
        'What this very bottle cost, in euros; null when no price was entered. Two bottles of ' +
        'one cuvée may have been bought at different prices.',
    }),
  }),
})

export const CellarCuveeType = builder.objectRef<CellarCuvee>('CellarCuvee').implement({
  description:
    "The placed bottles of one wine across the household's cellars.\n\n" +
    'Two bottles are the same wine when their type, producer, name and vintage match, case and accents aside. The cave screen shows one card per cuvée.\n\n' +
    '```graphql\n' +
    '{ cellarCuvees(limit: 20) { items { key wine { name } slots { cellarId rowLabel colLabel } } hasMore } }\n' +
    '```',
  fields: (t) => ({
    key: t.exposeString('key', {
      description: 'Stable id of the cuvée within the household, the cursor of `cellarCuvees`.',
    }),
    wine: t.field({
      type: BeverageType,
      description: 'The first bottle in slot order, the one the card opens.',
      resolve: ({ wine }) => wine,
    }),
    count: t.int({
      description: 'How many bottles of the cuvée stand in the cellars read.',
      resolve: ({ slots }) => slots.length,
    }),
    slots: t.field({
      type: [CuveeSlotType],
      description: 'Every bottle of the cuvée, cellar by cellar, then row by row.',
      resolve: ({ slots }) => slots,
    }),
  }),
})

export const CellarCuveesType = builder
  .objectRef<{ items: CellarCuvee[]; hasMore: boolean }>('CellarCuvees')
  .implement({
    description:
      'A page of cuvées, in the order of their name then vintage. Returned by `cellarCuvees`.',
    fields: (t) => ({
      items: t.field({
        type: [CellarCuveeType],
        description: 'The cuvées in this page.',
        resolve: ({ items }) => items,
      }),
      hasMore: t.exposeBoolean('hasMore', {
        description: 'Whether more cuvées follow this page.',
      }),
    }),
  })

builder.objectField(BeverageType, 'cuveeSlots', (t) =>
  t.field({
    type: [CuveeSlotType],
    description:
      "Where every bottle of this wine stands across the household's cellars, this one " +
      'included; empty once it has left the cellar. Reads every placed bottle of the ' +
      'household: select it on one wine, never in a list.',
    resolve: async (beverage, _, { userId, loaders }) => {
      const own = await loaders.cellar.load({ id: beverage.id, userId: beverage.userId })
      if (!own) return []
      return CellarQuery.cuveeSlots(userId, beverage.id, beverage)
    },
  }),
)
