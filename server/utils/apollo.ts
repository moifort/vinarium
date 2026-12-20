import type { ApolloServer } from '@apollo/server'
import type { GraphQLContext } from '~/domain/shared/graphql/builder'

let pending: Promise<ApolloServer<GraphQLContext>> | undefined

/** Returns the singleton Apollo Server, building the schema and starting it lazily
 *  on first use rather than blocking container startup before `Bun.serve` listens. */
export const getApollo = (): Promise<ApolloServer<GraphQLContext>> => {
  if (!pending) {
    pending = import('~/system/graphql-server')
      .then(({ createApolloServer }) => createApolloServer())
      .catch((error) => {
        pending = undefined
        throw error
      })
  }
  return pending
}

/** Starts loading Apollo in the background (e.g. while auth verifies the token). */
export const warmApollo = (): void => {
  void getApollo().catch(() => undefined)
}
