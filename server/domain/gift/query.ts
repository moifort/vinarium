import type { BeverageId } from '~/domain/beverage/types'
import * as repository from '~/domain/gift/infrastructure/repository'
import type { Gift } from '~/domain/gift/types'
import type { UserId } from '~/domain/shared/types'

export namespace GiftQuery {
  export const all = async (userId: UserId) => repository.findAllByUser(userId)

  export const byBeverage = async (userId: UserId, beverageId: BeverageId) =>
    repository.findBy(userId, beverageId)

  // Batch lookup by document id: single wines use a keyed doc read, pages use
  // `documentId() in` chunks of 30 (only billing existing gifts, never scanning
  // the whole collection).
  export const byBeverageIds = async (userId: UserId, beverageIds: BeverageId[]) =>
    repository.findManyByBeverageIds(userId, beverageIds)

  export const rememberForRequest = (
    userId: UserId,
    beverageIds: readonly BeverageId[],
    gifts: readonly Gift[],
  ) => repository.rememberKnown(userId, beverageIds, gifts)
}
