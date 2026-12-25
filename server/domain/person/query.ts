import { GiftQuery } from '~/domain/gift/query'
import { peopleNamedIn } from '~/domain/person/business-rules'
import { RecommendationQuery } from '~/domain/recommendation/query'
import type { UserId } from '~/domain/shared/types'
import { TastingQuery } from '~/domain/tasting/query'

/** Everyone the user named on a bottle. Costs one query per collection, and only
 *  the documents that can name someone. */
export const known = async (userId: UserId) => {
  const [gifts, recommendations, tastings] = await Promise.all([
    GiftQuery.all(userId),
    RecommendationQuery.all(userId),
    TastingQuery.shared(userId),
  ])
  return peopleNamedIn(gifts, recommendations, tastings)
}
