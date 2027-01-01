import type { GraphQLResolveInfo, SelectionSetNode } from 'graphql'
import {
  BeverageKindEnum,
  BeverageListModeEnum,
  BeverageSortEnum,
  BeverageStatusFilterEnum,
  BeverageSubtypeEnum,
  BeverageTypeEnum,
  SortOrderEnum,
  WineColorEnum,
} from '~/domain/beverage/infrastructure/graphql/enums'
import { BeveragesType, BeverageType } from '~/domain/beverage/infrastructure/graphql/types'
import { BeverageQuery } from '~/domain/beverage/query'
import { builder } from '~/domain/shared/graphql/builder'
import { pageSizeOf } from '~/domain/shared/graphql/pagination'

// Collect the top-level field names selected on the current GraphQL field,
// expanding fragments so `beverage(id)` can start loading selected satellites
// in parallel with the beverage document itself instead of waiting a round trip.
const selectedFieldNames = (info: GraphQLResolveInfo): Set<string> => {
  const names = new Set<string>()
  const walk = (selectionSet?: SelectionSetNode) => {
    if (!selectionSet) return
    for (const selection of selectionSet.selections) {
      if (selection.kind === 'Field') {
        names.add(selection.name.value)
      } else if (selection.kind === 'InlineFragment') {
        walk(selection.selectionSet)
      } else if (selection.kind === 'FragmentSpread') {
        walk(info.fragments[selection.name.value]?.selectionSet)
      }
    }
  }
  for (const node of info.fieldNodes) walk(node.selectionSet)
  return names
}

builder.queryField('beverages', (t) =>
  t.field({
    type: BeveragesType,
    description:
      'A page of the viewer beverage list, filtered and sorted per view.\n\n' +
      'The list also includes any household member wine currently placed in the shared ' +
      'cellar. Pagination is cursor-less: read `hasMore`, then pass the last id as ' +
      '`after` to fetch the next page.',
    args: {
      mode: t.arg({
        type: BeverageListModeEnum,
        defaultValue: 'all',
        description: 'List preset: all beverages, favorites, gifted or recommended',
      }),
      status: t.arg({
        type: BeverageStatusFilterEnum,
        defaultValue: 'all',
        description: 'Restrict to a cellar status (in-cellar, consumed)',
      }),
      color: t.arg({ type: WineColorEnum, description: 'Facet: keep only this wine color' }),
      beverageType: t.arg({
        type: BeverageTypeEnum,
        description: 'Facet: keep only this beverage type (wine, beer, ...)',
      }),
      subtype: t.arg({ type: BeverageSubtypeEnum, description: 'Facet: keep only this subtype' }),
      kind: t.arg({
        type: BeverageKindEnum,
        description: 'Facet: keep only this kind (still red, sparkling, beer, ...)',
      }),
      sort: t.arg({
        type: BeverageSortEnum,
        defaultValue: 'updatedAt',
        description: 'Field the page is ordered by',
      }),
      order: t.arg({
        type: SortOrderEnum,
        defaultValue: 'desc',
        description: 'Sort direction',
      }),
      unknownLast: t.arg.boolean({
        defaultValue: false,
        description:
          'Place the beverages missing the sorted field (no price, no vintage, no region) ' +
          'at the end, whatever the order. Without it they open an ascending page.',
      }),
      limit: t.arg.int({
        defaultValue: 40,
        description: 'Maximum beverages returned in the page, at most 100',
      }),
      after: t.arg({
        type: 'BeverageId',
        description: 'Cursor: return the page following this beverage id',
      }),
    },
    resolve: async (_root, args, { userId }) =>
      BeverageQuery.projectedList(userId, {
        mode: args.mode ?? 'all',
        status: args.status ?? 'all',
        sort: args.sort ?? 'updatedAt',
        order: args.order ?? 'desc',
        limit: pageSizeOf(args.limit, { fallback: 40, ceiling: 100 }),
        after: args.after ?? undefined,
        color: args.color ?? undefined,
        beverageType: args.beverageType ?? undefined,
        subtype: args.subtype ?? undefined,
        kind: args.kind ?? undefined,
        unknownLast: args.unknownLast ?? false,
      }),
  }),
)

builder.queryField('beverage', (t) =>
  t.field({
    type: BeverageType,
    nullable: true,
    description:
      'Fetch a single beverage by id, the viewer own or a household member one.\n\n' +
      'Returns null when no such beverage is visible to the viewer.',
    args: {
      id: t.arg({ type: 'BeverageId', required: true, description: 'Id of the beverage to fetch' }),
    },
    resolve: async (_root, { id }, { userId, loaders }, info) => {
      // Start loading selected satellites in parallel with the beverage document
      // itself so opening a wine sheet costs one parallel Firestore round trip
      // instead of two sequential ones. The cellar probe is keyed by (userId, id)
      // so a housemate's wine falls through cleanly to its owner's slot.
      const wanted = selectedFieldNames(info)
      const noop = () => {}
      if (wanted.has('cellar')) void loaders.cellar.load({ id, userId }).catch(noop)
      if (wanted.has('consumption')) void loaders.consumption.load(id).catch(noop)
      if (wanted.has('gift')) void loaders.gift.load(id).catch(noop)
      if (wanted.has('recommendation')) void loaders.recommendation.load(id).catch(noop)
      if (wanted.has('attachments')) void loaders.attachments.load(id).catch(noop)
      if (wanted.has('history')) void loaders.history.load(id).catch(noop)

      const beverage = await BeverageQuery.byIdForViewer(userId, id)
      return beverage === 'not-found' ? null : beverage
    },
  }),
)
