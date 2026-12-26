import type { BeverageId } from '~/domain/beverage/types'
import type { UserId } from '~/domain/shared/types'
import * as repository from '~/domain/tasting/infrastructure/repository'
import type { TastingNote } from '~/domain/tasting/types'

export namespace TastingQuery {
  export const all = async (userId: UserId) => repository.findAllByUser(userId)

  // The viewer's favorited notes only — an indexed query, not a scan-and-filter.
  export const favorites = async (userId: UserId) => repository.findFavoritesByUser(userId)

  // Server-side count and bounded preview of favorites for the dashboard.
  export const favoriteCount = async (userId: UserId) => repository.countFavoritesByUser(userId)
  export const dashboardPages = repository.dashboardPages

  // Only notes with a consumedDate — backed by the (userId, consumedDate) index.
  export const consumed = repository.findConsumedByUser

  // Only notes naming who the bottle was shared with, backed by the (userId, contacts) index.
  export const shared = repository.findSharedByUser

  export const byBeverageIds = async (userId: UserId, beverageIds: BeverageId[]) =>
    repository.findManyByBeverageIds(userId, beverageIds)

  /** Hydrate the per-request tasting cache from a fresh read model so nested
   *  `Beverage.consumption` resolvers cost 0 extra Firestore reads. */
  export const rememberForRequest = (
    userId: UserId,
    beverageIds: readonly BeverageId[],
    notes: readonly TastingNote[],
  ) => repository.rememberKnown(userId, beverageIds, notes)

  /** Everyone's tasting of these bottles: what each household member thought. */
  export const ofEveryoneByBeverageIds = async (beverageIds: BeverageId[]) =>
    repository.findManyByBeverageIdsForAnyone(beverageIds)
}
