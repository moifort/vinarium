import type { Comment, Opinion } from '~/domain/comment/types'
import type { UserId } from '~/domain/shared/types'
import type { TastingNote } from '~/domain/tasting/types'

/**
 * What each person thinks of one bottle: their comment, their stars and their
 * heart, oldest first. Someone who said nothing (a tasting with neither stars,
 * heart nor comment) is left out. An opinion without a date closes the list.
 */
export const opinionsOf = (comments: Comment[], tastings: TastingNote[]): Opinion[] => {
  const byUser = new Map<UserId, Opinion>()
  const opinionOf = (userId: UserId) => {
    const existing = byUser.get(userId)
    if (existing) return existing
    const created: Opinion = { userId, favorite: false }
    byUser.set(userId, created)
    return created
  }
  for (const tasting of tastings) {
    if (tasting.rating === undefined && !tasting.favorite) continue
    const opinion = opinionOf(tasting.userId)
    opinion.rating = tasting.rating
    opinion.favorite = tasting.favorite === true
    opinion.saidAt ??= tasting.consumedDate
  }
  for (const comment of comments) {
    const opinion = opinionOf(comment.userId)
    opinion.comment = comment
    opinion.saidAt = comment.createdAt
  }
  return [...byUser.values()].sort((a, b) => {
    if (a.saidAt && b.saidAt) return a.saidAt.getTime() - b.saidAt.getTime()
    if (a.saidAt) return -1
    if (b.saidAt) return 1
    return a.userId < b.userId ? -1 : 1
  })
}
