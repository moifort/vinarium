import type { WriteBatch } from 'firebase-admin/firestore'
import type {
  Household,
  HouseholdId,
  HouseholdInvitation,
  HouseholdMember,
  InvitationCode,
} from '~/domain/household/types'
import type { UserId } from '~/domain/shared/types'
import { db } from '~/system/firebase'
import {
  evictFromRequestCache,
  evictPrefixFromRequestCache,
  memoizedPerRequest,
} from '~/system/request-cache'
import { genericDataConverter } from '~/utils/firestore'

const households = () =>
  db().collection('households').withConverter(genericDataConverter<Household>())
const members = () =>
  db().collection('household-members').withConverter(genericDataConverter<HouseholdMember>())
const invitations = () =>
  db()
    .collection('household-invitations')
    .withConverter(genericDataConverter<HouseholdInvitation>())

const memberCacheKey = (userId: UserId) => `household:member:${userId}`

// A user's membership — at most one, since the doc id IS the userId. Memoized:
// every shared-cellar read resolves its scope through this, so it must cost a
// single read per request.
export const findMembership = (userId: UserId): Promise<HouseholdMember | null> =>
  memoizedPerRequest(memberCacheKey(userId), async () => {
    const doc = await members().doc(userId).get()
    return doc.data() ?? null
  })

// Drop the memoized membership and household scopes after a write that changes
// membership, so follow-up reads in the same request (e.g. joinHousehold
// returning the fresh view, or dashboard stamping after leaveHousehold) never
// see pre-write state.
export const evictMembershipCache = (userId: UserId): void => {
  evictFromRequestCache(memberCacheKey(userId))
  evictPrefixFromRequestCache('household:scope:')
}

export const findHousehold = async (id: HouseholdId): Promise<Household | null> => {
  const doc = await households().doc(id).get()
  return doc.data() ?? null
}

export const findMembers = async (householdId: HouseholdId): Promise<HouseholdMember[]> => {
  const snap = await members().where('householdId', '==', householdId).get()
  return snap.docs.map((doc) => doc.data())
}

export const findInvitation = async (code: InvitationCode): Promise<HouseholdInvitation | null> => {
  const doc = await invitations().doc(code).get()
  return doc.data() ?? null
}

// Only non-expired invitations, filtered in Firestore so historical expired
// codes never accumulate in the settings view's read budget.
export const findActiveInvitationsByHousehold = async (
  householdId: HouseholdId,
  now: Date,
): Promise<HouseholdInvitation[]> => {
  const snap = await invitations()
    .where('householdId', '==', householdId)
    .where('expiresAt', '>', now)
    .get()
  return snap.docs.map((doc) => doc.data())
}

// Every invitation of a household, whatever its status (used by leave cleanup).
export const findInvitationsByHousehold = async (
  householdId: HouseholdId,
): Promise<HouseholdInvitation[]> => {
  const snap = await invitations().where('householdId', '==', householdId).get()
  return snap.docs.map((doc) => doc.data())
}

export const saveHousehold = async (
  household: Household,
  batch?: WriteBatch,
): Promise<Household> => {
  const ref = households().doc(household.id)
  if (batch) batch.set(ref, household)
  else await ref.set(household)
  return household
}

export const saveMember = async (
  member: HouseholdMember,
  batch?: WriteBatch,
): Promise<HouseholdMember> => {
  const ref = members().doc(member.userId)
  if (batch) batch.set(ref, member)
  else await ref.set(member)
  return member
}

export const saveInvitation = async (
  invitation: HouseholdInvitation,
  batch?: WriteBatch,
): Promise<HouseholdInvitation> => {
  const ref = invitations().doc(invitation.code)
  if (batch) batch.set(ref, invitation)
  else await ref.set(invitation)
  return invitation
}

export const removeMember = (userId: UserId, batch: WriteBatch): void => {
  batch.delete(members().doc(userId))
}

export const removeHousehold = (id: HouseholdId, batch: WriteBatch): void => {
  batch.delete(households().doc(id))
}

export const removeInvitation = (code: InvitationCode, batch: WriteBatch): void => {
  batch.delete(invitations().doc(code))
}
