import type { BeverageId } from '~/domain/beverage/types'
import type { UserId } from '~/domain/shared/types'
import * as repository from '~/domain/tasting/infrastructure/repository'

export namespace TastingQuery {
  export const all = async (userId: UserId) => repository.findAllByUser(userId)

  // The viewer's favorited notes only — an indexed query, not a scan-and-filter.
  export const favorites = async (userId: UserId) => repository.findFavoritesByUser(userId)

  // Server-side count and bounded preview of favorites for the dashboard.
  export const favoriteCount = async (userId: UserId) => repository.countFavoritesByUser(userId)
  export const topFavorites = async (userId: UserId, limit: number) =>
    repository.findTopFavoritesByUser(userId, limit)

  // Only notes with a consumedDate — backed by the (userId, consumedDate) index.
  export const consumed = async (userId: UserId) => repository.findConsumedByUser(userId)

  export const byBeverageIds = async (userId: UserId, beverageIds: BeverageId[]) =>
    repository.findManyByBeverageIds(userId, beverageIds)
}
