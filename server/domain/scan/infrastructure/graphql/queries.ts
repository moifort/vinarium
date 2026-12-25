import { AdminCommand } from '~/domain/admin/command'
import { EntitlementQuery } from '~/domain/entitlement/query'
import { Scan } from '~/domain/scan'
import { modelUnavailable } from '~/domain/scan/business-rules'
import { EnrichBeverageInputType } from '~/domain/scan/infrastructure/graphql/inputs'
import { BeverageEnrichmentType } from '~/domain/scan/infrastructure/graphql/types'
import { scanLanguageFrom } from '~/domain/scan/primitives'
import * as ScanUseCase from '~/domain/scan/use-case'
import { builder } from '~/domain/shared/graphql/builder'
import { domainError } from '~/domain/shared/graphql/errors'
import { createLogger } from '~/system/logger'

const logger = createLogger('scan')

builder.queryField('enrichBeverage', (t) =>
  t.field({
    type: BeverageEnrichmentType,
    description:
      'Enrich an already-identified beverage with web search metadata (estimated market price, ' +
      'drinking window, grape varieties, missing origin or producer details).\n\n' +
      'Intended as an asynchronous follow-up right after `scanBeverage(enrich: false)` so the ' +
      'review form opens immediately while slower web lookups complete in the background. Backed ' +
      'by a shared 30-day bottle cache; does not consume an additional scan from the allowance. ' +
      'Answers from that cache alone, possibly with nothing, once the web lookups the account ' +
      'may make are spent. Fails with `PREMIUM_REQUIRED` for an account without a plan.',
    args: {
      input: t.arg({
        type: EnrichBeverageInputType,
        required: true,
        description: 'Beverage details read from the label',
      }),
    },
    resolve: async (_root, { input }, { userId, event }) => {
      if ((await EntitlementQuery.planOf(userId)) === 'none')
        return domainError('PREMIUM_REQUIRED', 'Looking a bottle up needs a subscription')
      const language = scanLanguageFrom(event && getHeader(event, 'accept-language'))
      try {
        const searches = await ScanUseCase.webSearchesOf(userId)
        const { result, usage } = await Scan.enrichBeverage(
          {
            name: input.name,
            beverageType: input.beverageType,
            color: input.color ?? undefined,
            subtype: input.subtype ?? undefined,
            domain: input.domain ?? undefined,
            cuvee: input.cuvee ?? undefined,
            vintage: input.vintage ?? undefined,
            appellation: input.appellation ?? undefined,
            region: input.region ?? undefined,
            country: input.country ?? undefined,
            classification: input.classification ?? undefined,
            alcoholContent: input.alcoholContent ?? undefined,
            grapeVarieties: input.grapeVarieties ?? undefined,
            description: input.description ?? undefined,
          },
          language,
          { webSearch: searches.left > 0 },
        )
        await searches.made(usage)
        if (usage) await AdminCommand.recordEnrichmentUsage(usage).catch(() => {})
        return result
      } catch (error) {
        const level = modelUnavailable(error) ? 'info' : 'warn'
        logger[level]('enrichBeverage failed', { error, typed: { name: input.name } })
        return {}
      }
    },
  }),
)
