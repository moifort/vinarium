import type { Brand } from 'ts-brand'
import type { Count, UserId } from '~/domain/shared/types'

/** The calendar month a quota counts for, `"2026-07"`. The window IS the month:
 *  the counter never resets, the next month simply gets its own document. */
export type QuotaMonth = Brand<string, 'QuotaMonth'>

/** One account's AI consumption for one month. Absent storage means a fresh
 *  month, which reads back as a counter at zero (see the repository).
 *
 *  `paidSearches` counts the web lookups made while Google billed them; absent
 *  in a month whose free searches lasted. `refunds` counts the failed scans that
 *  were given back. */
export type Quota = {
  userId: UserId
  month: QuotaMonth
  scans: Count
  paidSearches?: Count
  refunds?: Count
}

/** Scans granted outside the monthly allowance, as a balance that is drawn down
 *  and never refilled by the calendar. Onboarding granted `scans` until
 *  2026-12-22; the accounts that hold some keep them. `searches` are paid web
 *  lookups, granted once at the first paid yearly period, and `yearlyWelcomedAt`
 *  is what keeps that grant from landing twice.
 *
 *  Absent storage means nothing left, the same way an absent quota reads zero. */
export type ScanCredit = {
  userId: UserId
  scans: Count
  searches?: Count
  yearlyWelcomedAt?: Date
}

/** The web lookups of every account together in one month. Google gives its free
 *  searches to the project, not to an account, so they are counted once: a single
 *  document per month, whose id IS the month. */
export type MonthLookups = {
  month: QuotaMonth
  webLookups?: Count
}

/** What was set aside before a model was called, and from which counters, so that
 *  whatever was not used goes back where it came from. The month is kept: a call
 *  that ends after midnight on the 1st gives back to the month it was taken from. */
export type Reservation = { month: QuotaMonth; monthly: Count; credit: Count }

/** The web lookups set aside for a request. `free` ones fall in Google's free
 *  searches of the project, the others come out of the account. `granted` is how
 *  many may be made, never more than `asked`. `counted` is false when the
 *  project's counter was out of reach. */
export type LookupReservation = Reservation & {
  asked: Count
  granted: Count
  free: Count
  counted: boolean
}
