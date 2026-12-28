import { beforeEach, describe, expect, mock, test } from 'bun:test'
import type { UserId } from '~/domain/shared/types'
import type { AppleNotification, AppleTransaction } from '~/system/apple/types'
import { fakeDb, resetFakeFirestore } from '~/test/fake-firestore'

mock.module('~/system/firebase', () => ({ db: fakeDb }))

// Apple's verification is a signature check against real certificates; the domain
// is tested against what it decodes to, not against Apple's cryptography.
let verifiedTransaction: AppleTransaction | 'invalid-signature' = 'invalid-signature'
let verifiedNotification: AppleNotification | 'invalid-signature' = 'invalid-signature'

mock.module('~/system/apple', () => ({
  Apple: {
    verifyTransaction: async () => verifiedTransaction,
    verifyNotification: async () => verifiedNotification,
  },
}))

// `config()` reads Nitro's runtime config, which only exists inside a request.
let compedUserIds: string[] = []
mock.module('~/system/config/index', () => ({
  config: () => ({ premiumUserIds: compedUserIds }),
}))

const logged: unknown[] = []
mock.module('~/system/logger', () => ({
  createLogger: () => ({
    info: (_message: string, context: unknown) => logged.push(context),
    warn: () => {},
    error: () => {},
  }),
}))

const { EntitlementUseCase } = await import('~/domain/entitlement/use-case')
const { EntitlementQuery } = await import('~/domain/entitlement/query')

const user = (id: string) => id as UserId

// The token the purchase must carry to name this account, derived the same way
// the app is told to derive it.
const tokenOf = (id: string) => EntitlementQuery.tokenFor(user(id)) as string

const aTransaction = (overrides: Partial<AppleTransaction> = {}): AppleTransaction => ({
  productId: 'com.polyforms.vinarium.app.premium.yearly',
  originalTransactionId: '2000000900000001',
  appAccountToken: tokenOf('u1'),
  expiresAt: new Date('2099-01-01T00:00:00.000Z'),
  ...overrides,
})

let fake = resetFakeFirestore()

beforeEach(() => {
  fake = resetFakeFirestore()
  verifiedTransaction = 'invalid-signature'
  verifiedNotification = 'invalid-signature'
  compedUserIds = []
  logged.length = 0
})

describe('syncing a purchase the app hands over', () => {
  test('records the entitlement and turns the account premium', async () => {
    verifiedTransaction = aTransaction()

    const result = await EntitlementUseCase.sync(user('u1'), 'signed-jws')

    expect(result).toMatchObject({
      userId: 'u1',
      productId: 'com.polyforms.vinarium.app.premium.yearly',
      originalTransactionId: '2000000900000001',
    })
    expect(await EntitlementQuery.planOf(user('u1'))).toBe('premium')
  })

  test('refuses a transaction Apple did not sign', async () => {
    verifiedTransaction = 'invalid-signature'

    expect(await EntitlementUseCase.sync(user('u1'), 'forged')).toBe('invalid-transaction')
    expect(fake.snapshot('entitlements').size).toBe(0)
  })

  test('refuses a purchase that names another account', async () => {
    verifiedTransaction = aTransaction({ appAccountToken: tokenOf('someone-else') })

    expect(await EntitlementUseCase.sync(user('u1'), 'signed-jws')).toBe('transaction-not-yours')
    expect(fake.snapshot('entitlements').size).toBe(0)
  })

  test('refuses a purchase that grants no time', async () => {
    verifiedTransaction = aTransaction({ expiresAt: undefined })

    expect(await EntitlementUseCase.sync(user('u1'), 'signed-jws')).toBe('invalid-transaction')
  })

  test('overwrites in place on a renewal rather than storing a second entitlement', async () => {
    verifiedTransaction = aTransaction({ expiresAt: new Date('2027-01-01T00:00:00.000Z') })
    await EntitlementUseCase.sync(user('u1'), 'signed-jws')

    verifiedTransaction = aTransaction({ expiresAt: new Date('2028-01-01T00:00:00.000Z') })
    await EntitlementUseCase.sync(user('u1'), 'signed-jws')

    expect(fake.snapshot('entitlements').size).toBe(1)
    expect((await EntitlementQuery.of(user('u1')))?.expiresAt).toEqual(
      new Date('2028-01-01T00:00:00.000Z'),
    )
  })

  test('keeps when the chain began, the same on every renewal', async () => {
    const startedAt = new Date('2026-10-02T09:00:00.000Z')
    verifiedTransaction = aTransaction({ startedAt })
    await EntitlementUseCase.sync(user('u1'), 'signed-jws')

    expect((await EntitlementQuery.of(user('u1')))?.startedAt).toEqual(startedAt)
  })
})

