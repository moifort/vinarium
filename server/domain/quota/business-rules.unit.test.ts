import { describe, expect, it } from 'bun:test'
import {
  exhausted,
  freeLookupsLeft,
  freshQuota,
  googleStillFree,
  limitOf,
  lookupsFromMonth,
  MONTHLY_REFUNDS,
  monthlyRemaining,
  monthOf,
  noCredit,
  PREMIUM_MONTHLY_SCANS,
  refundable,
  refunded,
  renewsOn,
  scansFromMonth,
  totalRemaining,
  unusedLookups,
  withGrantedScans,
  withScans,
} from '~/domain/quota/business-rules'
import { QuotaMonth } from '~/domain/quota/primitives'
import { Count, UserId } from '~/domain/shared/primitives'

const quotaOf = (scans: number) => ({
  ...freshQuota(UserId('u1'), QuotaMonth('2026-07')),
  scans: Count(scans),
})

const creditOf = (scans: number) => ({ ...noCredit(UserId('u1')), scans: Count(scans) })

const empty = noCredit(UserId('u1'))

describe('the month a scan counts against', () => {
  it('is the calendar month in UTC, so the window never moves with the caller', () => {
    expect(monthOf(new Date('2026-07-21T12:00:00.000Z')) as string).toBe('2026-07')
    expect(monthOf(new Date('2026-01-01T00:00:00.000Z')) as string).toBe('2026-01')
    expect(monthOf(new Date('2026-12-31T23:59:59.000Z')) as string).toBe('2026-12')
  })

  it('renews at midnight UTC on the 1st of the next month', () => {
    expect(renewsOn(QuotaMonth('2026-07'))).toEqual(new Date('2026-08-01T00:00:00.000Z'))
  })

  it('rolls December over into the next year', () => {
    expect(renewsOn(QuotaMonth('2026-12'))).toEqual(new Date('2027-01-01T00:00:00.000Z'))
  })
})

describe('what a plan allows in a month', () => {
  it('gives nothing without a plan', () => {
    expect(limitOf('none')).toBe(Count(0))
  })

  it('leaves a subscriber a the anti-abuse ceiling', () => {
    expect(limitOf('premium')).toBe(PREMIUM_MONTHLY_SCANS)
  })
})

describe('what is left this month', () => {
  it('starts at the full allowance', () => {
    expect(monthlyRemaining('premium', quotaOf(0))).toBe(PREMIUM_MONTHLY_SCANS)
  })

  it('goes down with each scan spent', () => {
    expect(monthlyRemaining('premium', quotaOf(2))).toBe(Count(PREMIUM_MONTHLY_SCANS - 2))
  })

  it('reads as zero rather than as a debt when the limit was lowered under the counter', () => {
    expect(monthlyRemaining('premium', quotaOf(PREMIUM_MONTHLY_SCANS + 10))).toBe(Count(0))
    expect(monthlyRemaining('none', quotaOf(3))).toBe(Count(0))
  })

  it('reads as nothing left when the account was never granted any', () => {
    expect(empty.scans).toBe(Count(0))
  })
})

describe('everything that can still be scanned', () => {
  it('adds the granted scans to the month', () => {
    expect(totalRemaining('premium', quotaOf(0), creditOf(20))).toBe(
      Count(PREMIUM_MONTHLY_SCANS + 20),
    )
  })

  it('is only the grant once the month is spent', () => {
    expect(totalRemaining('premium', quotaOf(PREMIUM_MONTHLY_SCANS), creditOf(20))).toBe(Count(20))
  })

  it('is nothing without a plan, granted scans included: they wait for a subscription', () => {
    expect(totalRemaining('none', quotaOf(0), creditOf(20))).toBe(Count(0))
  })
})

