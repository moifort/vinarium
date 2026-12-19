import { match, P } from 'ts-pattern'
import * as CommentCommand from '~/domain/comment/command'
import * as CommentUseCase from '~/domain/comment/use-case'
import { builder } from '~/domain/shared/graphql/builder'
import { notFound } from '~/domain/shared/graphql/errors'
import { CommentType } from './types'

builder.mutationField('addComment', (t) =>
  t.field({
    type: CommentType,
    description:
      'Write a new comment at the foot of a bottle thread, and return it.\n\n' +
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
        required: true,
        description: 'What to write.',
      }),
    },
    resolve: async (_root, { beverageId, text }, { userId }) => {
      const result = await CommentUseCase.post(userId, beverageId, text)
      return match(result)
        .with('beverage-not-found', () => notFound('Beverage not found'))
        .with(P.not(P.string), (comment) => comment)
        .exhaustive()
    },
  }),
)

builder.mutationField('editComment', (t) =>
  t.field({
    type: CommentType,
    description:
      'Rewrite one of your own comments, and return it. It keeps its place in the thread.\n\n' +
      'Fails with not-found when the comment does not exist or was written by someone else.',
    args: {
      id: t.arg({
        type: 'CommentId',
        required: true,
        description: 'The comment to rewrite.',
      }),
      text: t.arg({
        type: 'CommentText',
        required: true,
        description: 'The new text.',
      }),
    },
    resolve: async (_root, { id, text }, { userId }) => {
      const result = await CommentCommand.edit(userId, id, text)
      return match(result)
        .with('not-found', () => notFound('Comment not found'))
        .with(P.not(P.string), (comment) => comment)
        .exhaustive()
    },
  }),
)

builder.mutationField('deleteComment', (t) =>
  t.field({
    type: 'Boolean',
    description:
      'Delete one of your own comments, then return true.\n\n' +
      'Fails with not-found when the comment does not exist or was written by someone else.',
    args: {
      id: t.arg({
        type: 'CommentId',
        required: true,
        description: 'The comment to delete.',
      }),
    },
    resolve: async (_root, { id }, { userId }) => {
      const result = await CommentCommand.remove(userId, id)
      return match(result)
        .with('not-found', () => notFound('Comment not found'))
        .with(P.not(P.string), () => true)
        .exhaustive()
    },
  }),
)
