# Backend

A TypeScript backend on Bun and Nitro (`bun` preset, served by Bun on Cloud Run), GraphQL through Apollo Server and Pothos,
native Firestore, Zod and branded types. Long form in the `domain` and `graphql` skills.

## Architecture

One folder per domain under `server/domain/{domain}/`: `types.ts`, `primitives.ts`,
`command.ts`, `query.ts`, optional
`business-rules.ts` (pure functions, full test coverage) and `use-case.ts` (orchestration across
domains, no business logic of its own), and `infrastructure/{repository.ts, graphql/}`.

- Commands change state, queries change nothing.
- `command.ts` and `query.ts` export bare functions, and the caller imports the module under
  the domain's name: `import * as BookCommand from '~/domain/book/command'`, then
  `BookCommand.rate(...)`. The prefix lives at the import site, so `BookCommand.rate` and
  `SeriesCommand.rate` never clash and no TypeScript `namespace` block is needed (an older
  construct the linter flags). Existing projects that use `namespace` move over through the
  `namespace-to-module-imports` migration of this package.
- The repository is bare exported functions (`import * as repository`), private to its domain. A
  domain that needs another goes through that domain's `Query` or `Command`, never its storage.
- Imports go through the `~/` alias (`~/domain/book/types`), never a relative `../` or `./` path:
  a file reads the same wherever it moves, and a search for a module finds every user of it.
- A function's name carries the business concept, never the technical pattern: `versionToOpen`,
  not `computeVersion` or `handleX`. One concept, one word, at every layer: domain, schema, app,
  tests.
- Functional style: no class, no object interface. Polymorphism is a discriminated union on a
  literal field; on the API side a union, never an interface.

### External APIs and shared helpers

- **An external API has one client**, under `server/system/<name>/`: its endpoint, key, headers,
  error handling and logging written once. Each caller keeps its own request, its parsing, its
  timeout and its retries. A free API is asked under the server's name, `USER_AGENT` of
  `server/utils/fetch.ts`, through `fetchJson`.
- **Every outgoing call has a deadline**, set per call and under the service's own timeout: an
  `AbortSignal.timeout` on `fetch`, `timeout` on `$fetch`, and for HTTP/2 (APNs) a `setTimeout`
  that closes the session. Token exchanges, acknowledgements and analytics are calls too. What a
  passed deadline leaves is stated: a retry, or a log line. `bun run rules:check` refuses an
  outgoing call without one, and a bare `fetch` in a domain. Each client has a test against a local
  server that accepts the connection and never answers.
- **A retry on a passed deadline is recognised by its cause** (`isTimeout`): `$fetch` wraps it in a
  `FetchError` that names nothing. It is decided call by call, since the provider may have done, and
  billed, the first request; the deadlines, retries included, add up to less than the service's.
- **Lookups chained behind an answer share one total deadline** (the covers of a bibliography, slice
  after slice). A failure a lookup swallows still counts toward giving up on its source: one that
  turns its own timeouts into an empty list is asked again by every slice. What was not found in
  time is looked up later, never kept as absent.
- **An address this code did not write** (answered by a model, linked by a page, typed by a person) is
  downloaded by `fetchPublic` of `server/utils/fetch.ts`: private hosts refused, at every redirect
  too, and the body cut at the size the caller gives.
- **Secrets kept for a user** (device credentials, refresh tokens) are sealed by a vault built
  with `credentialsVault` of `server/system/secret-box.ts`, one key per integration, so each can
  rotate or lose its key without the others.
- **A nightly pass over the users** goes through `server/utils/nightly-pass.ts`
  (`passOverReaders`, `syncEveryConnectedReader`, `NIGHTLY_BUDGET_MS`), never a loop of its own.
- **Accents are ignored** through `withoutAccents` or `foldedText` of `server/utils/slug.ts`,
  never a hand-written `normalize('NFD')`: two foldings that differ by one character make two
  keys for one thing.