describe('which counter the next scans come out of', () => {
  it('is the month while it still has room, so the one-off grant is not burned', () => {
    expect(scansFromMonth('premium', quotaOf(0), Count(2))).toBe(Count(2))
  })

  it('is the month for what it still holds only', () => {
    expect(scansFromMonth('premium', quotaOf(PREMIUM_MONTHLY_SCANS - 1), Count(3))).toBe(Count(1))
    expect(scansFromMonth('premium', quotaOf(PREMIUM_MONTHLY_SCANS), Count(1))).toBe(Count(0))
  })
})

describe('whether a scan is refused', () => {
  it('is always without a plan, whatever was granted', () => {
    expect(exhausted('none', quotaOf(0), empty)).toBe(true)
    expect(exhausted('none', quotaOf(0), creditOf(20))).toBe(true)
  })

  it('is not while a subscriber has a scan left in the month', () => {
    expect(exhausted('premium', quotaOf(PREMIUM_MONTHLY_SCANS - 1), empty)).toBe(false)
  })

  it('is not while granted scans are left, however spent the month is', () => {
    expect(exhausted('premium', quotaOf(PREMIUM_MONTHLY_SCANS), creditOf(1))).toBe(false)
  })

  it('is for a subscriber past the abuse ceiling', () => {
    expect(exhausted('premium', quotaOf(PREMIUM_MONTHLY_SCANS), empty)).toBe(true)
  })
})

describe('spending scans and giving them back', () => {
  it('moves the counter and leaves the rest alone', () => {
    expect(withScans(quotaOf(2), 1)).toEqual(quotaOf(3))
    expect(withScans(quotaOf(2), -1)).toEqual(quotaOf(1))
  })

  it('moves the granted balance', () => {
    expect(withGrantedScans(creditOf(20), -1)).toEqual(creditOf(19))
    expect(withGrantedScans(creditOf(19), 1)).toEqual(creditOf(20))
  })

  it('never draws a counter below zero', () => {
    expect(withScans(quotaOf(0), -1)).toEqual(quotaOf(0))
    expect(withGrantedScans(creditOf(0), -1)).toEqual(creditOf(0))
  })

  it('counts a refund, and stops at the refunds of a month', () => {
    expect(refunded(quotaOf(2), 1)).toEqual({ ...quotaOf(1), refunds: Count(1) })
    expect(refundable(quotaOf(2))).toBe(true)
    expect(refundable({ ...quotaOf(2), refunds: MONTHLY_REFUNDS })).toBe(false)
  })
})

describe('the free searches Google gives the project each month', () => {
  it('last until its lookups come close to the five thousand searches they make', () => {
    expect(googleStillFree(Count(0))).toBe(true)
    expect(googleStillFree(Count(899))).toBe(true)
    expect(googleStillFree(Count(900))).toBe(false)
    expect(freeLookupsLeft(Count(898))).toBe(2)
    expect(freeLookupsLeft(Count(950))).toBe(0)
  })
})

describe('the billed web lookups', () => {
  it('come out of the thirty of the month, for what is left of them', () => {
    expect(lookupsFromMonth('premium', quotaOf(0), Count(31))).toBe(Count(30))
    expect(lookupsFromMonth('premium', { ...quotaOf(0), paidSearches: Count(28) }, Count(5))).toBe(
      Count(2),
    )
  })

  it('are none without a plan', () => {
    expect(lookupsFromMonth('none', quotaOf(0), Count(1))).toBe(Count(0))
  })

  it('go back to the balance, then to the month, when they were not made', () => {
    const reservation = {
      month: QuotaMonth('2026-07'),
      asked: Count(6),
      granted: Count(6),
      free: Count(1),
      monthly: Count(3),
      credit: Count(2),
      counted: true,
    }
    expect(unusedLookups(reservation, 6)).toEqual({ monthly: 0, credit: 0 })
    expect(unusedLookups(reservation, 5)).toEqual({ monthly: 0, credit: 1 })
    expect(unusedLookups(reservation, 2)).toEqual({ monthly: 2, credit: 2 })
    expect(unusedLookups(reservation, 0)).toEqual({ monthly: 3, credit: 2 })
  })
})
