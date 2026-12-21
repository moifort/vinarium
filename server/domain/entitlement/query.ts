import { appAccountToken, isActive, keepsFreePlan } from '~/domain/entitlement/business-rules'
import * as repository from '~/domain/entitlement/infrastructure/repository'
import type { AppAccountToken, Entitlement } from '~/domain/entitlement/types'
import { HouseholdQuery } from '~/domain/household/query'
import type { Plan, UserId } from '~/domain/shared/types'
import { UserQuery } from '~/domain/user/query'
import { config } from '~/system/config/index'

export namespace EntitlementQuery {
  // What the App Store sold this account, if anything. Absent is the normal
  // state: most people never subscribe.
  export const of = async (userId: UserId): Promise<Entitlement | undefined> =>
    repository.findBy(userId)

  // Whose entitlement carries that account token. The way in for the App Store
  // notifications, which name an account only through the token they carry.
  export const byToken = async (token: AppAccountToken): Promise<Entitlement | undefined> =>
    repository.findByAppAccountToken(token)

  // The single answer to "what is this account entitled to". Every scan gate and
  // the app's subscription wall go through here.
  //
  // One subscription covers a household: the cellar is shared, so a member
  // invited into it is on the best plan any of its members holds. The account's
  // own entitlement is read first, so a subscriber's request costs no household
  // read; otherwise the scope is the memoized one the cellar reads use.
  //
  // `NITRO_PREMIUM_USER_IDS` is a comp list — the accounts granted Premium
  // outright (the maker's own, a reviewer's). It is an override, never the
  // source: a real entitlement is a verified App Store transaction, nothing else.
  export const planOf = async (userId: UserId): Promise<Plan> => {
    // The end-to-end scenarios walk the app a subscriber gets: the simulator has no
    // App Store to buy from. Compile-time gate, tree-shaken out of a built bundle.
    if (import.meta.dev && config().scanStub) return 'premium'
    if (await holdsPremium(userId)) return 'premium'
    const { memberIds } = await HouseholdQuery.cellarScope(userId)
    const others = memberIds.filter((id) => id !== userId)
    if ((await Promise.all(others.map(holdsPremium))).some(Boolean)) return 'premium'
    return (await Promise.all([userId, ...others].map(holdsFreePlan))).some(Boolean)
      ? 'free'
      : 'none'
  }

  const holdsPremium = async (userId: UserId): Promise<boolean> => {
    if (config().premiumUserIds.includes(userId)) return true
    const entitlement = await of(userId)
    return entitlement !== undefined && isActive(entitlement, new Date())
  }

  const holdsFreePlan = async (userId: UserId): Promise<boolean> =>
    keepsFreePlan((await UserQuery.me(userId)).onboardingCompletedAt)

  // Entitlements relevant for the admin metrics of the period starting at
  // `since` (every active subscriber and every subscription started since then).
  export const relevantSince = async (since: Date): Promise<Entitlement[]> =>
    repository.findRelevantSince(since)

  // The UUID the app must hand StoreKit when it starts a purchase, so the signed
  // transaction comes back naming its owner. Derived here and never on the
  // client: one implementation, no algorithm to keep in sync across two languages.
  export const tokenFor = (userId: UserId): AppAccountToken => appAccountToken(userId)
}
