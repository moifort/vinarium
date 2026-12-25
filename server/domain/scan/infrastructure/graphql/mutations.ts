import { AdminCommand } from '~/domain/admin/command'
import { retainedSubtype } from '~/domain/beverage/business-rules'
import { BeverageType } from '~/domain/beverage/infrastructure/graphql/types'
import { LabelTraits } from '~/domain/beverage/primitives'
import { EntitlementQuery } from '~/domain/entitlement/query'
import { exhausted, totalRemaining } from '~/domain/quota/business-rules'
import { QuotaCommand } from '~/domain/quota/command'
import { QuotaQuery } from '~/domain/quota/query'
import { Scan } from '~/domain/scan'
import {
  MAX_BOTTLES_PER_ADD,
  MAX_DETECTIONS_PER_DAY,
  modelUnavailable,
} from '~/domain/scan/business-rules'
import * as ScanCommand from '~/domain/scan/command'
import { KeptWineInputType } from '~/domain/scan/infrastructure/graphql/inputs'
import { DetectedWineType, ScanResultType } from '~/domain/scan/infrastructure/graphql/types'
import { imageWithinSizeLimit } from '~/domain/scan/limits'
import { scanLanguageFrom } from '~/domain/scan/primitives'
import type { KeptWine, ScanLanguage } from '~/domain/scan/types'
import * as ScanUseCase from '~/domain/scan/use-case'
import type { GraphQLContext } from '~/domain/shared/graphql/builder'
import { builder } from '~/domain/shared/graphql/builder'
import { badUserInput, domainError } from '~/domain/shared/graphql/errors'
import { createLogger } from '~/system/logger'
import { stripNulls } from '~/utils/input'

const logger = createLogger('scan')

builder.mutationField('scanBeverage', (t) =>
  t.field({
    type: ScanResultType,
    description:
      'Extract structured beverage details from a bottle-label photo using AI.\n\n' +
      'Reads a base64-encoded JPEG with a vision model (Gemini) and, when a beverage is ' +
      'recognized, enriches it with a web search. A `description` typed alongside is read with ' +
      'the label and settles what it does not show. The result is cached server-side by SHA-256 ' +
      'of the image and the description, so scanning the same label twice avoids re-calling the ' +
      'models. Check `recognized` on the result: false means no beverage was identified.\n\n' +
      'Spends one scan of the allowance (see the `quota` query): the month first, then the scans ' +
      'granted to the account. Only a real model call is charged, a cached label is free. Fails ' +
      'with `QUOTA_EXHAUSTED` once nothing is left anywhere, `IMAGE_TOO_LARGE` above the 10 MB ' +
      'limit, or `SCAN_FAILED` when the model call errors.',
    args: {
      imageBase64: t.arg.string({
        required: true,
        description: 'Bottle-label JPEG, base64-encoded (no data URL prefix), up to 10 MB',
      }),
      description: t.arg({
        type: 'BottleDescription',
        required: false,
        description: 'What the label does not show, typed by the photographer (optional)',
      }),
      enrich: t.arg.boolean({
        required: false,
        defaultValue: true,
        description:
          'When false, returns the label reading immediately so the client can enrich it ' +
          'asynchronously via `enrichBeverage`. Defaults to true for backwards compatibility.',
      }),
    },
    resolve: async (_root, { imageBase64, description, enrich }, context) => {
      if (!imageWithinSizeLimit(imageBase64.length))
        return domainError('IMAGE_TOO_LARGE', 'Image exceeds the 10 MB size limit')
      const buffer = Buffer.from(imageBase64, 'base64')
      return meteredScan(context, enrich ?? true, (language, webSearch) =>
        Scan.scanWithCache(buffer, language, description ?? undefined, {
          enrich: enrich ?? true,
          webSearch,
        }),
      )
    },
  }),
)

