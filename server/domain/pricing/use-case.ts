import { chunk, sortBy } from 'lodash-es'
import { BeverageQuery } from '~/domain/beverage/query'
import type { Beverage } from '~/domain/beverage/types'
import { EntitlementQuery } from '~/domain/entitlement/query'
import {
  DAYS_BETWEEN_READINGS,
  isDue,
  isFollowed,
  lookupsLeft,
  MAX_LOOKUPS_PER_DAY,
  wineKeyOf,
} from '~/domain/pricing/business-rules'
import * as PricingCommand from '~/domain/pricing/command'
import * as PricingQuery from '~/domain/pricing/query'
import type { PriceHistory, WineKey } from '~/domain/pricing/types'
import { QuotaCommand } from '~/domain/quota/command'
import { QuotaQuery } from '~/domain/quota/query'
import { Scan } from '~/domain/scan'
import { createLogger } from '~/system/logger'

const logger = createLogger('pricing')

const LOOKUPS_AT_ONCE = 5
// The service cuts a request at 60 s and a lookup may take 16, retry included.
const BUDGET_MS = 35_000

// The nightly pass: every wine standing in a subscriber's cellar gets its market
// price once a month. One lookup per wine however many bottles or cellars hold it,
// only while Google's free searches of the month last. Safe to replay: a wine looked
// up is no longer due, and the day's ceiling counts what was already made.
export const refreshPrices = async (now: Date = new Date()) => {
  if (!(await QuotaQuery.freeSearchesLeft())) {
    logger.info('price pass skipped, free searches of the month spent')
    return { lookedUp: 0, left: 0 }
  }
  const wines = await followedWines(now)
  const histories = new Map(
    (await PricingQuery.histories([...wines.values()])).map((history) => [history.key, history]),
  )
  const due = sortBy(
    [...wines].filter(([key]) => isDue(histories.get(key), now)),
    ([key]) => histories.get(key)?.lookedUpAt.getTime() ?? 0,
  )
  if (wines.size > MAX_LOOKUPS_PER_DAY * DAYS_BETWEEN_READINGS)
    logger.error('more wines than a month of price passes can look up', { wines: wines.size })

  const startedAt = Date.now()
  const today = due.slice(0, lookupsLeft([...histories.values()], now))
  let lookedUp = 0
  let priced = 0
  for (const wave of chunk(today, LOOKUPS_AT_ONCE)) {
    if (Date.now() - startedAt > BUDGET_MS) break
    const answers = await Promise.all(
      wave.map(([key, wine]) => lookUp(key, wine, histories.get(key), now)),
    )
    const answered = answers.filter((found) => found !== undefined).length
    lookedUp += answered
    priced += answers.filter(Boolean).length
    // Nobody answered: the service is down or the credit is spent, so the rest
    // waits for the next night.
    if (answered === 0) break
  }
  logger.info('price pass done', { wines: wines.size, due: due.length, lookedUp, priced })
  return { lookedUp, left: due.length - lookedUp }
}

// The wines to follow, one bottle standing for all those of the same wine.
const followedWines = async (now: Date): Promise<Map<WineKey, Beverage>> => {
  const bottles = (await BeverageQuery.allInCellars()).filter((bottle) => isFollowed(bottle, now))
  const owners = [...new Set(bottles.map(({ userId }) => userId))]
  const plans = new Map(
    await Promise.all(
      owners.map(async (owner) => [owner, await EntitlementQuery.planOf(owner)] as const),
    ),
  )
  return new Map(
    bottles
      .filter(({ userId }) => plans.get(userId) === 'premium')
      .map((bottle) => [wineKeyOf(bottle), bottle]),
  )
}

// One wine looked up and written down: whether a price was found, or undefined when
// the lookup failed, which leaves the wine due.
const lookUp = async (
  key: WineKey,
  wine: Beverage,
  history: PriceHistory | undefined,
  now: Date,
) => {
  try {
    const price = await Scan.marketPriceOf(wine, history?.readings.at(-1)?.price)
    // Google counts the lookup once it answered, whether or not the price is then
    // written down.
    await QuotaCommand.recordLookups(1)
    await PricingCommand.record(key, history, price, now)
    return price !== undefined
  } catch (error) {
    logger.info('market price lookup failed', { error })
    return undefined
  }
}
