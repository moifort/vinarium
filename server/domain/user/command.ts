import type { WriteBatch } from 'firebase-admin/firestore'
import type { PersonName, UserId } from '~/domain/shared/types'
import * as repository from '~/domain/user/infrastructure/repository'

export namespace UserCommand {
  // Persist the profile that marks onboarding done. The cellar dimensions are
  // written separately by UserUseCase.completeOnboarding, in the same batch.
  // A wizard run again keeps the date of the first one: it says when the account
  // joined, which is what keeps an early account on the free plan. The
  // rest of the profile is kept too.
  export const completeOnboarding = async (
    userId: UserId,
    firstName: PersonName,
    batch?: WriteBatch,
  ) => {
    const known = await repository.findProfile(userId)
    return repository.saveProfile(
      { onboardingCompletedAt: new Date(), ...known, userId, firstName },
      batch,
    )
  }

  // Erase the account's profile (account deletion).
  export const deleteProfile = async (userId: UserId) => {
    await repository.removeProfile(userId)
  }

  // Delete the account's auth identity — the last step of an account deletion,
  // after every trace of its data is gone.
  export const deleteAuthAccount = async (userId: UserId) => {
    await repository.removeAuthUser(userId)
  }
}
