import * as repository from '~/domain/scan/infrastructure/repository'
import type { UserId } from '~/domain/shared/types'

// Counts one more multi-bottle photo on the reader's day and returns the day's
// total: the gate compares it with the daily ceiling.
export const countDetection = (userId: UserId, now: Date = new Date()) =>
  repository.countDetection(userId, now.toISOString().slice(0, 10))

// Erase the account's daily detection counters (account deletion).
export const deleteAllForUser = (userId: UserId) => repository.removeDetectionsOf(userId)
