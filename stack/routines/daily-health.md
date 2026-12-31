---
id: daily-health
scope: project
runtime: desktop
cadence: "0 12 * * *"
title: "Vinarium health (daily at noon)"
---

Daily production health pass for Vinarium (repository `/Users/thibaut/Code/vinarium`, GCP project
`vinarium-polyforms`, region `europe-west3`, backend Cloud Run service `vinarium-server`,
request logs under `resource.type="cloud_run_revision"`). Analyse the last 24 hours of costs,
performance, user activity, data quality and monitoring, fix what is broken in code through a pull request, merge it once CI is green, watch `main`.
Report in the person's language.

Error logs are out of scope: every `warn` and `error` goes to Sentry and to the `sentry-autofix`
routine.

Read the project's `CLAUDE.md` and the stack rules first and follow them. Work inline, never a
subagent. Other sessions may be editing the checkout: work in a worktree, or commit only your
files with an explicit pathspec; never stash, reset, switch branches, amend or force-push.

## 0. Preconditions
- Every `gcloud` / `bq` command is prefixed with `CLOUDSDK_CONFIG=$HOME/.config/claude-observer/gcloud`,
  the read-only observer account's own configuration. Check it with `gcloud auth
  print-access-token`. If it fails, never fall back to the person's login and never run `gcloud
  auth login`: do the steps that need no GCP and put the failure at the top of the report.
- `command -v gcloud bq` answers both before the first read. A scheduled session does not always have
  the SDK in its `PATH`: put its `bin` folder there, or treat every step that needs it as failed.
- **An empty answer after a failed command is a missing proof, never a zero.** Collect first, filter
  after: each read runs under `set -euo pipefail` and writes its raw answer to a file, and `jq` reads
  that file only when the command succeeded. A read that failed is reported "not verified", never
  "0 requests" nor "no 5xx". The stop covers that read alone: the other steps go on.
- The observer account only reads. Never write to GCP with it.
- The project, the observer and the billing table above come from `stack.config.json`. When the
  project's own `docs/daily-health.md` names others, stop on that step and say which file is wrong:
  never read another project, never switch account to get past a refusal.
- `git pull --ff-only` if the tree allows it; otherwise work on what is there and say so.

## 1. Costs
- Billing export: `bq query --project_id=vinarium-polyforms --use_legacy_sql=false` on
  `vinarium-prod.billing_export.gcp_billing_export_v1_01B9B2_D51D23_1EF14D`, filtered on `project.id = "vinarium-polyforms"`, cost plus credits per day
  (`Europe/Paris`) and per service and SKU for the last 8 days. The export lags hours: yesterday
  may be partial, say so.
- Billing export refused to the observer: say so. A daily projection the project keeps may stand in
  for it, given with its own date, its time zone and the breakdowns it lacks (service, SKU,
  credits): partial costs are never a total, and an old value is never today's.
- Flag any service above twice its 7-day daily average, any AI API above `3 euros` a
  day, any new SKU. For Gemini, the grounded-search SKU is the expensive one; trace a spike through
  the structured usage logs grouped by step and hour; `httpRequest.userAgent` and `remoteIp` on the
  API route say whether one device caused it.
- A prepaid AI account answering 402 is critical: report it first, only the person can top up.
- Never read or print a key or a secret.

## 2. Performance
- From the API request logs of the last 24 h: p50, p95, p99 latency, 5xx rate, slowest hours.
  Cloud Monitoring: request latencies, instance count, startup latencies, memory. Compare with
  the previous day. Flag p95 above 2 s not explained by cold starts, a regression above 50 %,
  memory near the limit. Cold starts are a figure, never an action item: scaling to zero is the
  rule.
- Operations that call a model are counted apart: the p95 of all, the p95 without them, the number
  of requests behind each, and one line for the model's own (count, p50, maximum). On a few hundred
  requests a day, ten scans move the p95 by half. The thresholds apply to the p95 without them,
  a slower model is its own finding, and the list of those operations is read again whenever one is
  added.
- Over several days of logs, page through the REST API rather than run `gcloud logging read` in
  parallel, which exhausts the quota of 60 reads a minute: one `entries:list` call after another
  (`https://logging.googleapis.com/v2/entries:list`, `pageSize` 1000, `pageToken`), both ends of
  `timestamp` set, each page reduced at once to the technical fields (an IP address hashed), and
  an exponential wait on 429 and 503. Say whether the first entry reached the start of the window.
