# Subscription economics: what a user costs, what the subscription must be worth

The model: **one subscription, no free plan for newcomers**. A new account sets up its cellar, then
starts a free month on the yearly plan, or pays monthly at once. Accounts opened before
`FREE_PLAN_ENDED_AT` keep the free plan they joined. How the plans are decided and sold is in
[in-app-purchase.md](./in-app-purchase.md).

## What is sold

| Plan    | Price in France | Trial        | Net per month, after VAT and Apple's 15% |
| ------- | --------------- | ------------ | ---------------------------------------- |
| Yearly  | 34.99 €         | 1 month free | **2.07 €**                               |
| Monthly | 4.99 €          | none         | **3.53 €**                               |

Net = price ÷ 1.20 × 0.85, divided by twelve for the yearly plan. The 15% rate needs the
**Small Business Program**, which is not automatic. Every ceiling below is sized on the yearly
plan, the cheapest one. Other storefronts sell at Apple's equivalent of the French price.

One subscription covers a household, because the cellar is shared. The ceilings stay per account.

## What an account costs

Hosting is a rounding error: Cloud Run scales to zero and Firestore stays inside its free tier at
this size. The fixed floor is the Apple Developer Program, about 8 € a month. What varies is the
scan:

| Step                                                | Cost      | When                                              |
| --------------------------------------------------- | --------- | ------------------------------------------------- |
| Reading the label (Gemini vision) and the enrichment | ~0.0046 € | Every scan that misses the cache                  |
| Web lookup, inside Google's free searches           | 0 €       | First 5,000 searches of the month, project-wide   |
| Web lookup, billed                                  | ~0.05 €   | Past them: a lookup makes about five searches     |

A billed lookup costs ten times the scan it completes. This is why the two are metered apart.

## The ceilings

| Allowance (`server/domain/quota/business-rules.ts`) | Premium | Free (accounts opened before) | Worst month, Premium |
| --------------------------------------------------- | ------- | ----------------------------- | -------------------- |
| Scans a month                                       | 300     | 5                             | 1.38 €               |
| Billed web lookups a month                          | 30      | 5                             | 1.50 €               |
| Web lookups granted at the first paid year          | 100     | none                          | 5 €, once            |

- **Each ceiling alone stays under the 2.07 € the yearly plan nets.** An account at both, in a
  month when Google bills, costs 2.88 €: a loss accepted, since it takes 300 scans in that month.
- **A scan is never refused for want of a lookup.** The label is read, without its price and its
  drinking window.
- **The hundred lookups come with the first paid yearly period**, never with the trial: stocking a
  whole cellar costs up to 5 €, a fifth of the 24.78 € the first year nets.
- A lookup counts as billed once the project's lookups of the month reach 90% of the free
  searches, at five searches each. The count is a little early on purpose.

## What the free month costs

A trial is Premium: at worst 1.38 € of scans and 1.50 € of billed lookups, and nothing comes back
if it is cancelled. A trial of 60 scans, a small cellar stocked, costs about 0.28 € while lookups
are free. At that rate one yearly subscriber's first year pays for about ninety trials.

## When to recompute

- the invoice (the billing export, never the logs) moves the cost of a scan;
- Google changes the free searches or their price;
- a model changes: bench it first, see the `ai-calls` skill;
- the price changes: `scripts/appstore-prices.ts` holds it, and the ceilings follow the net.
