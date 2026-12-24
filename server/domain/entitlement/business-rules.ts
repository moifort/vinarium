import { createHash } from 'node:crypto'
import { AppAccountToken as toAppAccountToken } from '~/domain/entitlement/primitives'
import type { AppAccountToken, Entitlement } from '~/domain/entitlement/types'
import type { UserId } from '~/domain/shared/types'

// The namespace the account token is derived in. Arbitrary but frozen forever:
// change it and every entitlement already sold stops matching its owner.
const TOKEN_NAMESPACE = 'bc4a0626-772c-4b01-a0ec-4d018ee55375'

const hexToBytes = (hex: string) => Buffer.from(hex.replaceAll('-', ''), 'hex')

// The UUID StoreKit must carry on a purchase for us to recognise whose it is.
// A version-5 UUID (RFC 4122: SHA-1 over namespace + name, with the version and
// variant bits forced) of the account's id — derived rather than stored, so it
// needs no write and is the same before and after a reinstall. One-way on
// purpose: the token travels through Apple's servers and reveals nothing about
// the account.
export const appAccountToken = (userId: UserId): AppAccountToken => {
  const hash = createHash('sha1')
    .update(hexToBytes(TOKEN_NAMESPACE))
    .update(Buffer.from(userId as string, 'utf8'))
    .digest()
  const bytes = Buffer.from(hash.subarray(0, 16))
  bytes[6] = ((bytes[6] as number) & 0x0f) | 0x50
  bytes[8] = ((bytes[8] as number) & 0x3f) | 0x80
  const hex = bytes.toString('hex')
  return toAppAccountToken(
    `${hex.slice(0, 8)}-${hex.slice(8, 12)}-${hex.slice(12, 16)}-${hex.slice(16, 20)}-${hex.slice(20)}`,
  )
}

// Whether the App Store still owes this account its Premium. A refund revokes it
// on the spot; otherwise it runs to the paid-for date, and cancelling only stops
// the renewal. Cancelled today still means Premium until the end of the period:
// that is what was paid for.
export const isActive = (entitlement: Entitlement, now: Date): boolean =>
  entitlement.revokedAt === undefined && entitlement.expiresAt > now

// Which entitlement stands once a transaction comes in: the one recorded, or the
// incoming one. Transactions do not reach us in order: Apple retries a notification
// for days, refunds a period long over, and StoreKit hands an old transaction again.
// Recorded blindly, any of them would end a Premium that is paid for.
export const standingOf = (
  stored: Entitlement | undefined,
  incoming: Entitlement,
  now: Date,
): Entitlement => {
  if (!stored) return incoming
  const outdated =
    stored.originalTransactionId === incoming.originalTransactionId
      ? isEarlier(incoming, stored)
      : yieldsTo(incoming, stored, now)
  return outdated ? stored : incoming
}

// Within one subscription, the period bought last wins; for one same period, what
// Apple signed last, so a refund cannot be undone by the purchase as it was before.
const isEarlier = (incoming: Entitlement, stored: Entitlement): boolean => {
  if (!incoming.purchasedAt) return false
  // Recorded before the purchase date was kept: a period that ends before the stored
  // one, and bought before that one was written down, came before it.
  if (!stored.purchasedAt)
    return incoming.expiresAt < stored.expiresAt && incoming.purchasedAt < stored.updatedAt
  if (incoming.purchasedAt.getTime() !== stored.purchasedAt.getTime())
    return incoming.purchasedAt < stored.purchasedAt
  return (
    incoming.signedAt !== undefined &&
    stored.signedAt !== undefined &&
    incoming.signedAt < stored.signedAt
  )
}

// Between two subscriptions of one account (a second Apple account, TestFlight's
// Sandbox beside the App Store), dates order nothing: the running one wins, and a
// Sandbox purchase never replaces a running paid one.
const yieldsTo = (incoming: Entitlement, stored: Entitlement, now: Date): boolean =>
  isActive(stored, now) &&
  (!isActive(incoming, now) || (incoming.sandbox === true && stored.sandbox !== true))

// Whether an entitlement earns the yearly welcome: a yearly subscription, running, and paid
// for. A free trial is Premium without a payment and the grant outlives the subscription, so
// handing it at the trial's start would give it to anyone who cancels; a Sandbox purchase is
// never paid at all.
export const earnsYearlyWelcome = (entitlement: Entitlement, now: Date): boolean =>
  isActive(entitlement, now) &&
  entitlement.freeTrial !== true &&
  entitlement.sandbox !== true &&
  (entitlement.productId as string).endsWith('.yearly')
