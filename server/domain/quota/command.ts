import { match } from 'ts-pattern'
import {
  consumed,
  consumedCredit,
  debitFor,
  monthOf,
  searchDebitFor,
  searched,
  searchedOnCredit,
  withYearlyWelcome,
} from '~/domain/quota/business-rules'
import * as repository from '~/domain/quota/infrastructure/repository'
import type { ScanDebit } from '~/domain/quota/types'
import type { Plan, UserId } from '~/domain/shared/types'
import { createLogger } from '~/system/logger'

const logger = createLogger('quota')

export namespace QuotaCommand {
  // Write down one scan that actually happened, against whichever counter owes
  // it. Called AFTER Gemini answered, never before: a failed scan must not cost
  // anyone a quota, and a refused request never reaches this point. Each counter
  // increments in its own transaction — two scans finishing together must count
  // two, and a plain read-then-set counted one.
  //
  // Returns what was debited, so the caller can tell a spent month from a spent
  // grant without reading the counters back.
  export const record = async (userId: UserId, plan: Plan): Promise<ScanDebit> => {
    const [quota, credit] = await Promise.all([
      repository.findBy(userId, monthOf(new Date())),
      repository.findCredit(userId),
    ])
    const debit = debitFor(plan, quota, credit)
    return (
      match(debit)
        .with({ on: 'monthly' }, async (debit) => {
          await repository.consume(userId, monthOf(new Date()), consumed)
          return debit
        })
        .with({ on: 'credit' }, async (debit) => {
          await repository.reviseCredit(userId, consumedCredit)
          return debit
        })
        // Nothing left to debit. Unreachable through the scan gate, which refuses
        // the request first; recorded as a no-op rather than an error so a race
        // between two last scans never fails the one that already got its answer.
        .with({ on: 'nothing' }, async (debit) => debit)
        .exhaustive()
    )
  }

  // Write down one web lookup Google billed, once it was made. Same counters and
  // same order as a scan: the month, then the balance.
  export const recordPaidSearch = async (userId: UserId, plan: Plan): Promise<ScanDebit> => {
    const month = monthOf(new Date())
    const [quota, credit] = await Promise.all([
      repository.findBy(userId, month),
      repository.findCredit(userId),
    ])
    const debit = searchDebitFor(plan, quota, credit)
    if (debit.on === 'monthly') await repository.consume(userId, month, searched)
    if (debit.on === 'credit') await repository.reviseCredit(userId, searchedOnCredit)
    return debit
  }

  // Count the web lookups just made against the free searches Google gives the
  // project each month, whoever made them. A count that fails never fails the work
  // the lookups were made for: their answer is already here and already paid.
  export const recordLookups = async (lookups: number): Promise<void> => {
    try {
      await repository.countLookups(monthOf(new Date()), lookups)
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
