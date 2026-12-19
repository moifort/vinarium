import { BeverageQuery } from '~/domain/beverage/query'
import type { BeverageId } from '~/domain/beverage/types'
import * as CommentCommand from '~/domain/comment/command'
import type { CommentText } from '~/domain/comment/types'
import type { UserId } from '~/domain/shared/types'

/** Anyone who sees the bottle says what they think of it: its owner, and a
 *  housemate looking at it in the shared cellar. Returns the bottle. */
export const set = async (
  userId: UserId,
  beverageId: BeverageId,
  text: CommentText | undefined,
) => {
  const beverage = await BeverageQuery.byIdForViewer(userId, beverageId)
  if (beverage === 'not-found') return 'beverage-not-found' as const
  await CommentCommand.set(userId, beverageId, text)
  return beverage
}