describe('the yearly welcome', () => {
  test('waits for the renewal that ends the free month, then lands once', async () => {
    verifiedTransaction = aTransaction({ freeTrial: true })
    await EntitlementUseCase.sync(user('u1'), 'signed-jws')
    expect(fake.snapshot('ai-credits').size).toBe(0)

    verifiedNotification = { type: 'DID_RENEW', transaction: aTransaction() }
    await EntitlementUseCase.applyNotification('signed-payload')
    await EntitlementUseCase.applyNotification('signed-payload')

    expect(fake.snapshot('ai-credits').get('u1')).toMatchObject({ searches: 100 })
  })
})

describe('applying what Apple pushed to the webhook', () => {
  test('renews the entitlement of the account the token names', async () => {
    verifiedTransaction = aTransaction({ expiresAt: new Date('2027-01-01T00:00:00.000Z') })
    await EntitlementUseCase.sync(user('u1'), 'signed-jws')

    verifiedNotification = {
      type: 'DID_RENEW',
      transaction: aTransaction({ expiresAt: new Date('2028-01-01T00:00:00.000Z') }),
    }

    expect(await EntitlementUseCase.applyNotification('signed-payload')).toBe('applied')
    expect((await EntitlementQuery.of(user('u1')))?.expiresAt).toEqual(
      new Date('2028-01-01T00:00:00.000Z'),
    )
  })

  test('ends Premium on a refund, whatever the expiry still says', async () => {
    verifiedTransaction = aTransaction()
    await EntitlementUseCase.sync(user('u1'), 'signed-jws')

    verifiedNotification = {
      type: 'REFUND',
      transaction: aTransaction({ revokedAt: new Date('2026-07-21T00:00:00.000Z') }),
    }
    await EntitlementUseCase.applyNotification('signed-payload')

    expect(await EntitlementQuery.planOf(user('u1'))).toBe('none')
  })

  test('acknowledges and drops a notification for an account we never recorded', async () => {
    verifiedNotification = { type: 'DID_RENEW', transaction: aTransaction() }

    expect(await EntitlementUseCase.applyNotification('signed-payload')).toBe('ignored')
    expect(fake.snapshot('entitlements').size).toBe(0)
  })

  test('refuses a notification Apple did not sign', async () => {
    verifiedNotification = 'invalid-signature'

    expect(await EntitlementUseCase.applyNotification('forged')).toBe('invalid-notification')
  })
})

describe('what the logs say of a notification', () => {
  test('that it was applied, without naming the account', async () => {
    verifiedTransaction = aTransaction()
    await EntitlementUseCase.sync(user('u1'), 'signed-jws')
    verifiedNotification = {
      type: 'DID_CHANGE_RENEWAL_STATUS',
      subtype: 'AUTO_RENEW_DISABLED',
      transaction: aTransaction(),
    }

    await EntitlementUseCase.applyNotification('signed-payload')

    expect(logged).toEqual([
      { type: 'DID_CHANGE_RENEWAL_STATUS', subtype: 'AUTO_RENEW_DISABLED', outcome: 'applied' },
    ])
  })

  test('that no account is known for it', async () => {
    verifiedNotification = { type: 'DID_RENEW', transaction: aTransaction() }

    await EntitlementUseCase.applyNotification('signed-payload')

    expect(logged).toEqual([{ type: 'DID_RENEW', outcome: 'unknown-account' }])
  })

  test('that it carried no subscription', async () => {
    verifiedNotification = { type: 'TEST' }

    await EntitlementUseCase.applyNotification('signed-payload')

    expect(logged).toEqual([{ type: 'TEST', outcome: 'no-subscription' }])
  })
})