- Per operation, from the `operation served` log lines (rule 09-backend, Observability): count,
  p50, p95 and median reads of each GraphQL operation over 48 h. Name the slowest operations and
  say whether reads explain them; an operation above a hundred reads or a second at p50 is a
  read model candidate, proposed in "To decide", never built by the routine.
- Firestore usage when a cost or latency spike points there. Production data may be read to
  explain a spike; never copy personal data into the report.

## 2b. User activity
Aggregate figures only: never a name, an email, a user id or an IP address in the report.
- Users, in a project with an admin screen (`admin` in the `stacks` of `stack.config.json`): its
  projection, Firestore document `admin-metrics/current` (`totalUsers`, `newUsers` and
  `newPremium` this month, `premium.total`, `refreshedAt`); its `sessions.days` carries the
  analytics sessions per day. A `refreshedAt` older than two days is a finding, and the users are
  then counted as below: an old projection is never given as today's.
- Users, in a project without one: count aggregations (`runAggregationQuery`), never a read of the
  documents. All the accounts, those created since the 1st of the month, the entitlements whose
  expiry is ahead and those started since the 1st, on the collections and date fields the project's
  own `docs/daily-health.md` or `server/domain` name. The document `admin-metrics/current` may
  outlive the screen that wrote it: it is not read. A count includes the test accounts: take them
  off or say they are in it. Sessions per day have no source there: leave them out of the report.
- Both go over the Firestore REST API with the observer token (keep the
  `.../databases/(default)/documents` URL single-quoted).
- New users since the previous pass: compare the total and the month's newcomers with the figures of
  the previous report (in the routine's session) or, failing that, give the month's count.
- Per day over 8 days, from the API request logs: requests, mutations (from the `operation served`
  lines), distinct devices (approximated by distinct `remoteIp`), app builds seen (first token of
  `httpRequest.userAgent`), 5xx count.
- Active accounts, per day over 8 days, in 24 hours and in 7 days: distinct accounts, by the source the
  project has (the `userId` of the `operation served` lines without the debug and end-to-end builds, else
  the sign-ins of Firebase Auth), which the report names. Counted, never listed. No source: "not
  measured", never zero.
- Content added in 24 hours and 7 days: a count aggregation (`runAggregationQuery`) on the app's
  main content collection, on its creation date field.
- Say plainly whether activity is rising, stable or falling, and whether a drop looks like an
  outage (5xx, failed jobs) or just usage. Bursts of hundreds of requests from one build a minute
  apart, often a simulator's Darwin version, are automated runs (captures, end-to-end tests), not
  users: say so rather than counting them. Requests whose user agent names the `.e2e`
  application id come from the nightly Android E2E run ([e2e-nightly](e2e-nightly.md)) on the
  test accounts: left out of the activity, like those accounts are left out of the users.

## 2c. Data quality
Records a reader would see as broken: no cover, no author, the same book twice. The project's
`scripts/data-audit.ts` reads the content collection once with the observer configuration (about
one read per record, no paid API, no AI) and writes a JSON report; each check carries `count`,
`byOrigin` (scan, store import, manual entry, a friend's copy…), `last48h` (the records created in
the last two days) and a `sample`.

- **The test accounts are left out**, and the report says how many records that took off: end-to-end
  suites run on production, and one import of theirs looks like a hundred broken records. Only the
  accounts of `TEST_USER_EMAILS`, found by the way the project's own `docs/daily-health.md` gives and
  named by id, never by address. When they cannot be found, say the counts include them.
- **A record's age is the document's own `createTime`**, which Firestore sets, never a date field
  such as `addedAt`: an import fills it with the date of the export, and today's faulty import would
  not show in `last48h`.

```bash
mkdir -p <data dir>/data-audit
bun scripts/data-audit.ts <data dir>/data-audit/$(date +%F).json
```

- Compare every count with the previous day's file. A rise, or any record in `last48h`, means
  something writes bad data **now**: open a few of those records (Firestore REST, single
  documents) and find the writer in the code from their origin. A stable stock of old records is
  a figure, not a finding.
- Some gaps are by design (a series catalogue written only when a reader first opens it, a field
  only one source fills): read the domain's types before calling one a defect.
- A code cause goes through step 4 like any other. A data repair is a forward-only migration in
  that pull request (the old stock is filled by the [data-catch-up](data-catch-up.md) routine); merging or deleting a reader's records is only
  proposed. A check that proves a false positive in the script is fixed in the script, the same
  way.
- Name records by reader id and title, never an email or a name. Keep the last 14 files.

## 3. Monitoring
- CI: `gh run list --repo moifort/vinarium --limit 30 --json databaseId,name,headSha,status,conclusion,createdAt`:
  any failed run on main in 24 h, Deploy first, including its migrations step, and every
  scheduled or manual workflow (TestFlight included). Repairing a red is the
  [ci-autofix](ci-autofix.md) routine's job, not this one's: a workflow whose latest run on main
  is still red after ci-autofix's last daily round is a finding at the top of the report, with
  what ci-autofix did about it (its open `claude/ci-*` pull request, its `decision` issue, or
  nothing: then it missed it).
- Cloud Scheduler, every job, never one summary line:
  `gcloud scheduler jobs list --project=vinarium-polyforms --location=europe-west3 --format=json`
  gives each job's schedule, state, last attempt time and status. Its runs over 8 days come from
  the request logs, `httpRequest.userAgent:"Google-Cloud-Scheduler"`: status and latency of each.
  A paused job, a non-200, a run near the function's timeout, a missed run (fewer runs than the
  schedule implies), or a latency that doubled is a finding.
