import { googleStillFree, monthOf } from '~/domain/quota/business-rules'
import * as repository from '~/domain/quota/infrastructure/repository'
import type { Quota, ScanCredit } from '~/domain/quota/types'
import type { UserId } from '~/domain/shared/types'
import { createLogger } from '~/system/logger'

const logger = createLogger('quota')

export namespace QuotaQuery {
  // What this account has spent in the month it is currently living in. Never
  // absent: a month nobody has touched reads back at zero.
  export const ofCurrentMonth = (userId: UserId): Promise<Quota> =>
    repository.findBy(userId, monthOf(new Date()))

  // The scans this account still holds outside the month. Never absent either:
  // an account that was never granted any reads back at zero.
  export const creditOf = (userId: UserId): Promise<ScanCredit> => repository.findCredit(userId)

  // Whether a web lookup made now still falls in Google's free searches of the
  // month. One document read. A counter that cannot be read answers no, so the
  // lookup is metered rather than given away.
  export const freeSearchesLeft = async (): Promise<boolean> => {
    try {
      return googleStillFree(await repository.findLookups(monthOf(new Date())))
    } catch (error) {
      logger.warn('web lookups of the month not read', { error })
      return false
    }
  }
}