describe('a transaction that reaches us late', () => {
  const YEAR = { purchasedAt: new Date('2026-01-01'), expiresAt: new Date('2099-01-01') }
  const YEAR_BEFORE = { purchasedAt: new Date('2025-01-01'), expiresAt: new Date('2026-01-01') }

  const sync = async (overrides: Partial<AppleTransaction>) => {
    verifiedTransaction = aTransaction(overrides)
    return EntitlementUseCase.sync(user('u1'), 'signed-jws')
  }
  const notify = async (overrides: Partial<AppleTransaction>) => {
    verifiedNotification = { type: 'ANY', transaction: aTransaction(overrides) }
    return EntitlementUseCase.applyNotification('signed-payload')
  }
  const plan = () => EntitlementQuery.planOf(user('u1'))

  test('leaves the running period alone when it covers one before it', async () => {
    await sync(YEAR)

    await sync(YEAR_BEFORE)

    expect((await EntitlementQuery.of(user('u1')))?.expiresAt).toEqual(YEAR.expiresAt)
    expect(await plan()).toBe('premium')
  })

  test('keeps Premium when a period already over is refunded', async () => {
    await sync(YEAR)
    await notify({ ...YEAR_BEFORE, revokedAt: new Date('2026-01-10') })

    expect(await plan()).toBe('premium')
  })

  test('does not undo a refund with the same period as it was signed before', async () => {
    await sync({ ...YEAR, signedAt: new Date('2026-01-01') })
    await notify({
      ...YEAR,
      signedAt: new Date('2026-01-05'),
      revokedAt: new Date('2026-01-05'),
    })
    await sync({ ...YEAR, signedAt: new Date('2026-01-01') })

    expect(await plan()).toBe('none')
  })

  test('gives Premium back once Apple reverses the refund', async () => {
    await notify(YEAR)
    await sync({ ...YEAR, signedAt: new Date('2026-01-05'), revokedAt: new Date('2026-01-05') })
    await notify({ ...YEAR, signedAt: new Date('2026-01-09') })

    expect(await plan()).toBe('premium')
  })

  test('takes a shorter plan bought after a refunded one', async () => {
    await sync({ ...YEAR, revokedAt: new Date('2026-01-05') })
    await sync({ purchasedAt: new Date('2026-02-01'), expiresAt: new Date('2098-01-01') })

    expect(await plan()).toBe('premium')
  })
})

describe('reading the plan', () => {
  test('is none for an account that never bought anything', async () => {
    expect(await EntitlementQuery.planOf(user('u1'))).toBe('none')
  })

  test('is premium for a comped account, which never bought anything', async () => {
    compedUserIds = ['u1']

    expect(await EntitlementQuery.planOf(user('u1'))).toBe('premium')
    expect(await EntitlementQuery.planOf(user('u2'))).toBe('none')
  })

  test('costs one document read, however many times it is asked in a request', async () => {
    verifiedTransaction = aTransaction()
    await EntitlementUseCase.sync(user('u1'), 'signed-jws')

    const before = fake.docReads
    await EntitlementQuery.planOf(user('u1'))
    await EntitlementQuery.planOf(user('u1'))

    expect(fake.docReads - before).toBe(1)
    expect(fake.queryReads).toBe(0)
  })

  test('is none for an account opened before the subscription, whatever its age', async () => {
    fake.seed('user-profiles', 'u1', {
      userId: 'u1',
      firstName: 'Marie',
      onboardingCompletedAt: new Date('2026-10-01'),
    })

    expect(await EntitlementQuery.planOf(user('u1'))).toBe('none')
  })

  describe('in a household', () => {
    const member = (id: string) => ({
      userId: id,
      householdId: 'h1',
      displayName: id,
      role: id === 'u1' ? 'owner' : 'member',
      joinedAt: new Date('2026-01-01'),
    })

    beforeEach(() => {
      fake.seed('household-members', 'u1', member('u1'))
      fake.seed('household-members', 'u2', member('u2'))
    })

    test('is premium for every member once one of them subscribed', async () => {
      verifiedTransaction = aTransaction()
      await EntitlementUseCase.sync(user('u1'), 'signed-jws')

      expect(await EntitlementQuery.planOf(user('u2'))).toBe('premium')
    })

    test('is premium for every member of a comped account', async () => {
      compedUserIds = ['u1']

      expect(await EntitlementQuery.planOf(user('u2'))).toBe('premium')
    })

    test('is none for every member while nobody subscribed', async () => {
      expect(await EntitlementQuery.planOf(user('u1'))).toBe('none')
      expect(await EntitlementQuery.planOf(user('u2'))).toBe('none')
    })

    test('ends with the subscription that carried it', async () => {
      verifiedTransaction = aTransaction({ expiresAt: new Date('2020-01-01T00:00:00.000Z') })
      await EntitlementUseCase.sync(user('u1'), 'signed-jws')

      expect(await EntitlementQuery.planOf(user('u2'))).toBe('none')
    })
  })
})
