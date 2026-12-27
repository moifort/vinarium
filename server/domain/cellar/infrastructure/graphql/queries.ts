import type { GraphQLResolveInfo } from 'graphql'
import {
  CellarBottlesType,
  CellarCuveesType,
  CellarInfoType,
  CellarPositionType,
  CellarType,
} from '~/domain/cellar/infrastructure/graphql/types'
import { CellarQuery } from '~/domain/cellar/query'
import { builder } from '~/domain/shared/graphql/builder'
import { notFound } from '~/domain/shared/graphql/errors'
import { pageSizeOf } from '~/domain/shared/graphql/pagination'

const cellarNotFound = () => notFound('Cellar not found')

// True when the same GraphQL operation also selects a projected cellar list
// (`cellarCuvees` or `cellarBottles`), so `cellars`, `cellarInfo` and
// `suggestCellarPosition` share that single projection read instead of firing
// extra config/count queries — while standalone `cellars` (e.g. WineDetail)
// never triggers a cellar projection build.
const sharesCellarProjection = (info: GraphQLResolveInfo) =>
  info.operation.selectionSet.selections.some(
    (selection) =>
      selection.kind === 'Field' &&
      (selection.name.value === 'cellarCuvees' || selection.name.value === 'cellarBottles'),
  )

builder.queryField('cellars', (t) =>
  t.field({
    type: [CellarType],
    description: "The household's cellars with their usage, the primary first",
    resolve: (_root, _args, { userId }, info) =>
      sharesCellarProjection(info)
        ? CellarQuery.projectedCellars(userId)
        : CellarQuery.cellars(userId),
  }),
)

builder.queryField('cellarInfo', (t) =>
  t.field({
    type: CellarInfoType,
    description: 'Grid dimensions and placement count of a cellar, the primary one by default',
    args: {
      cellarId: t.arg({ type: 'CellarId', description: 'Cellar to describe; primary if absent' }),
    },
    resolve: async (_root, { cellarId }, { userId }, info) => {
      const infoResult = sharesCellarProjection(info)
        ? await CellarQuery.projectedInfo(userId, cellarId ?? undefined)
        : await CellarQuery.info(userId, cellarId ?? undefined)
      return infoResult === 'not-found' ? cellarNotFound() : infoResult
    },
  }),
)

builder.queryField('cellarBottles', (t) =>
  t.field({
    type: CellarBottlesType,
    description:
      'A page of the bottles standing in a cellar, the primary one by default, in grid order, ' +
      'with the joined wine',
    args: {
      cellarId: t.arg({ type: 'CellarId', description: 'Cellar to read; primary if absent' }),
      limit: t.arg.int({
        defaultValue: 15,
        description: 'Maximum bottles returned in the page, at most 1000',
      }),
      after: t.arg({
        type: 'BeverageId',
        description: "Cursor: return the page following this bottle's beverage id.",
      }),
    },
    resolve: async (_root, args, { userId }) => {
      const page = await CellarQuery.projectedBottlesPage(userId, {
        // The full grid is read in one page to place or move a bottle.
        limit: pageSizeOf(args.limit, { fallback: 15, ceiling: 1000 }),
        after: args.after ?? undefined,
        cellarId: args.cellarId ?? undefined,
      })
      return page === 'not-found' ? cellarNotFound() : page
    },
  }),
)

builder.queryField('suggestCellarPosition', (t) =>
  t.field({
    type: CellarPositionType,
    nullable: true,
    description:
      'Suggest the next free position of a cellar, the primary one by default (null if ' +
      'full, or if the cellar is open)',
    args: {
      cellarId: t.arg({ type: 'CellarId', description: 'Cellar to look in; primary if absent' }),
    },
    resolve: async (_root, { cellarId }, { userId }, info) => {
      const result = sharesCellarProjection(info)
        ? await CellarQuery.projectedSuggestPosition(userId, cellarId ?? undefined)
        : await CellarQuery.suggestPosition(userId, cellarId ?? undefined)
      if (result === 'not-found') return cellarNotFound()
      return typeof result === 'string' ? null : result
    },
  }),
)

builder.queryField('cellarCuvees', (t) =>
  t.field({
    type: CellarCuveesType,
    description:
      "A page of the wines standing in the household's cellars, one entry per cuvée with " +
      'where each of its bottles stands',
    args: {
      cellarId: t.arg({
        type: 'CellarId',
        description: 'Keep the bottles of this cellar only; every cellar if absent',
      }),
      search: t.arg.string({
        description:
          'Keep the cuvées where every word is found in the name, producer, appellation, ' +
          "region, vintage or a cellar's name, or the ones standing in the slot it names (A1, A01), which an open cellar never answers",
        deprecationReason:
          'The app since 1.11 searches the bottles it has loaded: read the cellar without `search`.',
      }),
      limit: t.arg.int({ defaultValue: 30, description: 'Maximum cuvées returned, at most 200' }),
      after: t.arg.string({ description: 'Cursor: the `key` of the last cuvée already shown' }),
    },
    resolve: async (_root, args, { userId }) => {
      const page = await CellarQuery.projectedCuvees(userId, {
        cellarId: args.cellarId ?? undefined,
        search: args.search?.trim() || undefined,
        limit: pageSizeOf(args.limit, { fallback: 30, ceiling: 200 }),
        after: args.after ?? undefined,
      })
      return page === 'not-found' ? cellarNotFound() : page
    },
  }),
)