builder.mutationField('identifyBeverage', (t) =>
  t.field({
    type: ScanResultType,
    description:
      'Identify a beverage from a typed description, without a photo.\n\n' +
      'The description ("Grange des Pères 2016 rouge") is read by the same model as a label ' +
      'and the answer has the same shape as `scanBeverage`, enriched with a web search when a ' +
      'beverage is recognized. Cached server-side regardless of case and spacing. Check ' +
      '`recognized` on the result: false means the text names no identifiable beverage.\n\n' +
      'Spends one scan of the allowance, on the same terms as `scanBeverage`. Fails with ' +
      '`QUOTA_EXHAUSTED` once nothing is left anywhere, or `SCAN_FAILED` when the model call ' +
      'errors.',
    args: {
      description: t.arg({
        type: 'BottleDescription',
        required: true,
        description: 'The beverage as remembered: name, producer, vintage, colour',
      }),
    },
    resolve: (_root, { description }, context) =>
      meteredScan(context, true, (language, webSearch) =>
        Scan.identifyWithCache(description, language, { webSearch }),
      ),
  }),
)

// The allowance check, the metering and the cost telemetry, the same for a
// photo and a description: both are one scan to the caller. `searchesWeb` is false
// for a label read alone, which then asks nothing about the web allowance.
const meteredScan = async (
  { userId, event }: GraphQLContext,
  searchesWeb: boolean,
  run: (language: ScanLanguage, webSearch: boolean) => ReturnType<typeof Scan.scanWithCache>,
) => {
  const [plan, quota, credit] = await Promise.all([
    EntitlementQuery.planOf(userId),
    QuotaQuery.ofCurrentMonth(userId),
    QuotaQuery.creditOf(userId),
  ])
  if (exhausted(plan, quota, credit))
    return domainError('QUOTA_EXHAUSTED', 'Scan allowance is used up')

  // The AI writes its free-text values in the caller's language; the header
  // also partitions the scan cache so languages never cross-contaminate.
  const language = scanLanguageFrom(event && getHeader(event, 'accept-language'))

  try {
    const searches = searchesWeb ? await ScanUseCase.webSearchesOf(userId) : undefined
    const { result, cacheHit, usage } = await run(language, (searches?.left ?? 0) > 0)
    // Metered after the fact, and only on a real model call: a Gemini failure
    // must not cost the caller a scan, and a cache hit costs us nothing.
    // Quota debit and admin cost telemetry run in parallel so telemetry adds no
    // sequential latency while still finishing before Cloud Run throttles CPU.
    await Promise.all([
      cacheHit ? Promise.resolve() : QuotaCommand.record(userId, plan),
      searches?.made(usage.enrichment),
      AdminCommand.recordAiUsage({ cacheHit, ...usage }).catch(() => {}),
    ])
    return result
  } catch (error) {
    // The cause stays on the server: a fetch error quotes the model URL, and a
    // deliberate GraphQLError is never captured by Sentry, so log it here.
    logger[modelUnavailable(error) ? 'info' : 'error']('scan failed', { error })
    return domainError('SCAN_FAILED', 'The model could not read this beverage')
  }
}

builder.mutationField('detectBottles', (t) =>
  t.field({
    type: [DetectedWineType],
    description:
      'Find every bottle on a photo of several (a case, a rack, a shelf) and read its label.\n\n' +
      'One vision call (Gemini) reads each front label and says where the bottle stands; ' +
      'bottles of the same wine are gathered into one `DetectedWine` with their `count`, a wine ' +
      'case is a line of its own with the bottles it holds, and ' +
      '`inCellar` says how many of the reader already has in a cellar. Nothing is enriched nor ' +
      'saved: the reader ticks the wines to keep, then calls `addDetectedBeverages`.\n\n' +
      'Premium only. Spends no scan of the allowance, but needs one left: the wines kept are ' +
      'what is counted. Fails with `PREMIUM_REQUIRED` without Premium, `QUOTA_EXHAUSTED` once ' +
      'nothing is left, `DAILY_LIMIT_REACHED` past twenty photos in a day, `IMAGE_TOO_LARGE` ' +
      'above 10 MB, or `SCAN_FAILED` when the model call errors.',
    args: {
      imageBase64: t.arg.string({
        required: true,
        description: 'Photo of the bottles, JPEG base64-encoded (no data URL prefix), up to 10 MB',
      }),
    },
    resolve: async (_root, { imageBase64 }, context) => {
      const { userId, event } = context
      if (!imageWithinSizeLimit(imageBase64.length))
        return domainError('IMAGE_TOO_LARGE', 'Image exceeds the 10 MB size limit')
      const [plan, quota, credit] = await Promise.all([
        EntitlementQuery.planOf(userId),
        QuotaQuery.ofCurrentMonth(userId),
        QuotaQuery.creditOf(userId),
      ])
      if (plan !== 'premium')
        return domainError('PREMIUM_REQUIRED', 'Scanning several bottles needs Premium')
      if (exhausted(plan, quota, credit))
        return domainError('QUOTA_EXHAUSTED', 'Scan allowance is used up')
      if ((await ScanCommand.countDetection(userId)) > MAX_DETECTIONS_PER_DAY)
        return domainError('DAILY_LIMIT_REACHED', 'Too many photos of several bottles today')

      const language = scanLanguageFrom(event && getHeader(event, 'accept-language'))
      try {
        const { wines, usage } = await ScanUseCase.detect(
          userId,
          Buffer.from(imageBase64, 'base64'),
          language,
        )
        await AdminCommand.recordAiUsage({ cacheHit: false, vision: usage }).catch(() => {})
        return wines
      } catch (error) {
        logger[modelUnavailable(error) ? 'info' : 'error']('bottle detection failed', { error })
        return domainError('SCAN_FAILED', 'The model could not read this photo')
      }
    },
  }),
)

