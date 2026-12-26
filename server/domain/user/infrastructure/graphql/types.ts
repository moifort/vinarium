import { builder } from '~/domain/shared/graphql/builder'
import type { MeView } from '~/domain/user/types'

export const MeType = builder.objectRef<MeView>('Me').implement({
  description:
    'The signed-in user: their identity and onboarding state.\n\n' +
    'Always resolvable from the auth token, so `userId` is always present. Every other field is null until the onboarding wizard completes, which lets the app route a fresh account into onboarding.\n\n' +
    '```graphql\n' +
    'query {\n' +
    '  me {\n' +
    '    userId\n' +
    '    firstName\n' +
    '    onboardingCompleted\n' +
    '  }\n' +
    '}\n' +
    '```',
  fields: (t) => ({
    userId: t.expose('userId', {
      type: 'UserId',
      description: 'The Firebase Auth user id, also the id of the profile document.',
    }),
    firstName: t.expose('firstName', {
      type: 'PersonName',
      nullable: true,
      description: "The user's first name, set during onboarding; null before it is done.",
    }),
    onboardingCompletedAt: t.expose('onboardingCompletedAt', {
      type: 'DateTime',
      nullable: true,
      description: 'When onboarding finished, or null if it never has.',
    }),
    onboardingCompleted: t.boolean({
      description: 'Convenience flag the app routes on: true once onboarding is done.',
      resolve: (me) => me.onboardingCompletedAt != null,
    }),
    // Asked at launch by every build up to 1.10: without it their whole opening
    // query is refused.
    isAdmin: t.boolean({
      description: 'Always false: the in-app admin screen it opened is gone.',
      deprecationReason: 'since 1.11 (2026-12-26): the admin screen is gone, nothing replaces it',
      resolve: () => false,
    }),
  }),
})
