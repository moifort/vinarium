import { earnsYearlyWelcome } from '~/domain/entitlement/business-rules'
import { EntitlementCommand } from '~/domain/entitlement/command'
import { AppAccountToken } from '~/domain/entitlement/primitives'
import { EntitlementQuery } from '~/domain/entitlement/query'
import type { Entitlement } from '~/domain/entitlement/types'
import { QuotaCommand } from '~/domain/quota/command'
import type { UserId } from '~/domain/shared/types'
import { Apple } from '~/system/apple'
import type { AppleTransaction } from '~/system/apple/types'
import { createLogger } from '~/system/logger'

const logger = createLogger('entitlement')

// A transaction we can act on: signed by Apple, naming an account, and granting
// time (a one-off purchase would carry no expiry — there is none in this app, but
// the wire cannot promise that).
type SubscriptionTransaction = AppleTransaction & { expiresAt: Date; appAccountToken: string }

const grantsTime = (transaction: AppleTransaction): transaction is SubscriptionTransaction =>
  transaction.expiresAt !== undefined && transaction.appAccountToken !== undefined

// Record what the App Store sold, and hand the yearly welcome once it is earned. Every sync
// and every renewal passes here: the trial grants nothing, the renewal that ends it does, and
// the grant keeps its own once-only guard.
const recordAndWelcome = async (
  userId: UserId,
  transaction: SubscriptionTransaction,
): Promise<Entitlement> => {
  const entitlement = await EntitlementCommand.record(userId, transaction)
  if (earnsYearlyWelcome(entitlement, new Date())) await QuotaCommand.grantYearlyWelcome(userId)
  return entitlement
}

export namespace EntitlementUseCase {
  // Take the app's word for nothing. The client hands over the transaction the
  // App Store signed for it; this checks that signature, checks the purchase
  // names *this* account, and only then records the Premium.
  //
  // The account-token check is what stops a signed transaction from being
  // replayed onto someone else's account: the token is derived from the account's
  // id, so a purchase made for another account simply does not match.
  export const sync = async (
    userId: UserId,
    signedTransaction: string,
  ): Promise<Entitlement | 'invalid-transaction' | 'transaction-not-yours'> => {
    const transaction = await Apple.verifyTransaction(signedTransaction)
    if (transaction === 'invalid-signature') return 'invalid-transaction'
    if (!grantsTime(transaction)) return 'invalid-transaction'
    if (transaction.appAccountToken !== (EntitlementQuery.tokenFor(userId) as string))
      return 'transaction-not-yours'

    return recordAndWelcome(userId, transaction)
  }

  // Apply what Apple pushed to the webhook: a renewal, an expiry, a refund. The
  // notification is trusted for its signature alone, and the plan is re-derived
  // from the transaction's own dates rather than from the event name — one code
  // path, whatever Apple calls the event.
  //
  // A notification for an account we have never recorded is acknowledged and
  // dropped: the token is a one-way derivation, so there is nobody to attach it
  // to until the app syncs the purchase itself, which it does on the next launch.
  //
  // Apple reads a 200 either way, so what became of it is said in the logs, never whose it is.
  export const applyNotification = async (
    signedPayload: string,
  ): Promise<'applied' | 'ignored' | 'invalid-notification'> => {
    const notification = await Apple.verifyNotification(signedPayload)
    if (notification === 'invalid-signature') return 'invalid-notification'

    const { type, subtype, transaction } = notification
    if (!transaction || !grantsTime(transaction)) {
      logger.info('App Store notification', { type, subtype, outcome: 'no-subscription' })
      return 'ignored'
    }

    const known = await EntitlementQuery.byToken(AppAccountToken(transaction.appAccountToken))
    if (!known) {
      logger.info('App Store notification', { type, subtype, outcome: 'unknown-account' })
      return 'ignored'
    }

    await recordAndWelcome(known.userId, transaction)
    logger.info('App Store notification', { type, subtype, outcome: 'applied' })
    return 'applied'
  }
}
