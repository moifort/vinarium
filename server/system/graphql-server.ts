import { ApolloServer, type ApolloServerPlugin } from '@apollo/server'
import { ApolloServerPluginLandingPageLocalDefault } from '@apollo/server/plugin/landingPage/default'
import { GraphQLError } from 'graphql'
import { BeverageCommand } from '~/domain/beverage/command'
import { CellarCommand } from '~/domain/cellar/command'
import { CellarQuery } from '~/domain/cellar/query'
import { DashboardCommand } from '~/domain/dashboard/command'
import type { GraphQLContext } from '~/domain/shared/graphql/builder'
import { logBootSteps, recordBootStep, resetBootClock } from '~/system/boot-marks'
import { createLogger } from '~/system/logger'
import { startReadMeter } from '~/system/read-meter'
import { ensureDomainsInstrumented, ensureSentry } from '~/system/sentry/runtime'

const logger = createLogger('graphql')

// Root mutation fields guaranteed to leave the dashboard projection unchanged
// (or deleteAccount, which wipes the projection and stamp itself). Everything
// else stamps the scope once the mutation finishes so the next dashboard read
// rebuilds cleanly.
export const DASHBOARD_NEUTRAL_MUTATIONS = new Set([
  'scanBeverage',
  'identifyBeverage',
  'detectBottles',
  'deleteAccount',
  'syncEntitlement',
  'addRecommendation',
  'updateGift',
  'prepareAttachmentUpload',
  'registerAttachment',
  'deleteAttachment',
  'createHouseholdInvitation',
  'revokeHouseholdInvitation',
])

// Root mutation fields guaranteed to leave the wine-list library projection
// unchanged (unlike Dashboard/Cellar, `addRecommendation` and `updateGift` DO
// appear in WineList and therefore stamp `library-stamps`).
export const LIBRARY_NEUTRAL_MUTATIONS = new Set([
  'scanBeverage',
  'identifyBeverage',
  'detectBottles',
  'deleteAccount',
  'syncEntitlement',
  'prepareAttachmentUpload',
  'registerAttachment',
  'deleteAttachment',
  'createHouseholdInvitation',
  'revokeHouseholdInvitation',
])

const dashboardStamping: ApolloServerPlugin<GraphQLContext> = {
  requestDidStart: async ({ contextValue }) => {
    let previousScopeKey: string | undefined
    return {
      executionDidStart: async ({ operation }) => {
        if (operation.operation !== 'mutation') return
        const fields = operation.selectionSet.selections
          .filter((selection) => selection.kind === 'Field')
          .map((selection) => selection.name.value)
        const stampsDashboard = !fields.every((name) => DASHBOARD_NEUTRAL_MUTATIONS.has(name))
        const stampsLibrary = !fields.every((name) => LIBRARY_NEUTRAL_MUTATIONS.has(name))
        if (!stampsDashboard && !stampsLibrary) return
        // Capture the scope before the mutation in case leaving a household
        // changes the user's scope while remaining members still share it.
        // (`removeHouseholdMember` stamps the removed member's solo scope in its resolver.)
        if (fields.some((name) => name === 'leaveHousehold')) {
          previousScopeKey = await CellarQuery.configKey(contextValue.userId)
        }
        return {
          executionDidEnd: async () => {
            try {
              const currentScopeKey = await CellarQuery.configKey(contextValue.userId)
              const scopes = new Set([currentScopeKey])
              if (previousScopeKey) scopes.add(previousScopeKey)
              await Promise.all(
                [...scopes].flatMap((scope) => [
                  ...(stampsDashboard
                    ? [DashboardCommand.stampScope(scope), CellarCommand.stampScope(scope)]
                    : []),
                  ...(stampsLibrary ? [BeverageCommand.stampScope(scope)] : []),
                ]),
              )
            } catch (error) {
              logger.warn('dashboard stamp failed', { error })
            }
          },
        }
      },
    }
  },
}

// Apollo answers resolver exceptions with HTTP 200 + errors[], so Nitro's
// `error` hook never sees them. Capture unexpected ones (anything that is not
// a deliberate GraphQLError thrown by a resolver or scalar) here instead.
const sentryErrorCapture = {
  requestDidStart: async () => ({
    didEncounterErrors: async ({ errors }: { errors: readonly GraphQLError[] }) => {
      const unexpected = errors
        .map((error) => error.originalError)
        .filter((cause): cause is Error => cause !== undefined && !(cause instanceof GraphQLError))
      if (unexpected.length === 0) return
      const Sentry = await ensureSentry()
      if (!Sentry) return
      for (const cause of unexpected) Sentry.captureException(cause)
      // Cloud Run throttles the CPU once the response is sent —
      // flush now or the event may never leave the instance.
      await Sentry.flush(2000)
    },
  }),
}

// One line per operation, to tell which screen asks for what: on 2026-11-04/07
// one iPhone sent the same request about 8 times a second for minutes, and the
// request log could not say which operation it was. The line names the
// operation, its duration and the Firestore reads it made; it is plain text on
// one line, like the other log lines of this server, so Cloud Logging keeps it
// as one entry (textPayload) that a filter on "[graphql]" finds.
const operationMetrics: ApolloServerPlugin<GraphQLContext> = {
  requestDidStart: async ({ contextValue }) => {
    const started = performance.now()
    const reads = startReadMeter(contextValue.event.context)
    return {
      willSendResponse: async ({ operationName, operation, errors }) => {
        const durationMs = Math.round(performance.now() - started)
        logger.info(
          `operation ${operationName ?? 'anonymous'} ${operation?.operation ?? 'unknown'}` +
            ` ${durationMs}ms reads=${reads.docReads + reads.queryDocs}` +
            ` docReads=${reads.docReads} queryReads=${reads.queryReads}` +
            ` queryDocs=${reads.queryDocs} errors=${errors?.length ?? 0}`,
        )
      },
    }
  },
}

export const createApolloServer = async (): Promise<ApolloServer<GraphQLContext>> => {
  resetBootClock()
  const { schema } = await import('~/domain/shared/graphql/schema')
  await ensureDomainsInstrumented()

  const apolloStarted = performance.now()
  const plugins: ApolloServerPlugin<GraphQLContext>[] = [
    sentryErrorCapture,
    operationMetrics,
    dashboardStamping,
  ]
  // Dev-only: serve the embedded Apollo Sandbox on GET /graphql (Accept: text/html).
  if (import.meta.dev) plugins.push(ApolloServerPluginLandingPageLocalDefault({ embed: true }))
  const apollo = new ApolloServer<GraphQLContext>({
    schema,
    introspection: true,
    plugins,
    // Pinned to the compile-time flag so prod never returns stack traces to a client.
    includeStacktraceInErrorResponses: import.meta.dev,
  })
  await apollo.start()
  if (!import.meta.dev) {
    recordBootStep('apolloMs', performance.now() - apolloStarted)
    logBootSteps()
  }
  return apollo
}
