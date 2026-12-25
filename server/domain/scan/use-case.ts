import { AdminQuery } from '~/domain/admin/query'
import type { AiStepUsage } from '~/domain/admin/types'
import { BeverageName } from '~/domain/beverage/primitives'
import { BeverageQuery } from '~/domain/beverage/query'
import type { Beverage } from '~/domain/beverage/types'
import { BeverageUseCase } from '~/domain/beverage/use-case'
import { EntitlementQuery } from '~/domain/entitlement/query'
import { webSearchesFor } from '~/domain/quota/business-rules'
import { QuotaCommand } from '~/domain/quota/command'
import { QuotaQuery } from '~/domain/quota/query'
import { Scan } from '~/domain/scan'
import { beverageDataOf, bottlesInCellar, gatheredWines } from '~/domain/scan/business-rules'
import type { DetectedWine, KeptWine, ScanLanguage, ScanResult } from '~/domain/scan/types'
import { wordTokens } from '~/domain/search/tokens'
import type { UserId } from '~/domain/shared/types'
import { createLogger } from '~/system/logger'

const logger = createLogger('scan')

// Firestore takes at most thirty terms in one `array-contains-any`.
const MAX_SEARCH_TERMS = 30

/** The web lookups this reader's request may make, and how one made is written
 *  down. Google's free searches of the month cost nobody anything; past them
 *  each lookup comes out of the reader's own allowance, and with none left the
 *  bottle is read without its price and drinking window, never refused. */
export const webSearchesOf = async (userId: UserId) => {
  const [plan, quota, credit, free] = await Promise.all([
    EntitlementQuery.planOf(userId),
    QuotaQuery.ofCurrentMonth(userId),
    QuotaQuery.creditOf(userId),
    AdminQuery.freeSearchesLeft(),
  ])
  const { left, metered } = webSearchesFor(plan, quota, credit, free)
  return {
    left,
    // A lookup that reached Google reports what it consumed; a cached one does not.
    made: async (usage: AiStepUsage | undefined) => {
      if (metered && usage) await QuotaCommand.recordPaidSearch(userId, plan)
    },
  }
}

/** The wines of a multi-bottle photo, each with the reader's bottles of it
 *  already in a cellar. One vision call, then one search query for the whole
 *  photo: each wine is looked up by the longest word of its name, and the
 *  matches are settled in memory. */
export const detect = async (
  userId: UserId,
  image: Buffer,
  language: ScanLanguage,
): Promise<{ wines: DetectedWine[]; usage?: AiStepUsage }> => {
  const { bottles, usage } = await Scan.detectBottles(image, language)
  const wines = gatheredWines(bottles)
  const terms = [
    ...new Set(
      wines
        .filter(({ label }) => label.recognized)
        .map(({ label }) => longestWord(label.name))
        .filter((term) => term !== undefined),
    ),
  ].slice(0, MAX_SEARCH_TERMS)
  const owned = terms.length > 0 ? await BeverageQuery.bySearchTerms(userId, terms) : []
  return {
    wines: wines.map((wine) => ({
      ...wine,
      inCellar: bottlesInCellar(wine.label, owned),
    })),
    usage,
  }
}

const longestWord = (name: string) =>
  wordTokens(name).reduce<string | undefined>(
    (longest, word) => (longest === undefined || word.length > longest.length ? word : longest),
    undefined,
  )

/** The wines the reader kept, each looked up on the web (price, drinking window,
 *  grapes) and written as one beverage per bottle: a case of six is six
 *  bottles to place. Every wine is checked before the first is written, so a
 *  refused one leaves nothing half added. */
export const addKept = async (
  userId: UserId,
  kept: KeptWine[],
  language: ScanLanguage,
): Promise<
  { beverages: Beverage[]; usages: AiStepUsage[] } | 'color-required' | 'name-required'
> => {
  if (kept.some(({ label }) => label.name.trim() === '')) return 'name-required'
  if (kept.some(({ label }) => label.beverageType === 'wine' && !label.color))
    return 'color-required'

  const searches = await webSearchesOf(userId)
  const enriched = await Promise.all(
    kept.map(({ label }, index) => enrichedLabel(label, language, index < searches.left)),
  )
  // One after the other: each picks its counter from what the last one left.
  for (const { usage } of enriched) await searches.made(usage)
  const bottles = kept.flatMap(({ count }, index) =>
    Array.from({ length: count }, () => enriched[index].label),
  )
  const beverages: Beverage[] = []
  for (const result of await Promise.all(
    bottles.map((label) =>
      BeverageUseCase.add(
        userId,
        BeverageName(label.name.trim()),
        label.beverageType,
        beverageDataOf(label),
      ),
    ),
  )) {
    // Checked above: a wine without its colour never reaches the command, and
    // the subtype went through `retainedSubtype` when the label was parsed.
    if (typeof result === 'string') throw new Error(`kept wine refused: ${result}`)
    beverages.push(result)
  }
  return {
    beverages,
    usages: enriched.flatMap(({ usage }) => (usage ? [usage] : [])),
  }
}

// The web lookup of one kept wine. A failed lookup leaves the wine as read:
// it is still worth adding, the reader can complete it from its page.
const enrichedLabel = async (
  label: ScanResult,
  language: ScanLanguage,
  webSearch: boolean,
): Promise<{ label: ScanResult; usage?: AiStepUsage }> => {
  try {
    const { result, usage } = await Scan.enrichBeverage(
      {
        name: label.name,
        beverageType: label.beverageType,
        color: label.color,
        subtype: label.subtype,
        domain: label.domain,
        cuvee: label.cuvee,
        vintage: label.vintage,
        appellation: label.appellation,
        region: label.region,
        country: label.country,
        classification: label.classification,
        alcoholContent: label.alcoholContent,
        grapeVarieties: label.grapeVarieties,
      },
      language,
      { webSearch },
    )
    return { label: Scan.mergeEnrichment(label, result), usage }
  } catch (error) {
    logger.info('kept wine enrichment failed', { error, typed: { name: label.name } })
    return { label }
  }
}
