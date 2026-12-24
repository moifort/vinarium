import { builder } from '~/domain/shared/graphql/builder'

export const PlanEnum = builder.enumType('Plan', {
  description:
    'What an account is entitled to.\n\n' +
    '`PREMIUM` comes from a purchase the App Store signed, made by the account or by a member ' +
    'of its household; an expired, refunded or cancelled-and-elapsed subscription reads back as ' +
    '`NONE`.',
  values: {
    NONE: {
      value: 'none',
      description:
        'No subscription, never or no longer. The app stands behind its offer, the cellar ' +
        'kept, and nothing is scanned.',
    },
    PREMIUM: {
      value: 'premium',
      description: 'A running subscription. Scanning is unlimited, within a fair-use ceiling.',
    },
  } as const,
})
