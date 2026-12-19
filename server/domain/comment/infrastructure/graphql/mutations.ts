import { match, P } from 'ts-pattern'
import { BeverageType } from '~/domain/beverage/infrastructure/graphql/types'
import * as CommentUseCase from '~/domain/comment/use-case'
import { builder } from '~/domain/shared/graphql/builder'
import { notFound } from '~/domain/shared/graphql/errors'

builder.mutationField('setComment', (t) =>
  t.field({
    type: BeverageType,
    description:
      'Write your comment on a bottle, replacing the one you wrote before, and return the beverage.\n\n' +
      'One comment per person and per bottle. Without `text`, or with null, your comment is erased. ' +
      'Open to anyone who sees the bottle: its owner, and a household member looking at it in the shared cellar. ' +
      'Fails with not-found when the bottle does not exist or is not visible to the caller.',
    args: {
      beverageId: t.arg({
        type: 'BeverageId',
        required: true,
        description: 'The bottle the comment is about.',
      }),
      text: t.arg({
        type: 'CommentText',
        required: false,
        description: 'What to write; absent or null erases your comment.',
      }),
    },
    resolve: async (_root, { beverageId, text }, { userId }) => {
      const result = await CommentUseCase.set(userId, beverageId, text ?? undefined)
      return match(result)
        .with('beverage-not-found', () => notFound('Beverage not found'))
        .with(P.not(P.string), (beverage) => beverage)
        .exhaustive()
    },
  }),
)
