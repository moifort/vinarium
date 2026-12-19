import { BeverageType } from '~/domain/beverage/infrastructure/graphql/types'
import { opinionsOf } from '~/domain/comment/business-rules'
import type { Opinion } from '~/domain/comment/types'
import { HouseholdQuery } from '~/domain/household/query'
import { builder } from '~/domain/shared/graphql/builder'

export const OpinionType = builder.objectRef<Opinion>('Opinion').implement({
  description:
    'What one person thinks of a bottle: their comment, their stars and their heart.\n\n' +
    'One per person who said something: the owner, and each household member who sees the bottle in the shared cellar. ' +
    'A comment is a note kept on the bottle, one per person, rewritten in place with `setComment`; not a conversation. ' +
    'Exposed as `Beverage.opinions`.',
  fields: (t) => ({
    isMine: t.boolean({
      description: 'Whether it is the viewer’s own, the one `setComment` rewrites.',
      resolve: (opinion, _args, { userId }) => opinion.userId === userId,
    }),
    authorName: t.field({
      type: 'PersonName',
      nullable: true,
      description:
        "Display name of the household member who said it; null when it is the viewer's own.",
      resolve: async (opinion, _args, { userId }) => {
        if (opinion.userId === userId) return null
        const scope = await HouseholdQuery.cellarScope(userId)
        return scope.displayNames.get(opinion.userId) ?? null
      },
    }),
    comment: t.field({
      type: 'CommentText',
      nullable: true,
      description: 'What they wrote of the bottle; null when they only rated it.',
      resolve: (opinion) => opinion.comment?.text ?? null,
    }),
    rating: t.field({
      type: 'Rating',
      nullable: true,
      description: 'Their stars, from one to five; null when they gave none.',
      resolve: (opinion) => opinion.rating ?? null,
    }),
    favorite: t.exposeBoolean('favorite', {
      description: 'Whether they keep it among their favourites.',
    }),
    saidAt: t.field({
      type: 'DateTime',
      nullable: true,
      description:
        'When they said it: when the comment was first written, else when they tasted it; null when unknown.',
      resolve: (opinion) => opinion.saidAt ?? null,
    }),
  }),
})

builder.objectField(BeverageType, 'opinions', (t) =>
  t.field({
    type: [OpinionType],
    description:
      'What each person thinks of the bottle, oldest first; undated ones last.\n\n' +
      'Empty when nobody said anything. Resolved through per-request loaders (no N+1): a page of beverages costs one query on comments and one on tastings per thirty rows.',
    resolve: async (beverage, _, { loaders }) => {
      const [comments, tastings] = await Promise.all([
        loaders.comments.load(beverage.id),
        loaders.tastings.load(beverage.id),
      ])
      return opinionsOf(comments ?? [], tastings ?? [])
    },
  }),
)