- **A page size** asked by a GraphQL list is clamped by `pageSizeOf` of
  `server/domain/shared/graphql/pagination.ts`, with the list's own default and ceiling.

## Types

No bare primitive in a domain model: every field carries a branded type (`ts-brand`) with its
validating Zod constructor in `primitives.ts` and one GraphQL scalar per brand, which reuses the
constructor rather than restating the rule. Generic brands (user id, amount, year, percentage)
live in the shared domain. Dates stay native. Validation happens once, at the boundary, at
construction: the rest of the code works on valid values. Never `as MyType` on untrusted input.

No `null` in the domain: absence is an optional field, converted only at the API and storage
boundaries.

## Errors

A command returns the domain value or a bare string-literal outcome (`'not-found' as const`), one
distinct literal per expected failure. The resolver maps them exhaustively with
`match().exhaustive()` and the `notFound` / `badUserInput` helpers; a new outcome that is not
mapped fails to compile. `throw` only for an impossible state. If the caller can do nothing with
an absence, it is an inconsistent state, throw; if it is a normal scenario, return the outcome.

## Storage

Native Firestore through `db()`, only inside `infrastructure/repository.ts`, with the shared
helpers of `server/utils/firestore.ts` (converter, `withoutAbsentFields`, transactional
read-modify-write, `findDocuments` and `findDocumentsPerRequest` for documents read by id,
`setInBatches`, `deleteInBatches`, `deleteAllOwnedBy` for an account deletion, `compositeId`) and of
`server/system/request-cache.ts` (per-request memoisation). A document per user, or per user and
key, is built from the two factories of `server/utils/user-documents.ts`, the repository keeping
its collection (opened in its own file) and its exported names. A helper is written once there,
never copied into a second repository.

- **A document read, then written, is written by a transaction** that reads it again: `revise` of
  `oneDocumentPerUser`, or `transactionally`. A `save` of a copy read earlier in the request, or
  before a slow call, puts back what someone changed or removed meanwhile. The function given may
  be replayed: it computes, and calls nothing. A test changes, then deletes, the document between
  the read and the write.
- **The result of a slow call lands on the current document, field by field**: a correction made
  while a model was searching wins over what it found, and the merge says for each field which side
  wins, or an old correction blocks fresh data for ever. The model is called before the
  transaction, never inside.
- **An outside event is ordered before it is written, never "the last received wins"**: App Store
  transactions and notifications are replayed and arrive late. Within one subscription, compare
  the purchase and signature dates, not the expiry alone (a monthly plan may follow a refunded
  yearly one); between two subscriptions (another store account, Sandbox), a date never takes a paid
  one away. Tests: an old period after the new one, the refund of a past period, a purchase
  signed before its refund, a refund reversed, a shorter plan after a refund, Sandbox against a paid
  subscription, a stored document without a purchase date.
- **One function per repository forgets what the request remembers of a document**, and `save`, `revise`
  and `remove` all call it. A list of keys copied into each write misses the next one added, and two
  branches that each add a write or a key merge without a conflict. Its test reads, revises, then
  reads again in one request, for each list and lookup the document is in. Read it again when a long
  branch that adds a write is merged.
- **Absence is `undefined`.** A repository answers `undefined` for a document that does not exist,
  which is what Firestore's `.data()` gives, and the commands, queries and use cases pass it on
  as such. `null` appears only at the GraphQL boundary.
- **Names say the operation**: `find…` reads, `save…` writes, `remove…` deletes, unless the name
  carries a business concept (`consume`, `markNotified`, `revise`).
- **A document id made of several parts** (a user and what they hold, a resource and its
  language) is built by `compositeId`, which joins the parts with `~`, never by hand. Its parts
  are ones that cannot hold a `~`: generated ids, hashes, months, slugs.

