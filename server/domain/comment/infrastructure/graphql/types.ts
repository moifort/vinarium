import { BeverageType } from '~/domain/beverage/infrastructure/graphql/types'
import type { Comment } from '~/domain/comment/types'
import { HouseholdQuery } from '~/domain/household/query'
import { builder } from '~/domain/shared/graphql/builder'

export const CommentType = builder.objectRef<Comment>('Comment').implement({
  description:
    'One message in the thread of a bottle.\n\n' +
    'A bottle holds as many as people write: its owner, and the household members who see it in the shared cellar. Only the author edits or deletes a comment; anyone who can see the bottle reads it. Exposed as `Beverage.comments`.',
  fields: (t) => ({
    id: t.expose('id', {
      type: 'CommentId',
      description: 'Unique identifier of the comment.',
    }),
    text: t.expose('text', {
      type: 'CommentText',
      description: 'What was written.',
    }),
    createdAt: t.expose('createdAt', {
      type: 'DateTime',
      description: 'When it was first written: its place in the thread.',
    }),
    updatedAt: t.expose('updatedAt', {
      type: 'DateTime',
      description: 'When it was last rewritten; equal to `createdAt` when never edited.',
    }),
    isMine: t.boolean({
      description: 'Whether the viewer wrote it, and so may edit or delete it.',
      resolve: (comment, _args, { userId }) => comment.userId === userId,
    }),
    authorName: t.field({
      type: 'PersonName',
      nullable: true,
      description:
        "Display name of the household member who wrote it; null when it is the viewer's own.",
      resolve: async (comment, _args, { userId }) => {
        if (comment.userId === userId) return null
        const scope = await HouseholdQuery.cellarScope(userId)
        return scope.displayNames.get(comment.userId) ?? null
      },
    }),
  }),
})

builder.objectField(BeverageType, 'comments', (t) =>
  t.field({
    type: [CommentType],
    description:
      'The thread of the bottle, oldest first.\n\n' +
      'Empty when nobody wrote anything. Resolved through a per-request loader (no N+1): a page of beverages costs one query per thirty rows.',
    resolve: async (beverage, _, { loaders }) => (await loaders.comments.load(beverage.id)) ?? [],
  }),
)