builder.mutationField('addDetectedBeverages', (t) =>
  t.field({
    type: [BeverageType],
    description:
      'Add the wines kept from a `detectBottles` checklist: each is looked up on the web ' +
      '(price, drinking window, grapes) and written as one beverage per bottle, so a wine kept ' +
      'with `count` 6 returns six beverages, in the order the wines were sent. None is placed in ' +
      'a cellar: the app places them one by one afterwards.\n\n' +
      'Premium only. Spends one scan of the allowance per wine, whatever its count. Fails with ' +
      '`PREMIUM_REQUIRED` without Premium, `QUOTA_EXHAUSTED` when fewer scans are left than ' +
      'wines sent (nothing is added), and with a bad-user-input error for an empty list, a count ' +
      'below one, more than 60 bottles, a nameless wine or a wine without its color.',
    args: {
      wines: t.arg({
        type: [KeptWineInputType],
        required: true,
        description: 'The wines kept, with their bottle counts',
      }),
    },
    resolve: async (_root, { wines }, { userId, event }) => {
      const total = wines.reduce((sum, wine) => sum + wine.count, 0)
      if (wines.length === 0 || wines.some((wine) => wine.count < 1))
        return badUserInput('Send at least one wine, each with one bottle or more')
      if (total > MAX_BOTTLES_PER_ADD)
        return badUserInput(`At most ${MAX_BOTTLES_PER_ADD} bottles at once`)

      const [plan, quota, credit] = await Promise.all([
        EntitlementQuery.planOf(userId),
        QuotaQuery.ofCurrentMonth(userId),
        QuotaQuery.creditOf(userId),
      ])
      if (plan !== 'premium')
        return domainError('PREMIUM_REQUIRED', 'Scanning several bottles needs Premium')
      if (totalRemaining(plan, quota, credit) < wines.length)
        return domainError('QUOTA_EXHAUSTED', 'Scan allowance is used up')

      const language = scanLanguageFrom(event && getHeader(event, 'accept-language'))
      const result = await ScanUseCase.addKept(userId, wines.map(keptWineOf), language)
      if (result === 'color-required') return badUserInput('A wine requires a color')
      if (result === 'name-required') return badUserInput('Every wine needs a name')

      // One scan per wine kept, after the wines are written: a failure before
      // this point costs the reader nothing.
      for (const _wine of wines) await QuotaCommand.record(userId, plan)
      await Promise.all(
        result.usages.map((usage) => AdminCommand.recordEnrichmentUsage(usage).catch(() => {})),
      )
      return result.beverages
    },
  }),
)

const keptWineOf = ({
  count,
  labelTraits,
  ...fields
}: typeof KeptWineInputType.$inferInput): KeptWine => {
  const clean = stripNulls(fields)
  return {
    count,
    label: {
      ...clean,
      recognized: true,
      // Checked against its brand like any label read: a trait out of range drops
      // the look, never the wine.
      labelTraits: labelTraitsOf(labelTraits),
      subtype: retainedSubtype(clean.beverageType, clean.subtype),
    },
  }
}

const labelTraitsOf = (traits: unknown) => {
  if (!traits) return undefined
  try {
    return LabelTraits(stripNulls(traits as Record<string, unknown>))
  } catch {
    return undefined
  }
}
