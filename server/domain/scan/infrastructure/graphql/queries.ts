import { AdminCommand } from '~/domain/admin/command'
import { Scan } from '~/domain/scan'
import { EnrichBeverageInputType } from '~/domain/scan/infrastructure/graphql/inputs'
import { BeverageEnrichmentType } from '~/domain/scan/infrastructure/graphql/types'
import { scanLanguageFrom } from '~/domain/scan/primitives'
import { builder } from '~/domain/shared/graphql/builder'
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
      'by a shared 30-day bottle cache; does not consume an additional scan from the allowance.',
    args: {
      input: t.arg({
        type: EnrichBeverageInputType,
        required: true,
        description: 'Beverage details read from the label',
      }),
    },
    resolve: async (_root, { input }, { event }) => {
      const language = scanLanguageFrom(event && getHeader(event, 'accept-language'))
      try {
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
        )
        if (usage) await AdminCommand.recordEnrichmentUsage(usage).catch(() => {})
        return result
      } catch (error) {
        logger.warn('enrichBeverage failed', { error, name: input.name })
        return {}
      }
    },
  }),
)
