import { KnownPersonType } from '~/domain/person/infrastructure/graphql/types'
import * as PersonQuery from '~/domain/person/query'
import { builder } from '~/domain/shared/graphql/builder'

builder.queryField('people', (t) =>
  t.field({
    type: [KnownPersonType],
    description:
      'Everyone the signed-in user named on a bottle: who gave one, who received one, who ' +
      'recommended one, who shared one. The most named first, empty when nobody was named yet. ' +
      'Names written by other household members are never listed.\n\n' +
      '```graphql\n' +
      'query {\n' +
      '  people {\n' +
      '    name\n' +
      '    gave\n' +
      '    received\n' +
      '    recommended\n' +
      '    tasted\n' +
      '  }\n' +
      '}\n' +
      '```',
    resolve: (_root, _args, { userId }) => PersonQuery.known(userId),
  }),
)
