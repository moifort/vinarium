import { beforeEach, describe, expect, mock, test } from 'bun:test'
import type { UserId } from '~/domain/shared/types'
import { fakeDb, resetFakeFirestore } from '~/test/fake-firestore'

mock.module('~/system/firebase', () => ({ db: fakeDb }))

const { monthOf, PREMIUM_MONTHLY_SCANS } = await import('~/domain/quota/business-rules')
const { QuotaCommand } = await import('~/domain/quota/command')
const { QuotaQuery } = await import('~/domain/quota/query')

const user = (id: string) => id as UserId

let fake = resetFakeFirestore()

beforeEach(() => {
  fake = resetFakeFirestore()
})

const reserve = (userId: UserId) => QuotaCommand.reserveScans(userId, 'premium', 1)

const spend = (userId: UserId, times: number) =>
  Promise.all(Array.from({ length: times }, () => reserve(userId)))

// A balance as onboarding granted it until 2026-12-22; the accounts that hold one keep it.
const GRANTED = 20
const grant = (userId: UserId) => fake.seed('ai-credits', userId, { userId, scans: GRANTED })

describe('recording a scan', () => {
  test('starts a never-touched month at zero and counts the first scan', async () => {
    expect((await QuotaQuery.ofCurrentMonth(user('u1'))).scans as number).toBe(0)

    await reserve(user('u1'))

    expect((await QuotaQuery.ofCurrentMonth(user('u1'))).scans as number).toBe(1)
  })

  test('counts every scan that lands together, rather than losing one to a stale read', async () => {
    await spend(user('u1'), 3)

    expect((await QuotaQuery.ofCurrentMonth(user('u1'))).scans as number).toBe(3)
  })

  test('reads and writes the counter in one transaction, never as a bare set', async () => {
    await reserve(user('u1'))

    expect(fake.transactions).toHaveLength(1)
    expect(fake.directWrites).toHaveLength(0)
  })

  test('keeps one account out of another account s counter', async () => {
    await reserve(user('u1'))
    await reserve(user('u2'))
    await reserve(user('u2'))

    expect((await QuotaQuery.ofCurrentMonth(user('u1'))).scans as number).toBe(1)
    expect((await QuotaQuery.ofCurrentMonth(user('u2'))).scans as number).toBe(2)
  })
})

describe('which counter a scan is taken from', () => {
  test('spends the month first, leaving the granted scans untouched', async () => {
    grant(user('u1'))

    expect(await reserve(user('u1'))).toMatchObject({ monthly: 1, credit: 0 })
    expect((await QuotaQuery.creditOf(user('u1'))).scans as number).toBe(GRANTED)
  })

  test('falls back to the granted scans once the month is spent', async () => {
    grant(user('u1'))
    await spend(user('u1'), PREMIUM_MONTHLY_SCANS)

    expect(await reserve(user('u1'))).toMatchObject({ monthly: 0, credit: 1 })
    expect((await QuotaQuery.creditOf(user('u1'))).scans as number).toBe(GRANTED - 1)
    // The month stops where its limit is: the grant absorbs the overflow.
    expect((await QuotaQuery.ofCurrentMonth(user('u1'))).scans as number).toBe(
      PREMIUM_MONTHLY_SCANS,
    )
  })

  test('debits nothing once both are empty', async () => {
    await spend(user('u1'), PREMIUM_MONTHLY_SCANS)

    expect(await reserve(user('u1'))).toBe('exhausted')
    expect((await QuotaQuery.ofCurrentMonth(user('u1'))).scans as number).toBe(
      PREMIUM_MONTHLY_SCANS,
    )
  })

  test('draws the granted balance down one scan at a time, whatever lands together', async () => {
    grant(user('u1'))
    await spend(user('u1'), PREMIUM_MONTHLY_SCANS)
    await spend(user('u1'), 3)

    expect((await QuotaQuery.creditOf(user('u1'))).scans as number).toBe(GRANTED - 3)
  })
})

describe('the granted balance', () => {
  test('reads as nothing left for an account that was never granted any', async () => {
    expect((await QuotaQuery.creditOf(user('u1'))).scans as number).toBe(0)
  })
})

describe('reading the allowance', () => {
  test('costs one document read per counter, however many times it is asked', async () => {
    await QuotaQuery.ofCurrentMonth(user('u1'))
    await QuotaQuery.ofCurrentMonth(user('u1'))
    await QuotaQuery.creditOf(user('u1'))
    await QuotaQuery.creditOf(user('u1'))

    // The month by id, under the id and its legacy one until migration 0011 has
    // run (a single query billed like the keyed read it replaces); the balance
    // by key.
    expect(fake.docReads).toBe(1)
    expect(fake.queryReads).toBe(1)
  })

  test('sees a scan recorded earlier in the same request', async () => {
    await QuotaQuery.ofCurrentMonth(user('u1'))
    await reserve(user('u1'))

    expect((await QuotaQuery.ofCurrentMonth(user('u1'))).scans as number).toBe(1)
  })

  test('sees a granted scan spent earlier in the same request', async () => {
    grant(user('u1'))
    await spend(user('u1'), PREMIUM_MONTHLY_SCANS)
    await QuotaQuery.creditOf(user('u1'))

    await reserve(user('u1'))

    expect((await QuotaQuery.creditOf(user('u1'))).scans as number).toBe(GRANTED - 1)
  })
})