- A job answering 200 is not a job doing its work. For each pass that keeps shared documents
  fresh (release watches, catalogues), read the age of what it refreshes (`checkedAt` and the
  like, with a `select` on that field only) and compare it with the pass's cadence and daily cap:
  a backlog older than the cadence, or nothing refreshed for days while documents are due, is a
  finding; documents not due yet because of a long cadence are a figure, said in plain words,
  since that is what readers see as "nothing new".
- The app configuration endpoint on the production host answers 200.
- App Store review and listing are out of scope; a red TestFlight or Release workflow is not.

## 4. Fix
For each real problem with a clear cause in code: fix it following the rules, verify (typecheck,
the three test families separately, linter, schema check if the schema changed, an app build for
app changes), commit without asking (conventional commits, English, `Co-Authored-By` trailer) on a
`claude/health-<date>` branch in a worktree, push it and open a pull request; fix what its checks
report, merge it once every check is green (`gh pr merge --squash --delete-branch`), then watch
every run of the merge commit on main, Deploy included, and fix forward the same way on failure.
Never push to main directly ([04-push.md](../rules/04-push.md#who-pushes-to-main)). Never touch the changelogs, never deploy or
terraform from the machine, never run migrations by hand.

Only propose, never apply: anything that changes what users see or can do, any infrastructure,
Terraform or secret change, anything with an unclear cause, and anything that would raise paid API
calls (state its cost).

## 4b. The other routines
List the last run of every other routine of this account (Sentry triage, CI autofix, upgrades,
deprecations). One that missed two cadences is a finding at the top of the report.

## 5. Report (short)
One-line verdict first (all fine / fixed / action needed from you). Then Costs (yesterday's total
and per service versus the 7-day average), Performance (p50, p95, 5xx, instances), Activity
(the two tables below, then the trend in one line), Data (each check: today, yesterday, of which in
48 h, and the cause of any rise), Monitoring
(CI, Deploy, and a table of every scheduler job: schedule, state, last run, status, runs over 8
days). Then "Fixed" (hashes, CI result per workflow) and "To decide".

**The two activity tables are in the report itself, on a quiet day too**, never replaced by a sentence:

1. Accounts, one row per figure: total, new since the previous report, new this month, premium, on trial,
   active in 24 hours, active in 7 days.
2. Use, one row per day (`Europe/Paris`) over 8 days: active accounts, requests of the published app,
   mutations, requests of development builds, content added. Sessions when the project measures them.

A figure the project does not record says "not measured", never zero, and a day still running says so.
Totals only: no identifier, name, email or IP address. The test accounts are left out, or said to be in.
