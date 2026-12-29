import { match } from 'ts-pattern'
import { QuotaMonth as toQuotaMonth } from '~/domain/quota/primitives'
import type { LookupReservation, Quota, QuotaMonth, ScanCredit } from '~/domain/quota/types'
import { Count } from '~/domain/shared/primitives'
import type { Count as CountType, Plan, UserId } from '~/domain/shared/types'

// A subscriber is not metered in what the app shows, but no single account may cost more
// than it pays: past this, a month's scans are refused as abuse rather than served at a
// loss. Since 2026-12-22 the yearly plan sells at 34.99 EUR and nets ~2.07 EUR a month after
// VAT and the store's 15%; 300 scans at ~0.0046 EUR (Gemini 3.6 Flash vision + 3.5
// Flash-Lite grounded search, inside the month's free Google searches) cost ~1.38 EUR, two
// thirds of it. Past the free searches the web lookup is what costs, and it has a ceiling of
// its own below. See docs/freemium-economics.md.
export const PREMIUM_MONTHLY_SCANS: CountType = Count(300)

// How many web lookups a month an account may make once Google bills them, that is once the
// project's 5,000 free searches of the month are spent. Until then a lookup spends nothing.
// Thirty at ~0.05 EUR is 1.50 EUR, under the 2.07 EUR the yearly plan nets a month. Past it a
// label is still read, without its price and drinking window: never refused.
const MONTHLY_PAID_SEARCHES: Record<Plan, number> = {
  none: 0,
  premium: 30,
}

// Paid lookups handed once, at the first paid yearly period, to stock a whole cellar: 5 EUR
// at most, a fifth of what a first year nets. A monthly subscription earns none: a month nets
// 3.53 EUR, which they could spend before it was paid.
export const YEARLY_WELCOME_SEARCHES: CountType = Count(100)

// The month a moment belongs to, `"2026-07"`. UTC on purpose: the window must not
// move with the caller's timezone, and someone scanning near midnight on the 1st
// is a rounding question nobody will ever ask.
export const monthOf = (moment: Date): QuotaMonth =>
  toQuotaMonth(`${moment.getUTCFullYear()}-${String(moment.getUTCMonth() + 1).padStart(2, '0')}`)

// When the counter goes back to zero: midnight UTC on the 1st of the next month.
// `Date.UTC` rolls December over to January on its own.
export const renewsOn = (month: QuotaMonth): Date => {
  const [year, index] = (month as string).split('-').map(Number)
  return new Date(Date.UTC(year as number, index as number, 1))
}

// A month nobody has spent anything in yet — what an absent document means.
export const freshQuota = (userId: UserId, month: QuotaMonth): Quota => ({
  userId,
  month,
  scans: Count(0),
})

// An account holding no granted scans — what an absent document means.
export const noCredit = (userId: UserId): ScanCredit => ({ userId, scans: Count(0) })

// How many scans the plan allows per month.
export const limitOf = (plan: Plan): CountType =>
  match(plan)
    .with('premium', () => PREMIUM_MONTHLY_SCANS)
    .with('none', () => Count(0))
    .exhaustive()

// What is left of the month's allowance. Never negative: a limit lowered under an
// already-spent counter reads as zero, not as a debt.
export const monthlyRemaining = (plan: Plan, quota: Quota): CountType =>
  Count(Math.max(0, limitOf(plan) - quota.scans))

// Everything the account can still scan: the month plus what it was granted. Nothing without
// a plan: the scans an account was granted wait for its subscription, and the gate refuses at
// zero, so a gauge must not show them as available.
export const totalRemaining = (plan: Plan, quota: Quota, credit: ScanCredit): CountType =>
  plan === 'none' ? Count(0) : Count(monthlyRemaining(plan, quota) + credit.scans)

// Nothing a scan may be taken from: no plan, or nothing left anywhere.
export const exhausted = (plan: Plan, quota: Quota, credit: ScanCredit): boolean =>
  totalRemaining(plan, quota, credit) === 0

// How many of the scans asked the month can hold. The month goes first because it refills on
// the 1st and the grant never does: spending the grant while the month still had room would
// quietly burn a one-off.
export const scansFromMonth = (plan: Plan, quota: Quota, asked: CountType): CountType =>
  Count(Math.min(asked, monthlyRemaining(plan, quota)))

// The month with scans added, or given back when negative. Floored at zero.
export const withScans = (quota: Quota, scans: number): Quota => ({
  ...quota,
  scans: Count(Math.max(0, quota.scans + scans)),
})

// The granted balance with scans added, or taken when negative. Floored at zero: a balance
// drawn down must never read back as a debt.
export const withGrantedScans = (credit: ScanCredit, scans: number): ScanCredit => ({
  ...credit,
  scans: Count(Math.max(0, credit.scans + scans)),
})

// A failed scan costs nothing, up to this many a month: a call that fails may still have been
// billed, and nobody meets thirty failures in a month of ordinary use.
export const MONTHLY_REFUNDS: CountType = Count(30)

export const refundable = (quota: Quota): boolean => (quota.refunds ?? 0) < MONTHLY_REFUNDS

export const refunded = (quota: Quota, scans: number): Quota => ({
  ...withScans(quota, -scans),
  refunds: Count((quota.refunds ?? 0) + 1),
})

// Google bills no search until the month's 5,000th, all accounts together. One lookup makes
// about five, measured on Boukin's bill for the same grounded call, and the margin absorbs
// that average.
const FREE_SEARCHES = 5000
const SEARCHES_PER_LOOKUP = 5
const FREE_SEARCHES_MARGIN = 500

// How many more lookups the project can make this month before Google bills them.
export const freeLookupsLeft = (webLookups: CountType): number =>
  Math.max(0, Math.ceil((FREE_SEARCHES - FREE_SEARCHES_MARGIN) / SEARCHES_PER_LOOKUP - webLookups))

export const googleStillFree = (webLookups: CountType): boolean => freeLookupsLeft(webLookups) > 0

// How many of the paid lookups asked the month can hold: the month first, as for a scan.
export const lookupsFromMonth = (plan: Plan, quota: Quota, asked: CountType): CountType =>
  Count(Math.min(asked, Math.max(0, MONTHLY_PAID_SEARCHES[plan] - (quota.paidSearches ?? 0))))

export const withPaidSearches = (quota: Quota, lookups: number): Quota => ({
  ...quota,
  paidSearches: Count(Math.max(0, (quota.paidSearches ?? 0) + lookups)),
})

export const withGrantedSearches = (credit: ScanCredit, lookups: number): ScanCredit => ({
  ...credit,
  searches: Count(Math.max(0, (credit.searches ?? 0) + lookups)),
})

// What a reservation gives back once `made` lookups were made: the free ones are used first,
// then the month, then the balance.
export const unusedLookups = (
  { free, monthly, credit }: LookupReservation,
  made: number,
): { monthly: number; credit: number } => {
  const paid = Math.max(0, made - free)
  return {
    monthly: Math.max(0, monthly - paid),
    credit: Math.max(0, credit - Math.max(0, paid - monthly)),
  }
}

// The balance once the yearly welcome is handed. Handed already, it comes back unchanged:
// renewing, cancelling and subscribing again never hand it twice.
export const withYearlyWelcome = (credit: ScanCredit, now: Date): ScanCredit =>
  credit.yearlyWelcomedAt
    ? credit
    : {
        ...credit,
        searches: Count((credit.searches ?? 0) + YEARLY_WELCOME_SEARCHES),
        yearlyWelcomedAt: now,
      }
