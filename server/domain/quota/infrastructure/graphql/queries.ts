import { EntitlementQuery } from '~/domain/entitlement/query'
import { QuotaType } from '~/domain/quota/infrastructure/graphql/types'
import { QuotaQuery } from '~/domain/quota/query'
import { builder } from '~/domain/shared/graphql/builder'

builder.queryField('quota', (t) =>
  t.field({
    type: QuotaType,
    deprecationReason:
      'since 1.11 (2026-12-24): the app shows no allowance any more, use entitlement.plan',
    description:
      'This month’s scan allowance for the signed-in account. The scan screen reads it to show ' +
      'what is left, and the paywall to explain what a subscription lifts.\n\n' +
      '```graphql\n' +
      'query {\n' +
      '  quota {\n' +
      '    plan\n' +
      '    used\n' +
      '    limit\n' +
      '    remaining\n' +
      '    welcomeRemaining\n' +
      '    totalRemaining\n' +
      '    renewsOn\n' +
      '  }\n' +
      '}\n' +
      '```',
    resolve: async (_root, _args, { userId }) => {
      const [plan, quota, credit] = await Promise.all([
        EntitlementQuery.planOf(userId),
        QuotaQuery.ofCurrentMonth(userId),
        QuotaQuery.creditOf(userId),
      ])
      return { plan, quota, credit }
    },
  }),
)
