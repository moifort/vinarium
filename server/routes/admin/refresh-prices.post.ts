import * as PricingUseCase from '~/domain/pricing/use-case'

// Looks up the monthly market price of the wines standing in the subscribers'
// cellars, a bounded batch a night. Called daily by Cloud Scheduler; /admin/* admits
// only a Google ID token of an allowed account, checked by the auth middleware.
export default defineEventHandler(async () => {
  const outcome = await PricingUseCase.refreshPrices()
  return { status: 200, data: outcome }
})
