import type { BeverageId } from '~/domain/beverage/types'
import { CellarCommand } from '~/domain/cellar/command'
import type { CellarName, NewCellarStorage } from '~/domain/cellar/types'
import { EntitlementQuery } from '~/domain/entitlement/query'
import { GiftCommand } from '~/domain/gift/command'
import type { GiftGiven } from '~/domain/gift/types'
import type { UserId } from '~/domain/shared/types'
import { TastingCommand } from '~/domain/tasting/command'
import type { TastingNote } from '~/domain/tasting/types'
import { atomically } from '~/utils/firestore'

type GiftReason = { type: 'gift'; given: GiftGiven }
type TastingReason = { type: 'tasting' } & Omit<TastingNote, 'beverageId' | 'userId'> & {
    tastingNotes?: string
  }
export type RemovalReason = GiftReason | TastingReason

export namespace CellarUseCase {
  // A second cellar, and every one after, is a Premium feature. Only creating one
  // is gated: a cellar created while subscribed stays usable once Premium lapses,
  // since locking bottles away would hold the user's own data hostage.
  export const createCellar = async (
    userId: UserId,
    name: CellarName,
    storage: NewCellarStorage,
  ) => {
    if ((await EntitlementQuery.planOf(userId)) !== 'premium') return 'premium-required' as const
    return CellarCommand.create(userId, name, storage)
  }

  // The exit and its reason land together or not at all: once the bottle is gone, a
  // retry is refused, so a note that failed on its own would be lost for good.
  export const removeBottle = async (
    actorId: UserId,
    beverageId: BeverageId,
    reason?: RemovalReason,
  ) =>
    await atomically(async (batch) => {
      const result = await CellarCommand.removeBeverage(actorId, beverageId, batch)
      if (result === 'not-in-cellar') return 'not-in-cellar' as const

      if (reason?.type === 'gift') {
        // The owner's wine was given away — the gift record is theirs.
        await GiftCommand.giveTo(result.ownerId, beverageId, reason.given, batch)
      } else if (reason?.type === 'tasting') {
        // A tasting note is always the actor's own, even on a housemate's bottle.
        const { type: _t, ...tasting } = reason
        await TastingCommand.create({ userId: actorId, beverageId, ...tasting }, batch)
      }
      return undefined
    })
}
