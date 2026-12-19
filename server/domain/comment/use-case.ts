import { BeverageQuery } from '~/domain/beverage/query'
import type { BeverageId } from '~/domain/beverage/types'
import * as CommentCommand from '~/domain/comment/command'
import type { CommentText } from '~/domain/comment/types'
import type { UserId } from '~/domain/shared/types'

/** Anyone who sees the bottle writes in its thread: its owner, and a housemate
 *  looking at it in the shared cellar. */
export const post = async (userId: UserId, beverageId: BeverageId, text: CommentText) => {
  const beverage = await BeverageQuery.byIdForViewer(userId, beverageId)
  if (beverage === 'not-found') return 'beverage-not-found' as const
  return await CommentCommand.post(userId, beverageId, text)
}
