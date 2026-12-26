import type { BeverageId } from '~/domain/beverage/types'
import * as repository from '~/domain/recommendation/infrastructure/repository'
import type { Recommendation } from '~/domain/recommendation/types'
import type { UserId } from '~/domain/shared/types'

export namespace RecommendationQuery {
  export const all = async (userId: UserId) => repository.findAllByUser(userId)

  // Batch lookup by document id: single wines use a keyed doc read, pages use
  // `documentId() in` chunks of 30 (only billing existing recommendations,
  // never scanning the whole collection).
  export const byBeverageIds = async (userId: UserId, beverageIds: BeverageId[]) =>
    repository.findManyByBeverageIds(userId, beverageIds)

  export const rememberForRequest = (
    userId: UserId,
    beverageIds: readonly BeverageId[],
    recommendations: readonly Recommendation[],
  ) => repository.rememberKnown(userId, beverageIds, recommendations)
}
