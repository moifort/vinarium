import { keyBy, sortBy, uniq } from 'lodash-es'
import { labelFamily, shownPrice, wineDetails } from '~/domain/beverage/business-rules'
import { BeverageQuery } from '~/domain/beverage/query'
import type { Beverage, BeverageId } from '~/domain/beverage/types'
import { CellarCol, CellarRow } from '~/domain/cellar/primitives'
import type { CellarId } from '~/domain/cellar/types'
import { HouseholdQuery } from '~/domain/household/query'
import type { CellarScope } from '~/domain/household/types'
import * as repository from '~/domain/journal/infrastructure/repository'
import type {
  JournalEntry,
  JournalEntryId,
  JournalEventActor,
  JournalEventView,
} from '~/domain/journal/types'
import type { UserId } from '~/domain/shared/types'

// Who moved the bottle, as seen by the viewer: their own movements carry no name
// (the UI omits the badge), a housemate's movement carries theirs.
const actorOf = (entry: JournalEntry, viewerId: UserId, scope: CellarScope): JournalEventActor => {
  const isMine = entry.userId === viewerId
  return {
    userId: entry.userId,
    displayName: isMine ? undefined : scope.displayNames.get(entry.userId),
    isMine,
  }
}

export namespace JournalQuery {
  // The household's most recent exit — the dashboard's "last exit" tile. One
  // limit(1) query plus the wine it names, never a journal scan.
  export const latestExit = async (userId: UserId) => {
    const scope = await HouseholdQuery.cellarScope(userId)
    const entry = await repository.findLatestExitForUsers(scope.memberIds)
    if (!entry) return undefined
    const wines = await BeverageQuery.byBeverageIdsForUsers(scope.memberIds, [entry.beverageId])
    return toViews(
      [entry],
      keyBy(wines, ({ id }) => id),
      userId,
      scope,
    )[0]
  }

  // One page of journal events, resumed after the previous page's `endCursor`
  // (or skipped by `offset`, for older clients), of every cellar or of `cellarId`
  // alone. Loads only the page's wines by id.
  export const page = async (
    userId: UserId,
    window: { limit: number; offset?: number; after?: JournalEntryId; cellarId?: CellarId },
  ) => {
    const scope = await HouseholdQuery.cellarScope(userId)
    const { entries, hasMore, endCursor } = await repository.findPageForUsers(
      scope.memberIds,
      window,
    )
    const wines = await BeverageQuery.byBeverageIdsForUsers(
      scope.memberIds,
      uniq(entries.map(({ beverageId }) => beverageId)),
    )
    const items = toViews(
      entries,
      keyBy(wines, ({ id }) => id),
      userId,
      scope,
    )
    return { items, hasMore, endCursor }
  }

  // Raw entries for a page of wines, batched (for the per-request history loader).
  // Runs the journal query in parallel with the household scope lookup instead of
  // waiting 1-2 sequential Firestore round trips — member filtering happens in memory.
  export const entriesByBeverageIds = async (userId: UserId, beverageIds: BeverageId[]) => {
    if (beverageIds.length === 0) return []
    const [scope, entries] = await Promise.all([
      HouseholdQuery.cellarScope(userId),
      repository.findByBeverageIds(beverageIds),
    ])
    const members = new Set(scope.memberIds)
    return entries.filter((entry) => members.has(entry.userId))
  }

  // Raw journal entries (no wine enrichment) — the read half of an account export.
  // Personal by design: an export carries what the user themselves recorded.
  export const allEntries = async (userId: UserId) => repository.findAllByUser(userId)

  // A wine's cellar history as displayable events, most recent first. The entries
  // come from the batched loader and the wine from the parent; only the scope is
  // resolved here, to name the member behind each movement (memoized: no reads).
  export const historyOf = async (viewerId: UserId, wine: Beverage, entries: JournalEntry[]) => {
    const scope = await HouseholdQuery.cellarScope(viewerId)
    const beverageMap = keyBy([wine], ({ id }) => id)
    return sortBy(toViews(entries, beverageMap, viewerId, scope), ({ date }) => -date.getTime())
  }

  // A wine the viewer scanned without placing a bottle, shown as an event dated
  // by its scan: no slot, and always the viewer's own.
  export const scanOf = (wine: Beverage, viewerId: UserId): JournalEventView => ({
    ...wineFields(wine),
    type: 'scan',
    date: wine.createdAt,
    position: '',
    hasSlot: false,
    actor: { userId: viewerId, isMine: true },
  })

  // A wine deleted with its journal left behind has no event to show: skip it
  // rather than fail the whole list.
  const toViews = (
    entries: JournalEntry[],
    beverageMap: Record<string, Beverage>,
    viewerId: UserId,
    scope: CellarScope,
  ): JournalEventView[] =>
    entries
      .filter(({ beverageId }) => beverageMap[beverageId])
      .map((entry) => toView(entry, beverageMap[entry.beverageId], viewerId, scope))

  const toView = (
    entry: JournalEntry,
    wine: Beverage,
    viewerId: UserId,
    scope: CellarScope,
  ): JournalEventView => ({
    ...wineFields(wine),
    type: entry.type,
    date: entry.date,
    position: `${CellarRow.toLabel(entry.row)}${CellarCol.toLabel(entry.col)}`,
    hasSlot: !entry.openCellar,
    cellarId: (entry.openCellar ?? entry.gridCellar)?.id,
    cellarName: (entry.openCellar ?? entry.gridCellar)?.name,
    actor: actorOf(entry, viewerId, scope),
  })

  const wineFields = (wine: Beverage) => ({
    beverageId: wine.id,
    beverageName: wine.name,
    beverageProducer: wine.producer,
    wineBeverageType: wine.beverageType,
    wineSubtype: wine.subtype,
    wineColor: wineDetails(wine)?.color,
    wineVintage: wineDetails(wine)?.vintage,
    wineLabelFamily: labelFamily(wine),
    wineLabelTraits: wine.labelTraits,
    winePrice: shownPrice(wine),
  })
}
