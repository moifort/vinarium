import {
  freeLookupsLeft,
  lookupsFromMonth,
  monthOf,
  refundable,
  refunded,
  scansFromMonth,
  unusedLookups,
  withGrantedScans,
  withGrantedSearches,
  withPaidSearches,
  withScans,
  withYearlyWelcome,
} from '~/domain/quota/business-rules'
import * as repository from '~/domain/quota/infrastructure/repository'
import type { LookupReservation, Reservation } from '~/domain/quota/types'
import { Count } from '~/domain/shared/primitives'
import type { Count as CountType, Plan, UserId } from '~/domain/shared/types'
import { createLogger } from '~/system/logger'

const logger = createLogger('quota')

export namespace QuotaCommand {
  // Set scans aside before the model is called: all of them, or none. Each counter
  // is read and written in its own transaction, so requests landing together share
  // what is left instead of each seeing all of it. The month goes first, then the
  // granted balance. What turns out to cost nothing is given back afterwards.
  export const reserveScans = async (
    userId: UserId,
    plan: Plan,
    scans: number,
  ): Promise<Reservation | 'exhausted'> => {
    if (plan === 'none') return 'exhausted'
    const month = monthOf(new Date())
    let monthly = Count(0)
    await repository.reviseQuota(userId, month, (quota) => {
      monthly = scansFromMonth(plan, quota, Count(scans))
      return monthly > 0 ? withScans(quota, monthly) : quota
    })
    const missing = scans - monthly
    if (missing === 0) return { month, monthly, credit: Count(0) }

    let held = false
    await repository.reviseCredit(userId, (credit) => {
      held = credit.scans >= missing
      return held ? withGrantedScans(credit, -missing) : credit
    })
    if (held) return { month, monthly, credit: Count(missing) }
    await releaseScans(userId, { month, monthly, credit: Count(0) })
    return 'exhausted'
  }

  // Give back scans that cost nothing: a cached answer, a request refused before
  // the model was reached.
  export const releaseScans = async (
    userId: UserId,
    { month, monthly, credit }: Reservation,
  ): Promise<void> => {
    if (monthly > 0)
      await repository.reviseQuota(userId, month, (quota) => withScans(quota, -monthly))
    if (credit > 0)
      await repository.reviseCredit(userId, (balance) => withGrantedScans(balance, credit))
  }

  // Give back the scans of a call that failed, as long as the month has refunds
  // left. Says whether it did.
  export const refundScans = async (
    userId: UserId,
    { month, monthly, credit }: Reservation,
  ): Promise<boolean> => {
    let given = false
    await repository.reviseQuota(userId, month, (quota) => {
      given = refundable(quota)
      return given ? refunded(quota, monthly) : quota
    })
    if (given && credit > 0)
      await repository.reviseCredit(userId, (balance) => withGrantedScans(balance, credit))
    return given
  }

  // Set web lookups aside before they are made: the project's free ones, then the
  // account's month, then its balance. Fewer than asked may be granted, down to
  // none: the bottle is then read without the web, never refused. A project
  // counter out of reach bills the lookups rather than giving them away.
  export const reserveLookups = async (
    userId: UserId,
    plan: Plan,
    lookups: number,
  ): Promise<LookupReservation> => {
    const month = monthOf(new Date())
    const asked = Count(plan === 'none' ? 0 : lookups)
    const none = { month, asked, granted: Count(0), free: Count(0), counted: true }
    if (asked === 0) return { ...none, monthly: Count(0), credit: Count(0) }

    const { free, counted } = await freeLookupsFor(month, asked)
    const billed = Count(asked - free)
    let monthly = Count(0)
    let credit = Count(0)
    if (billed > 0)
      await repository.reviseQuota(userId, month, (quota) => {
        monthly = lookupsFromMonth(plan, quota, billed)
        return monthly > 0 ? withPaidSearches(quota, monthly) : quota
      })
    if (billed > monthly)
      await repository.reviseCredit(userId, (balance) => {
        credit = Count(Math.min(billed - monthly, balance.searches ?? 0))
        return credit > 0 ? withGrantedSearches(balance, -credit) : balance
      })
    return { month, asked, granted: Count(free + monthly + credit), free, monthly, credit, counted }
  }

  const freeLookupsFor = async (month: LookupReservation['month'], asked: CountType) => {
    try {
      const before = await repository.reserveLookups(month, asked)
      return { free: Count(Math.min(asked, freeLookupsLeft(before))), counted: true }
    } catch (error) {
      logger.warn('web lookups of the month not read', { error })
      return { free: Count(0), counted: false }
    }
  }

  // Close a reservation once it is known how many lookups were made: the others go
  // back to the counters they came from.
  export const settleLookups = async (
    userId: UserId,
    reservation: LookupReservation,
    made: number,
  ): Promise<void> => {
    const { month, asked, counted } = reservation
    const uncounted = counted ? made - asked : made
    if (uncounted !== 0) await recordLookups(uncounted, month)
    const { monthly, credit } = unusedLookups(reservation, made)
    if (monthly > 0)
      await repository.reviseQuota(userId, month, (quota) => withPaidSearches(quota, -monthly))
    if (credit > 0)
      await repository.reviseCredit(userId, (balance) => withGrantedSearches(balance, credit))
  }

  // Count the web lookups just made against the free searches Google gives the
  // project each month, whoever made them. A count that fails never fails the work
  // the lookups were made for: their answer is already here and already paid.
  // Negative, it takes back what was set aside and not made.
  export const recordLookups = async (
    lookups: number,
    month = monthOf(new Date()),
  ): Promise<void> => {
    try {
      await repository.countLookups(month, lookups)
    } catch (error) {
      logger.warn('web lookups of the month not counted', { error, lookups })
    }
  }

  // Hand an account paying its first year the lookups to stock its cellar. Safe
  // to call on every sync: only the first one lands.
  export const grantYearlyWelcome = async (userId: UserId): Promise<void> => {
    const { yearlyWelcomedAt } = await repository.findCredit(userId)
    if (yearlyWelcomedAt) return
    await repository.reviseCredit(userId, (credit) => withYearlyWelcome(credit, new Date()))
  }

  // Erase the account's monthly scan counters and its granted balance (account
  // deletion).
  export const deleteAllForUser = async (userId: UserId) => {
    await repository.removeAllByUser(userId)
  }
}
