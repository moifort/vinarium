import { builder } from '~/domain/shared/graphql/builder'

export const PlanEnum = builder.enumType('Plan', {
  description:
    'What an account is entitled to.\n\n' +
    '`PREMIUM` comes from a purchase the App Store signed, made by the account or by a member ' +
    'of its household; an expired, refunded or cancelled-and-elapsed subscription reads back as ' +
    '`NONE`, or as `FREE` for an account that had the free plan.',
  values: {
    FREE: {
      value: 'free',
      description:
        'The plan of the accounts opened before 2026-12-22, which keep it: the whole app, with ' +
        'a monthly allowance of scans. Nobody joins it any more.',
    },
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
