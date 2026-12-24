import { describe, expect, it } from 'bun:test'
import {
  appAccountToken,
  earnsYearlyWelcome,
  isActive,
  standingOf,
} from '~/domain/entitlement/business-rules'
import { AppAccountToken, OriginalTransactionId, ProductId } from '~/domain/entitlement/primitives'
import type { Entitlement } from '~/domain/entitlement/types'
import { UserId } from '~/domain/shared/primitives'

const anEntitlement = (overrides: Partial<Entitlement> = {}): Entitlement => ({
  userId: UserId('user-1'),
  productId: ProductId('com.polyforms.vinarium.app.premium.yearly'),
  originalTransactionId: OriginalTransactionId('2000000900000001'),
  appAccountToken: AppAccountToken('20099a54-f027-5426-b2f0-79d90a5050f1'),
  expiresAt: new Date('2027-01-01T00:00:00.000Z'),
  updatedAt: new Date('2026-07-21T00:00:00.000Z'),
  ...overrides,
})

describe('the account token a purchase must carry', () => {
  // A tripwire, not a behaviour test. These UUIDs are what every subscription
  // already sold is matched against: if this fails, the derivation changed and
  // every paying account silently lost its Premium. Restore the namespace and
  // the algorithm rather than updating the vector.
  it('is frozen forever', () => {
    expect(appAccountToken(UserId('user-1')) as string).toBe('20099a54-f027-5426-b2f0-79d90a5050f1')
    expect(appAccountToken(UserId('KyTjMU39NBhfakGxExfqLmC5OYU2')) as string).toBe(
      '7b756c48-654b-5be8-82bb-33f8cbee2a21',
    )
  })

  it('is a version-5 UUID', () => {
    const token = appAccountToken(UserId('user-1')) as string
    expect(token[14]).toBe('5')
    expect('89ab').toContain(token[19] as string)
  })

  it('is the same on every call, so a reinstall keeps its purchase', () => {
    expect(appAccountToken(UserId('user-1'))).toBe(appAccountToken(UserId('user-1')))
  })

  it('differs between accounts', () => {
    expect(appAccountToken(UserId('user-1'))).not.toBe(appAccountToken(UserId('user-2')))
  })
})

describe('whether the App Store still owes this account its Premium', () => {
  const now = new Date('2026-07-21T00:00:00.000Z')

  it('runs to the paid-for date', () => {
    expect(isActive(anEntitlement(), now)).toBe(true)
  })

  it('ends once the paid period has passed', () => {
    expect(isActive(anEntitlement({ expiresAt: new Date('2026-07-20T23:59:59.000Z') }), now)).toBe(
      false,
    )
  })

  it('ends on the spot when refunded, whatever the expiry still says', () => {
    expect(isActive(anEntitlement({ revokedAt: now }), now)).toBe(false)
  })
})

describe('the yearly welcome', () => {
  const now = new Date('2026-07-21T12:00:00.000Z')

  it('is earned by a paid yearly period', () => {
    expect(earnsYearlyWelcome(anEntitlement(), now)).toBe(true)
  })

  it('is not by a trial, a Sandbox purchase, a monthly plan or one that ended', () => {
    expect(earnsYearlyWelcome(anEntitlement({ freeTrial: true }), now)).toBe(false)
    expect(earnsYearlyWelcome(anEntitlement({ sandbox: true }), now)).toBe(false)
    const monthly = ProductId('com.polyforms.vinarium.app.premium.monthly')
    expect(earnsYearlyWelcome(anEntitlement({ productId: monthly }), now)).toBe(false)
    expect(earnsYearlyWelcome(anEntitlement({ revokedAt: now }), now)).toBe(false)
  })
})

describe('which of two transactions stands', () => {
  const now = new Date('2026-07-21T00:00:00.000Z')
  const active = new Date('2026-08-01T00:00:00.000Z')
  const over = new Date('2026-07-01T00:00:00.000Z')

  it('is the incoming one when nothing is stored', () => {
    const incoming = anEntitlement()
    expect(standingOf(undefined, incoming, now)).toBe(incoming)
  })

  it('is the incoming one when it is the same transaction again', () => {
    const at = { purchasedAt: over, signedAt: over }
    const incoming = anEntitlement(at)
    expect(standingOf(anEntitlement(at), incoming, now)).toBe(incoming)
  })

  // Recorded before the purchase date was kept: the dates it does have decide.
  describe('against an entitlement stored without its purchase date', () => {
    const stored = anEntitlement({ expiresAt: active, updatedAt: over })

    it('keeps the stored one over a period that ended before it', () => {
      const earlier = anEntitlement({ purchasedAt: new Date('2026-06-01'), expiresAt: over })
      expect(standingOf(stored, earlier, now)).toBe(stored)
    })

    it('takes a purchase made since, even when it ends sooner', () => {
      const since = anEntitlement({
        purchasedAt: new Date('2026-07-10'),
        expiresAt: new Date('2026-07-25'),
      })
      expect(standingOf(stored, since, now)).toBe(since)
    })

    it('takes a refund of the same period', () => {
      const refund = anEntitlement({
        purchasedAt: new Date('2026-06-30'),
        expiresAt: active,
        revokedAt: now,
      })
      expect(standingOf(stored, refund, now)).toBe(refund)
    })
  })

  // Two subscriptions of one account (a second Apple account, or the Sandbox of
  // TestFlight beside the App Store): their dates do not order them, the running one wins.
  describe('between two subscriptions', () => {
    const another = OriginalTransactionId('2000000900000002')

    it('keeps the running one over one that is over', () => {
      const stored = anEntitlement({ expiresAt: active, purchasedAt: over })
      const incoming = anEntitlement({
        originalTransactionId: another,
        purchasedAt: now,
        expiresAt: over,
      })
      expect(standingOf(stored, incoming, now)).toBe(stored)
    })

    it('takes the running one, even bought before the one that is over', () => {
      const stored = anEntitlement({ expiresAt: over, purchasedAt: over })
      const incoming = anEntitlement({
        originalTransactionId: another,
        purchasedAt: new Date('2026-01-01'),
        expiresAt: active,
      })
      expect(standingOf(stored, incoming, now)).toBe(incoming)
    })

    it('never lets a Sandbox purchase replace a running paid one', () => {
      const paid = anEntitlement({ expiresAt: active })
      const sandbox = anEntitlement({
        originalTransactionId: another,
        expiresAt: active,
        sandbox: true,
      })
      expect(standingOf(paid, sandbox, now)).toBe(paid)
      expect(standingOf(sandbox, paid, now)).toBe(paid)
    })
  })
})