- **Collections are flat.** Never a subcollection: every document sits in a top-level collection
  and names its owner in a `userId` field. Accounts live in `users/{userId}`. Every query filters
  on `userId`. `bun run rules:check` refuses a subcollection.
- A shared document (a catalogue two users converge on) holds no reference to any user and is
  keyed deterministically by what identifies it, so the paid call that produced it is paid once.
- **A field for a decided feature is added before production data exists.** Before the first
  release, adding a field costs nothing; after it, it costs a migration on every record. So a
  field a feature on the roadmap will need (a `hidden` flag for sharing planned next month) is
  added now with its default. Only for a decided feature: a field "in case" is dead weight to
  maintain in fixtures and to migrate away later.
- Renames, restructures and value changes go through a migration, see
  [11-ops.md](11-ops.md#migrations).
- Filtering, sorting and pagination happen in Firestore, never in memory after loading all.
- Multiple writes go through one batch; mass deletions through successive batches.

## Reads and cost

No nested field triggers one read per parent row. Either a per-request loader groups the reads by
parent id, or the data is denormalised on purpose (a book carries its series name and volume, so
sectioning a library reads no catalogue document). When a nested field needs the catalogue, add a
loader before shipping it. A document per user and key read by a field of each row goes through
`findOne` of `oneDocumentPerUserAndKey` with its `cacheTag`: the lookups of one turn leave as one
read, each key asked once. The only server-side cache is per incoming request: a domain query
called several times during one call reads once.

A periodic pass never finds its work with `checkedAt < limit` on a shared collection whose old
documents are never deleted: what nobody follows any more stays under the limit and is read again on
every pass. It reads the followed keys, and keeps the last `checkedAt` of each in its own state
document, with a full read when that state is missing or incomplete. Its test seeds stale documents
nobody follows and asserts that the read budget does not move.

## Read models

A screen drawn from a whole library and the shared documents around it (a catalogue and a watch
per saga, a portrait per author) costs hundreds of reads and seconds on every opening, however
well each request is memoised. When the operation log (see Observability) shows a screen above
about a hundred reads or a second at p50, project it: keep the screen's answer as a **read
model**, one document per reader (and per variant: a format, a language), and read it back.

- **Owned by the domain that computes the screen**, as `XxxProjection` in its `types.ts`, written
  by its command, read by its query; never a domain of its own.
- **Stored compact**: the rows as one gzipped JSON string (Dates revived on read), beside the
  fields that say whether it is fresh: the reader, the variant, the day it was dated against, the
  language, and `builtAt`, taken *before* the first read of the work. A map of rows would be
  indexed field by field and can pass the 1 MiB a document allows; one too large is not kept,
  and the screen is worked out on each opening as before.
- **Freshness by a stamp, not by deletion**: one `{userId, changedAt}` document per reader. The
  projection is fresh when it was built today, in the asked language, and `builtAt >= changedAt`.
  Stamping is one write and cannot race with a rebuild in flight, where deleting the projection
  can be undone by it.
- **Requests share a rebuild only when it started after the last stamp.** Several requests that find the
  screen stale may join one rebuild (`sharedRebuilds` of `server/system/shared-rebuild.ts`), when its
  `builtAt` is strictly later than the `changedAt` they read. Joined without that test, a rebuild
  started before a change gives the reader the state from before their own gesture. Two tests: a
  change during a held rebuild, whose next read shows it, and simultaneous reads without a
  change, which start one.
- **Every writer stamps.** A GraphQL plugin stamps the reader after any mutation of theirs, once
  it answered, except a short list of root fields known to leave the screen alone (devices,
  friends, lookups that only answer, and the account deletion, which must leave no document
  behind): a field forgotten in that list costs one rebuild, a writer forgotten costs a stale
  screen. A unit test reads every field of `Mutation` in `shared/schema.graphql` and fails on one
  classed neither as leaving the screen alone nor as stamping: a twin forgotten in the list (one
  store's sync beside the other's) costs a write and a task on every app opening. Scheduled passes
  that write a reader's data outside a request (nightly syncs) stamp
  them themselves. A pass that refreshes shared documents (watches, catalogues) returns the
  readers following what changed; the hourly route stamps them and rewrites every stale
  projection of a reader active lately (the new day's included), within its budget, so an
  opening rarely pays the work.
- **A change of group stamps both sides.** A member removed from a shared space gets their own scope
  stamped, once the removal succeeded: their cache dates from before they joined. An account
  deleted stamps the shared scope while a member remains, and leaves no stamp behind when none does.
  One test for each, and one for the last member.
- **An end-to-end run warms nothing**, and pays for nothing
  ([below](#end-to-end-tests-pay-nothing)). For a request of the e2e build, the stamp is written as ever,
  and neither the task that only rebuilds ahead of time nor the usage analytics are sent. A task
  whose result a test checks still runs.
- The read model holds the reader's data: the account deletion deletes it and its stamp.
- Tests: the projection read back equals the one worked out, Dates included; a stamped change, a
  new day and another language work it out again; the pass rewrites the changed ones; the read
  budget of a reopening is asserted (two documents). A list with fields of its own is asserted on a
  fresh projection too: a lookup per row that the scan of a rebuild hid is only paid there.

## Scheduled routes

A route called by Cloud Scheduler is **idempotent**: the scheduler retries on failure and a
replayed pass must neither pay a call twice nor notify twice. The route records what it did (a
document per pass or per item, keyed deterministically) and skips what is already done; a
notification carries an id that makes a second send a no-op. That id is never the alert's kind given as
the FCM `tag`: Android replaces the unread alert of the same tag, so of two alerts of one kind only
the last is seen, where the `thread-id` of APNs groups them. A `tag` is right when the new alert
cancels the old one (a progress, a count), and it then names the object. A unit test reads the FCM
message and refuses a tag equal to the kind. The route answers quickly, doing the
work in bounded batches.

A pass logs **what it obtained, not only what it asked**: `lookedUp` 40 and `priced` 21, at `info`,
without a name or an id. A pass that pays for empty answers looks healthy otherwise.

**An unreadable answer is not an outage.** The provider answered, and billed: the call is counted, the
item is marked as tried and goes behind the others, and the pass goes on. Only a provider that does
not answer stops a pass. Otherwise the same few items stay at the head of the queue and stop it every
night. Its test plays a whole wave of unreadable answers: what follows is treated, the calls counted.

**A first value nobody checked is not a reference.** A filter that refuses a reading too far from the
last one (a price three times higher) needs a last one that was confirmed. The first reading of a
series, from a model or a third-party page, stays provisional until a second agrees with it: two
readings that agree with each other replace it. Its test starts from an absurd first value and gives
two right ones: the series ends on the right one.

Every `/admin/*` route admits only a **Google-signed ID token**, minted for one of the accounts in
`NITRO_ADMIN_CALLERS` (the scheduler's invoker account and the deploy account, named by
`infra/admin-callers.tf`), with the function's own URL, `NITRO_SELF_URL`, as audience. The
middleware has `google-auth-library`'s `OAuth2Client.verifyIdToken` check the signature, issuer,
audience and times, then asks for a verified email on the list: no Firestore read, no shared
secret anywhere. Cloud Scheduler jobs and Cloud Tasks queues sign with an `oidc_token` block, the
Deploy workflow mints a token through the IAM Credentials API. A static bearer in a job's headers
is readable by every viewer of the project: never one. A dev server sets neither variable, so its
admin routes refuse everybody.

## End-to-end tests pay nothing

For a project whose test accounts (`TEST_USER_EMAILS`) run on a real server: **no paid call, to a model or
to any other billed service, leaves during an end-to-end test**, scheduled passes included.

- **One refusal, where the paid call leaves**: the client of the paid service, or the counter every paid
  step goes through, never a guard in each function. The next function added would forget it.
- **It knows the reader behind the call**, by the account and not by the build alone, and a real reader is
  never refused. A call without a reader (a scheduled pass) is not a test's: the next point covers it.
- **The test accounts keep their paid access and leave the scheduled passes.** Their entitlement carries a
  source of its own (`source: 'test'`): `planOf()` still answers `premium` in the journeys, and the list of
  subscribers a pass goes over leaves that source out, permanent test account included. An entitlement
  written before under another source is reclassified at its next check. A real tester is never put in
  `TEST_USER_EMAILS`.
- **A journey that needs an answer gets a fixed one**, served at the same point: a scan, a description, a
  list of recommendations.
- **A refusal is never kept as an absence.** What a test account was refused is not written to a shared
  catalogue or cache as "not found": the next real reader would find nothing.
- Tests: with a test account, each operation that leads to a paid step leaves the paid client uncalled, and
  the test fails when one is called; a real reader's call goes through; a refusal leaves the shared
  document as it was; a test account is `premium` and absent from the subscribers of a pass. In production,
  the usage lines of a whole night of tests count none from a test account.

## Observability

Never `console.*` (`bun lint`'s `no-console` refuses it under `server/`, tests excepted). One logger per
component, `createLogger(tag)`. Three levels with a meaning:

| Level | Meaning | Goes to Sentry |
|---|---|---|
| `error` | Our code is broken or an invariant failed; someone must fix it | Yes |
| `warn` | Recovered, but a human should look one day (a fallback taken, a limit approached) | Yes |
| `info` | Expected, including expected failures: a third-party 503, an item a provider lacks, a cancelled request. Counted, never alerted | No |

A caught-and-recovered failure is logged at the level its meaning says, never swallowed: a write
Firestore refused in silence leaves a cache empty, and the paid call behind it is paid again.
`bun run rules:check` refuses a `.catch` with an empty body under `server/`, tests excepted, unless an
`// ignored: <why>` comment inside it or right above gives the reason (a cache warmed ahead). An
expected failure logged as `warn` creates a Sentry issue nobody can fix and trains the triage
routine to ignore warnings. Keep the message
constant and pass the rest apart (`logger.warn('cover lookup failed', { error, isbn13 })`), so
Sentry groups one problem into one issue and keeps the stack. **A line without an error is grouped by
its logger and its message** (`reportToSentry` sets the fingerprint): the stack Sentry joins to it is the
logger's own, the same for all, and unrelated warnings would share one issue. A value inside the message
would open one issue per value. Sentry activates only in a built
bundle with its DSN set, never in local development. The logger's extras appear under `.context`
in the event.

What a person typed (a name, a note) goes under `typed`
(`logger.warn('enrichment failed', { error, typed: { name } })`): it stays in our own logs and never
reaches Sentry. A failure logged and then thrown to a caller that logs it is reported twice: log it
once, where it is handled. A call anyone can forge (a public webhook) is refused at `info`.

**A store's server notification leaves one line, whatever became of it.** The webhook answers 200 to one it
applied and to one it set aside, so without a line nobody can say whether a renewal was recorded. At
`info`, with the type, the subtype and the outcome (applied, unknown account, no subscription), never the
account, the token nor the transaction. At `warn`, an account not synchronised yet would raise an alert
nobody can fix. An integration test plays the three and reads the lines.

**A reader refused leaves one line, with its reason alone.** The app is told 401 whatever happened, and
firebase-admin gives one code to a forged token and to Google's keys it could not download: without a
line, a failure of ours that signs everybody out looks like nothing. `server/middleware/auth.ts` logs
`reader refused` at `info` with `missing-token`, `expired`, `invalid`, `certificates-unavailable` or
`unrecognised`, never the token, the account nor the library's message. One test per reason, on the
library itself: its wording is no contract. Answering anything else than 401 is the person's decision,
once both apps are known to handle it.

**One log line per GraphQL operation.** The `operationMetrics` plugin (`server/plugins/02-graphql.ts`)
logs `operation served` at `info` with the operation name, its type, `durationMs`, and the
Firestore reads the request made (`docReads`, `queryReads`, `queryDocs`, and `reads`, what is
billed), counted by `server/system/read-meter.ts`. It is the first place to look when a screen
is slow: rank the operations by p50, p95 and reads before reading any code.

```bash
gcloud logging read --project=<project> --freshness=2d \
  'jsonPayload.message:"operation served"' --format=json --limit=5000 \
  | jq -r '.[].jsonPayload | [.operation, .durationMs, .reads, .docReads, .queryDocs] | @tsv'
```

A slow operation with many `queryDocs` scans a collection; many `docReads` is one document per
row of something (catalogues, watches, portraits). Either is a read model candidate (see Read
models). Few reads and a long duration is an external call, or a cold start when the instance
served nothing before (`instanceId` in the request log).

## Tests

Three suffixes, three CI workflows, co-located with the code:

| Suffix | Scope |
|---|---|
| `*.unit.test.ts` | Primitives and business rules, pure functions |
| `*.int.test.ts` | Commands and queries against the in-memory fake Firestore, through the real repository code: converters, date transposition, batches |
| `*.feat.test.ts` | The API contract through the built GraphQL schema: for each operation, the shape and values of its answer, its error codes, its gates, its read budget. A change in what an operation returns fails here before an app notices |

- Only `db()` is faked (`mock.module('~/system/firebase', () => ({ db: fakeDb }))`): the
  repository runs as in production, with its typed converters and its date handling, so a test
  proves the real storage code. The fake has no subcollections, matching the flat layout.
- **No test reaches the network.** `scripts/offline-tests.ts`, preloaded by every `bun test`
  (`[test] preload` in `bunfig.toml`), refuses any `fetch` or `node:http(s)` call to another
  machine at once and fails the test that made it, even when the code recovers from the
  refusal: a lookup left unmocked is found on the machine in milliseconds, not from a test that
  passes its 5 s in CI, and never bills a paid API. Loopback (a local server, an emulator)
  passes. The fix is a mock of the module that asks, never a host allowed in the guard; a suite
  that exercises a real third party on purpose is a script outside `bun test`.
- **A test of a time budget moves the clock itself**: for code that compares `Date.now()` to a budget or a
  deadline, `setSystemTime`, put back in `afterEach`. A few real milliseconds pass on an idle machine and
  fail on a busy one. It moves neither `setTimeout` nor `performance.now()`: code that reads those takes
  its clock as a parameter. The test still fails once the comparison is removed.
- Read budgets are asserted with the split counters `docReads` and `queryReads`, never the total.
- **The read budget of a key screen is asserted on the query the app sends**: the test reads the
  app's own `.graphql` operation with its fragments, or fails when a field of them is missing from
  its own, and seeds at least thirty documents. A test query written by hand stays constant while a
  field added to the app's fragment scans the collection.
- The per-request memoisation is active inside a test and reset between tests: reseeding between
  two calls of the same query in one test returns the stale result. Use two tests.
- Under Bun, `toMatchObject({ at: someDate })` matches any Date: assert a date with `toEqual` on
  the field.
- The three families run separately before a commit ([01-workflow.md](01-workflow.md)).

## Generated code

An exported schema, a typed client, a compiled asset belong to their generator: never edited by
hand, regenerated, committed when the repository needs them, excluded from the linter.

## Local development

A dev-only auth bypass (`DEV_USER_ID`) lets the schema explorer work without a token, and a
stub answers paid calls with a fixed result; both are `import.meta.dev` gated and tree-shaken out
of a production bundle. A dev server on real data runs real mutations. `.env.example` is updated
with every new variable, in the same commit.