describe('giving scans back', () => {
  test('returns each to the counter it came from', async () => {
    grant(user('u1'))
    await spend(user('u1'), PREMIUM_MONTHLY_SCANS - 1)
    const scans = await QuotaCommand.reserveScans(user('u1'), 'premium', 3)
    if (scans === 'exhausted') throw new Error('expected a reservation')
    expect(scans).toMatchObject({ monthly: 1, credit: 2 })

    await QuotaCommand.releaseScans(user('u1'), scans)

    expect((await QuotaQuery.creditOf(user('u1'))).scans as number).toBe(GRANTED)
    expect((await QuotaQuery.ofCurrentMonth(user('u1'))).scans as number).toBe(
      PREMIUM_MONTHLY_SCANS - 1,
    )
  })

  test('takes none when fewer are left than asked', async () => {
    await spend(user('u1'), PREMIUM_MONTHLY_SCANS - 1)

    expect(await QuotaCommand.reserveScans(user('u1'), 'premium', 2)).toBe('exhausted')
    expect((await QuotaQuery.ofCurrentMonth(user('u1'))).scans as number).toBe(
      PREMIUM_MONTHLY_SCANS - 1,
    )
  })
})

describe('setting aside web lookups Google bills', () => {
  const lookUp = (lookups: number) => QuotaCommand.reserveLookups(user('u1'), 'premium', lookups)

  beforeEach(() => {
    const month = monthOf(new Date())
    fake.seed('ai-usage', month, { month, webLookups: 900 })
  })

  test('spends the month, then the yearly welcome, then nothing', async () => {
    await QuotaCommand.grantYearlyWelcome(user('u1'))

    expect(await lookUp(30)).toMatchObject({ granted: 30, monthly: 30, credit: 0 })
    expect(await lookUp(1)).toMatchObject({ granted: 1, monthly: 0, credit: 1 })
    expect((await QuotaQuery.ofCurrentMonth(user('u1'))).paidSearches as number).toBe(30)
    expect((await QuotaQuery.creditOf(user('u1'))).searches as number).toBe(99)
    expect(await lookUp(100)).toMatchObject({ granted: 99 })
    expect(await lookUp(1)).toMatchObject({ granted: 0 })
  })

  test('leaves the scans of the month and the granted ones alone', async () => {
    grant(user('u1'))
    await lookUp(1)

    expect((await QuotaQuery.ofCurrentMonth(user('u1'))).scans as number).toBe(0)
    expect((await QuotaQuery.creditOf(user('u1'))).scans as number).toBe(GRANTED)
  })

  test('gives back those that were not made, to the project and to the account', async () => {
    const lookups = await lookUp(5)
    await QuotaCommand.settleLookups(user('u1'), lookups, 2)

    expect((await QuotaQuery.ofCurrentMonth(user('u1'))).paidSearches as number).toBe(2)
    expect(fake.snapshot('ai-usage').get(monthOf(new Date()) as string)?.webLookups).toBe(902)
  })
})

describe('counting the web lookups of the project', () => {
  const month = () => monthOf(new Date()) as string

  test('adds them up on the month s single document, one write each and no read', async () => {
    await QuotaCommand.recordLookups(1)
    await QuotaCommand.recordLookups(3)

    expect(fake.snapshot('ai-usage').get(month())).toEqual({ month: month(), webLookups: 4 })
    expect(fake.reads).toBe(0)
    expect(fake.directWrites).toHaveLength(2)
  })

  test('keeps the free searches going until the month has used them', async () => {
    expect(await QuotaQuery.freeSearchesLeft()).toBe(true)

    await QuotaCommand.recordLookups(900)

    expect(await QuotaQuery.freeSearchesLeft()).toBe(false)
  })

  test('starts from the count already stored, whatever else its document holds', async () => {
    fake.seed('ai-usage', month(), { month: month(), scans: 950, cacheHits: 12, webLookups: 899 })
    expect(await QuotaQuery.freeSearchesLeft()).toBe(true)

    await QuotaCommand.recordLookups(1)

    expect(await QuotaQuery.freeSearchesLeft()).toBe(false)
  })

  test('out of reach, bills the searches rather than giving them away, and fails nobody', async () => {
    fake.failCollectionWith('ai-usage', new Error('UNAVAILABLE'))

    expect(await QuotaQuery.freeSearchesLeft()).toBe(false)
    expect(await QuotaCommand.recordLookups(1)).toBeUndefined()
  })
})

describe('the yearly welcome', () => {
  test('lands once, beside the scans already granted', async () => {
    grant(user('u1'))
    await QuotaCommand.grantYearlyWelcome(user('u1'))
    await QuotaCommand.grantYearlyWelcome(user('u1'))

    expect(await QuotaQuery.creditOf(user('u1'))).toMatchObject({ scans: GRANTED, searches: 100 })
  })
})

describe('erasing an account', () => {
  test('takes the monthly counters and the granted balance with it', async () => {
    grant(user('u1'))
    await reserve(user('u1'))

    await QuotaCommand.deleteAllForUser(user('u1'))

    expect((await QuotaQuery.ofCurrentMonth(user('u1'))).scans as number).toBe(0)
    expect((await QuotaQuery.creditOf(user('u1'))).scans as number).toBe(0)
  })
})
