import { beforeEach, describe, expect, mock, test } from 'bun:test'
import { graphql } from 'graphql'
import type { UserId } from '~/domain/shared/types'
import { withRequestCacheScope } from '~/system/request-cache'
import { fakeDb, resetFakeFirestore } from '~/test/fake-firestore'

mock.module('~/system/firebase', () => ({ db: fakeDb }))

const { schema } = await import('~/domain/shared/graphql/schema')
const { beverageSatelliteLoaders } = await import('~/domain/shared/graphql/loaders')
const { DashboardQuery } = await import('~/domain/dashboard/query')
const { DASHBOARD_NEUTRAL_MUTATIONS, LIBRARY_NEUTRAL_MUTATIONS } =
  await import('~/system/graphql-server')

const ownerId = 'owner-1' as UserId
const memberId = 'member-2' as UserId
const wineId = '11111111-1111-4111-8111-111111111111'

let fake = resetFakeFirestore()
beforeEach(() => {
  fake = resetFakeFirestore()
})

const executeAs = (userId: UserId, source: string) =>
  graphql({
    schema,
    source,
    contextValue: { userId, event: undefined as never, loaders: beverageSatelliteLoaders(userId) },
  })

describe('dashboard stamping on household and scan mutations', () => {
  test('removeHouseholdMember stamps the removed member’s solo scope so stale pre-household cache rebuilds', async () => {
    // A moment ago: earlier than the removal's stamp, in the same year, so that only the
    // stamp can make the cached dashboard stale.
    const beforeJoin = new Date(Date.now() - 1000)

    // Member opens their solo dashboard before joining: cached with 0 bottles.
    const soloBefore = await withRequestCacheScope(() =>
      DashboardQuery.projected(memberId, beforeJoin),
    )
    expect(soloBefore.bottleCount).toBe(0)
    expect(fake.snapshot('dashboard-projections').has(`usr_${memberId}~${memberId}`)).toBe(true)

    // Member joins owner's household and adds + places a bottle while inside it.
    fake.seed('households', 'h1', {
      id: 'h1',
      createdBy: ownerId,
      createdAt: beforeJoin,
    })
    fake.seed('household-members', ownerId, {
      userId: ownerId,
      householdId: 'h1',
      displayName: 'Owner',
      role: 'owner',
      joinedAt: beforeJoin,
    })
    fake.seed('household-members', memberId, {
      userId: memberId,
      householdId: 'h1',
      displayName: 'Member',
      role: 'member',
      joinedAt: beforeJoin,
    })
    fake.seed('beverages', wineId, {
      id: wineId,
      userId: memberId,
      name: 'Château Margaux',
      beverageType: 'wine',
      wine: { color: 'red', vintage: 2018 },
      createdAt: beforeJoin,
      updatedAt: beforeJoin,
    })
    fake.seed('cellar', `${memberId}~${wineId}`, {
      userId: memberId,
      beverageId: wineId,
      row: 0,
      col: 0,
      createdAt: beforeJoin,
      updatedAt: beforeJoin,
    })

    // Owner removes member from the household.
    const removal = await withRequestCacheScope(() =>
      executeAs(ownerId, `mutation { removeHouseholdMember(userId: "${memberId}") { id } }`),
    )
    expect(removal.errors).toBeUndefined()
    expect(fake.snapshot('dashboard-stamps').has(`usr_${memberId}`)).toBe(true)
    expect(fake.snapshot('cellar-stamps').has(`usr_${memberId}`)).toBe(true)
    expect(fake.snapshot('library-stamps').has(`usr_${memberId}`)).toBe(true)

    // Returning to solo mode must rebuild the member's dashboard and show the bottle.
    const soloAfter = await withRequestCacheScope(() =>
      DashboardQuery.projected(memberId, new Date()),
    )
    expect(soloAfter.bottleCount).toBe(1)
  })

  test('failed removeHouseholdMember writes no solo stamp', async () => {
    const result = await executeAs(
      ownerId,
      `mutation { removeHouseholdMember(userId: "${memberId}") { id } }`,
    )
    expect(result.errors).toBeDefined()
    expect(fake.snapshot('dashboard-stamps').has(`usr_${memberId}`)).toBe(false)
  })

  // A new mutation has to be filed: here when it changes what the dashboard shows,
  // in DASHBOARD_NEUTRAL_MUTATIONS when it cannot.
  test('every mutation says whether it stamps', () => {
    const stamping = [
      'addBeverage',
      'addCase',
      'addDetectedBeverages',
      'completeOnboarding',
      'consumeBottle',
      'createCellar',
      'deleteBeverage',
      'deleteCellar',
      'giftBottle',
      'importData',
      'joinHousehold',
      'leaveHousehold',
      'markFavorite',
      'moveBottle',
      'placeBottle',
      'reconfigureCellar',
      'recordTasting',
      'removeBottle',
      'removeHouseholdMember',
      'renameCellar',
      'saveBeverageSheet',
      'setComment',
      'updateBeverage',
    ]
    const mutations = Object.keys(schema.getMutationType()?.getFields() ?? {})
    expect(mutations.sort()).toEqual([...stamping, ...DASHBOARD_NEUTRAL_MUTATIONS].sort())
  })

  test('detectBottles is treated as dashboard-neutral like scanBeverage and identifyBeverage', () => {
    expect(DASHBOARD_NEUTRAL_MUTATIONS.has('detectBottles')).toBe(true)
    expect(DASHBOARD_NEUTRAL_MUTATIONS.has('scanBeverage')).toBe(true)
    expect(DASHBOARD_NEUTRAL_MUTATIONS.has('identifyBeverage')).toBe(true)
    expect(LIBRARY_NEUTRAL_MUTATIONS.has('detectBottles')).toBe(true)
    expect(LIBRARY_NEUTRAL_MUTATIONS.has('addRecommendation')).toBe(false)
    expect(LIBRARY_NEUTRAL_MUTATIONS.has('updateGift')).toBe(false)
  })
})
