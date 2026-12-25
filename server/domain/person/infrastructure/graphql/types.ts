import type { KnownPerson } from '~/domain/person/types'
import { builder } from '~/domain/shared/graphql/builder'

export const KnownPersonType = builder.objectRef<KnownPerson>('KnownPerson').implement({
  description:
    'Someone the signed-in user already named on a bottle, with how many bottles name them in ' +
    'each part. The app offers them as shortcuts wherever a person is asked for.',
  fields: (t) => ({
    name: t.expose('name', {
      type: 'PersonName',
      description: 'The name as it was written, e.g. `"Marie Dupont"`. Unique in the list.',
    }),
    gave: t.int({
      description: 'How many bottles they gave to the user, e.g. `3`',
      resolve: (person) => person.gave,
    }),
    received: t.int({
      description: 'How many bottles the user gave to them, e.g. `1`',
      resolve: (person) => person.received,
    }),
    recommended: t.int({
      description: 'How many bottles they recommended, e.g. `2`',
      resolve: (person) => person.recommended,
    }),
    tasted: t.int({
      description: 'How many bottles were tasted with them, e.g. `5`',
      resolve: (person) => person.tasted,
    }),
  }),
})
