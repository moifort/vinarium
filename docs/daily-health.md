# Daily production health pass

The runbook of the `vinarium-daily-health` scheduled task: once a day, analyse the last 24 hours
of costs, performance, user activity and monitoring in production, fix what is broken, push the
fixes to `main` and watch CI. This file is the whole task: the scheduled prompt only points here,
so any change to the routine is made in this file and committed.

The final report is written in **French**.

## Scope

|                 |                                                                             |
| --------------- | --------------------------------------------------------------------------- |
| Repository      | This checkout: every command runs from its root                             |
| GCP project     | `vinarium-prod`, region `europe-west3`                                      |
| Backend         | Cloud Run `vinarium-server` (Bun), 1 GiB, 60 s timeout, scale-to-zero       |
| Request logs    | `resource.type="cloud_run_revision"`                                        |
| Production host | https://vinarium-server-okw6e376wq-ey.a.run.app                             |
| Costs           | `vinarium-prod.observer_billing.costs`, the export's rows of this project    |

**Error logs are out of scope.** Every `warn` / `error` is reported to Sentry and handled by the
separate 6-hourly `sentry-autofix-6h` routine. Never triage error logs or Sentry issues here.

**App Store / TestFlight is out of scope.**

## Ground rules

- Read [CLAUDE.md](../CLAUDE.md) first and follow it, with the stack rules it imports
  ([02-commits.md](../stack/rules/02-commits.md), [04-push-protocol.md](../stack/rules/04-push.md)):
  `bun` only, `bun run preflight` before commit and push, logging rules, API evolution rules.
- **Never touch any `CHANGELOG*.md`.**
- Work inline: never launch sub-agents.
- Other Claude sessions may be editing this checkout: commit only the files you changed, with an
  explicit pathspec. Never stash, reset, switch branches, amend or force-push. Recheck `git log`
  right before committing.
- The run is unattended: never ask clarifying questions, make reasonable choices and note them in
  the report. Take a write action only when this file asks for it; when in doubt, report.
- Never read or print API keys or secrets.
- Aggregate figures only: never names, emails, user ids or IP addresses in the report.

## 0. Preconditions

GCP access goes through one read-only service account, in a gcloud configuration of its own, so the
user's account is never touched. **Never fall back to the user's own gcloud login and never run
`gcloud auth login`.** This account only reads: never try to write anything to GCP with it.

| Use                                                                        | Configuration                                                                                                                |
| -------------------------------------------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------- |
| Production reads (logs, Monitoring, Cloud Scheduler, Cloud Run, Firestore) | `$HOME/.config/vinarium-observer/gcloud`, or the exported `CLOUDSDK_CONFIG` (account `vinarium-observer@vinarium-prod.iam.gserviceaccount.com`) |
| This project's costs (the view, and jobUser to query it) | the same configuration, queries run with `--project_id=vinarium-prod` |

```bash
for tool in gcloud bq jq gh; do command -v "$tool" >/dev/null || echo "$tool is not in the PATH"; done
export CLOUDSDK_CONFIG="${CLOUDSDK_CONFIG:-$HOME/.config/vinarium-observer/gcloud}"
gcloud config get-value account   # vinarium-observer@…, nothing else
gcloud auth print-access-token >/dev/null && echo ok
git pull --ff-only
```

- The commands run unchanged on macOS and on Linux: `jq` computes the dates, since `date -v` exists
  only on macOS and `date -d` only on Linux. A machine that keeps the observer elsewhere than under
  `$HOME` exports `CLOUDSDK_CONFIG` first.
- A tool reported missing is often installed outside the `PATH`: add its folder to the session's
  `PATH` rather than skipping the step.

- If the vinarium observer directory is missing or the check fails, skip every step that needs it,
  do what remains (CI, `/app-config`) and open the report with: « Le compte de lecture
  vinarium-observer n'existe pas ou ne répond pas : coûts, performances, activité et jobs planifiés non
  vérifiés », followed by the error.
- If `pull --ff-only` is refused, work on what is there and say so. Local commits ahead of
  `origin/main` belong to other sessions: mention them, never push them.

Scratch files (log dumps) go in the session's scratchpad directory, never in the repository:
set `SCRATCH` to that directory before running the commands below.

## 1. Costs

Cost plus credits per Paris day and per service (and SKU when something moves) over the last
8 days. The view holds this project's rows only (`infra/observer-billing.tf`). The export lags several hours: check
`MAX(export_time)` and say when yesterday is partial.

```bash
export CLOUDSDK_CONFIG="${CLOUDSDK_CONFIG:-$HOME/.config/vinarium-observer/gcloud}"
T=vinarium-prod.observer_billing.costs
bq query --project_id=vinarium-prod --use_legacy_sql=false --format=prettyjson \
  "SELECT MAX(export_time) m FROM \`$T\`"
bq query --project_id=vinarium-prod --use_legacy_sql=false --format=csv --max_rows=500 \
  "SELECT DATE(usage_start_time,'Europe/Paris') d, service.description s,
     ROUND(SUM(cost)+SUM(IFNULL((SELECT SUM(c.amount) FROM UNNEST(credits) c),0)),3) net,
     ROUND(SUM(cost),3) gross
   FROM \`$T\` WHERE DATE(usage_start_time,'Europe/Paris') >= DATE_SUB(CURRENT_DATE('Europe/Paris'), INTERVAL 8 DAY)
   GROUP BY d,s HAVING gross>0.001 ORDER BY s,d"
# SKUs first seen in the last 2 days
bq query --project_id=vinarium-prod --use_legacy_sql=false --format=csv \
  "SELECT sku.description, service.description, MIN(DATE(usage_start_time,'Europe/Paris')) first
   FROM \`$T\` WHERE usage_start_time > TIMESTAMP_SUB(CURRENT_TIMESTAMP(), INTERVAL 60 DAY)
   GROUP BY 1,2 HAVING first >= DATE_SUB(CURRENT_DATE('Europe/Paris'), INTERVAL 2 DAY)"
```

Flag:

- any service whose yesterday cost is more than 2× its 7-day daily average;
- the Gemini API above €3 in a day;
- any SKU first seen in the last 2 days (give its cost).

Trace a Gemini spike in the request logs: step, hour, and `httpRequest.userAgent` / `remoteIp` on
`/graphql` to tell whether one device caused it.

**Gemini answering 402 "prepayment credits are depleted" is critical**: put it at the very top of
the report. Only the user can top up.

## 2. Performance

### Request logs

`/graphql` requests of the last 48 hours: p50 / p95 / p99 of `httpRequest.latency`, 5xx rate,
slowest hours, last 24 h against the 24 h before.

```bash
export CLOUDSDK_CONFIG="${CLOUDSDK_CONFIG:-$HOME/.config/vinarium-observer/gcloud}"
gcloud logging read --project=vinarium-prod --freshness=2d \
  'resource.type="cloud_run_revision" AND httpRequest.requestUrl:"/graphql"' \
  --format=json --limit=50000 > "$SCRATCH/gql48.json"
jq -r '.[] | (.httpRequest.latency|rtrimstr("s")|tonumber)' "$SCRATCH/gql48.json" | sort -n |
  awk '{a[NR]=$1} END{print "n="NR, "p50="a[int(NR*.5+.5)], "p95="a[int(NR*.95+.5)], "p99="a[int(NR*.99+.5)]}'
```

Tell cold-start bursts from real slowness: list requests with their timestamps; a slow request
that is the first one after a long idle gap, followed by fast ones, is a cold start. If the server
logs one line per GraphQL operation, break latency and reads down by operation.

### Cloud Monitoring

Query the Monitoring REST API with the observer token, aggregated over the day (a raw
distribution point can carry no mean, so always align):

```bash
export CLOUDSDK_CONFIG="${CLOUDSDK_CONFIG:-$HOME/.config/vinarium-observer/gcloud}"
TOK=$(gcloud auth print-access-token)
q() { curl -s -H "Authorization: Bearer $TOK" -G \
  "https://monitoring.googleapis.com/v3/projects/vinarium-prod/timeSeries" \
  --data-urlencode "filter=metric.type=\"run.googleapis.com/$1\" AND resource.labels.service_name=\"vinarium-server\"" \
  --data-urlencode "interval.startTime=$(jq -rn 'now - 86400 | strftime("%Y-%m-%dT%H:%M:%SZ")')" \
  --data-urlencode "interval.endTime=$(date -u +%Y-%m-%dT%H:%M:%SZ)" \
  --data-urlencode "aggregation.alignmentPeriod=86400s" \
  --data-urlencode "aggregation.perSeriesAligner=$2" \
  --data-urlencode "aggregation.crossSeriesReducer=REDUCE_MAX" |
  jq -c '[.timeSeries[]?.points[]?.value]'; }
q request_latencies ALIGN_PERCENTILE_95            # ms
q container/startup_latencies ALIGN_PERCENTILE_99  # ms
q container/memory/utilizations ALIGN_PERCENTILE_99  # ratio of 1 GiB
q container/instance_count ALIGN_MAX
```

Flag: p95 above 2 s that cold starts do not explain, a regression above 50 %, memory p99 above
80 % of 1 GiB, requests near the 60 s timeout, or frequent cold starts.

**Scale-to-zero is a choice: never propose min instances.**

### Firestore

Look at Firestore usage only when a cost or latency spike points there. Production data may be
read (read-only) to explain it; never copy users' personal data into the report.

## 3. User activity

Aggregate figures only.

- **Users**: count aggregations on Firestore. Accounts are the `user-profiles` documents, those
  of the month have an `onboardingCompletedAt` since its 1st (UTC). Subscribers are the
  `entitlements` whose `expiresAt` is ahead (a refunded one still counts until that date), those
  of the month have a `startedAt` since its 1st, a free trial included.
- **Active users per day over 8 days**: the accounts Firebase saw sign in or refresh their token
  that day (UTC), each counted once, anonymous ones left out. A day missing from the answer had
  nobody; a line that starts with `error` means the count is unknown, never zero.
- **Per day over 8 days**: GraphQL requests, mutations (from per-operation logs if they exist),
  distinct devices (approximated by distinct `remoteIp`), app builds seen (first token of
  `userAgent`, `Vinarium/<build>`), 5xx count.
- **Content added** in the last 24 hours and 7 days: count aggregation on the `beverages`
  collection, field `createdAt`.
- Say plainly whether activity is rising, stable or falling, and whether a drop looks like an
  outage (5xx, failed jobs) or just usage. Bursts of hundreds of requests a minute apart from one
  build, often on a simulator's Darwin version, are automated runs (captures, e2e), not users:
  say so rather than counting them as activity.

```bash
export CLOUDSDK_CONFIG="${CLOUDSDK_CONFIG:-$HOME/.config/vinarium-observer/gcloud}"
TOK=$(gcloud auth print-access-token)
FS='https://firestore.googleapis.com/v1/projects/vinarium-prod/databases/(default)/documents'
count_since() { curl -s -H "Authorization: Bearer $TOK" -H 'Content-Type: application/json' \
  -X POST "${FS}:runAggregationQuery" -d "{\"structuredAggregationQuery\":{\"structuredQuery\":{
    \"from\":[{\"collectionId\":\"$1\"}],\"where\":{\"fieldFilter\":{\"field\":{\"fieldPath\":\"$2\"},
    \"op\":\"GREATER_THAN_OR_EQUAL\",\"value\":{\"timestampValue\":\"$3\"}}}},
    \"aggregations\":[{\"alias\":\"n\",\"count\":{}}]}}" |
  jq -r '.[0].result.aggregateFields.n.integerValue'; }
now=$(date -u +%Y-%m-%dT%H:%M:%SZ) month=$(date -u +%Y-%m-01T00:00:00Z)
echo "accounts $(count_since user-profiles onboardingCompletedAt 2020-01-01T00:00:00Z)"
echo "accounts this month $(count_since user-profiles onboardingCompletedAt "$month")"
echo "subscribers $(count_since entitlements expiresAt "$now")"
echo "subscribed this month $(count_since entitlements startedAt "$month")"
# Active users per day: a point ending at midnight closes the day before, named by its noon.
curl -sS -H "Authorization: Bearer $TOK" -G \
  "https://monitoring.googleapis.com/v3/projects/vinarium-prod/timeSeries" \
  --data-urlencode 'filter=metric.type="identitytoolkit.googleapis.com/usage/daily_new_signin_count" AND metric.labels.is_anon="false"' \
  --data-urlencode "interval.startTime=$(jq -rn 'now - 8*86400 | strftime("%Y-%m-%dT00:00:00Z")')" \
  --data-urlencode "interval.endTime=$(date -u +%Y-%m-%dT00:00:00Z)" \
  --data-urlencode "aggregation.alignmentPeriod=86400s" \
  --data-urlencode "aggregation.perSeriesAligner=ALIGN_SUM" \
  --data-urlencode "aggregation.crossSeriesReducer=REDUCE_SUM" |
  jq -rs 'if length == 0 then "error: no answer" elif .[0].error then "error: \(.[0].error.message)"
    else .[0].timeSeries[]?.points[]? |
      [(.interval.endTime[0:19] + "Z" | fromdate - 43200 | strftime("%Y-%m-%d")), .value.int64Value] | @tsv end'
for d in 1 7; do since=$(jq -rn "now - $d*86400 | strftime(\"%Y-%m-%dT%H:%M:%SZ\")")
  curl -s -H "Authorization: Bearer $TOK" -H 'Content-Type: application/json' -X POST \
    "${FS}:runAggregationQuery" -d "{\"structuredAggregationQuery\":{\"structuredQuery\":{
      \"from\":[{\"collectionId\":\"beverages\"}],
      \"where\":{\"fieldFilter\":{\"field\":{\"fieldPath\":\"createdAt\"},\"op\":\"GREATER_THAN_OR_EQUAL\",
      \"value\":{\"timestampValue\":\"$since\"}}}},\"aggregations\":[{\"alias\":\"n\",\"count\":{}}]}}" |
    jq -c "{days:$d, n: .[0].result.aggregateFields.n.integerValue}"
done

gcloud logging read --project=vinarium-prod --freshness=8d \
  'resource.type="cloud_run_revision" AND httpRequest.requestUrl:"/graphql"' \
  --format=json --limit=50000 > "$SCRATCH/gql8.json"
jq -r '.[] | [(.timestamp[0:10]), .httpRequest.remoteIp, (.httpRequest.userAgent|split(" ")[0]),
  (.httpRequest.status|tostring)] | @tsv' "$SCRATCH/gql8.json" |
  awk -F'\t' '{n[$1]++; ip[$1" "$2]=1; ua[$1" "$3]=1; if($4>=500) e[$1]++}
    END{for(d in n){c=0; for(k in ip) if(index(k,d)==1) c++; u="";
      for(k in ua) if(index(k,d)==1) u=u substr(k,12)" "; print d, n[d], c, e[d]+0, u}}' | sort
```

The Firestore URL holds parentheses: keep it single-quoted, or curl's output is not JSON.
Write `${FS}:runAggregationQuery` with braces: in zsh, `$FS:r` applies the `:r` modifier and
strips the URL, so Firestore answers a 404 page.

## 4. Monitoring

### CI and Deploy

```bash
gh run list --repo moifort/vinarium --limit 30 \
  --json databaseId,name,headSha,headBranch,status,conclusion,createdAt \
  --jq '.[] | [.createdAt,.name,.headBranch,.status,.conclusion,.headSha[:7],.databaseId] | @tsv'
gh run view <deploy-run-id> --repo moifort/vinarium --json jobs \
  --jq '.jobs[].steps[] | select(.name|test("Terraform|migration";"i")) | [.name,.conclusion] | @tsv'
```

Report any failed run on `main` in the last 24 hours, the Deploy workflow above all: production
only ships through it. Check that the last Deploy succeeded, including its "Terraform init +
apply" and "Run Firestore migrations" steps.

### Cloud Scheduler

```bash
export CLOUDSDK_CONFIG="${CLOUDSDK_CONFIG:-$HOME/.config/vinarium-observer/gcloud}"
gcloud scheduler jobs list --project=vinarium-prod --location=europe-west3 --format=json |
  jq -r '.[] | [(.name|split("/")[-1]), .schedule, .state, .lastAttemptTime, (.status.code//0), .httpTarget.uri] | @tsv'
gcloud logging read --project=vinarium-prod --freshness=8d \
  'resource.type="cloud_run_revision" AND httpRequest.userAgent:"Google-Cloud-Scheduler"' --format=json |
  jq -r '.[] | [.timestamp, .httpRequest.requestUrl, .httpRequest.status, .httpRequest.latency] | @tsv' | sort
```

For **each** job: schedule, state, last attempt time and status, then its runs over 8 days
(status and latency). Flag any non-200, any run near the 60 s timeout, or a missed run. Report
every job in a table, never as one summary line.

### `/app-config`

```bash
curl -s -o /dev/null -w "%{http_code} %{time_total}s\n" https://vinarium-server-okw6e376wq-ey.a.run.app/app-config
```

It must answer 200 (a few seconds is a cold start, not a failure).

## 5. Fix

For each real problem with a clear cause in the code:

- Fix it following [CLAUDE.md](../CLAUDE.md) and the stack rules: domain layout, logger, no
  `console.*`, deprecate rather than remove GraphQL fields.
- Verify with `bun run preflight` (run the test suffixes separately if `mock.module` leaks across
  files), and `bun run generate:graphql` if the schema changed. iOS changes: build with
  `xcodebuild` (`DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer`) on an existing
  simulator.
- Commit without asking for approval: conventional commits, English, explicit pathspec, the
  message ending with `Co-Authored-By: Claude <noreply@anthropic.com>`.
- Push directly to `main`, after the checklist of [04-push-protocol.md](../stack/rules/04-push.md):
  the user authorised it for this routine, and only for the fixes it makes. If
  `.github/workflows` changed and the HTTPS push is refused for lack of workflow scope, push to
  `git@github.com:moifort/vinarium.git` over SSH.
- After the push, watch every CI run of the pushed commit until all are finished, Deploy
  included. `gh run list --commit` returns nothing: filter on `headSha` in jq, then
  `gh run watch <id> --exit-status`. On failure, read `gh run view <id> --log-failed`, fix
  forward with a new commit, push, watch again.
- Never touch the changelogs. Never `terraform apply` or deploy from the machine that runs this. Never run
  migrations by hand.

**Do not apply on your own, only propose in the report:**

- anything that changes what users see or can do;
- any infrastructure, Terraform or secret change;
- anything whose cause is unclear;
- any change that would raise paid API calls (state its cost: calls × price).

## 6. Report

In French, short.

1. The verdict in one line: **RAS**, **problèmes corrigés**, or **action requise de votre part**.
2. Four sections, each in plain words:
   - **Coûts**: yesterday's total and per service, against the 7-day average.
   - **Performances**: p50 / p95 / p99, 5xx rate, instances, cold starts.
   - **Activité**: the two tables below, then the trend in one line, with the devices and the builds seen.
   - **Monitoring**: CI, Deploy, and a table of every scheduler job.
3. **Corrigé**: commit hashes and the CI result per workflow.
4. **À décider**: the proposals that need the user.

**The two activity tables are in the report itself, on a quiet day too**, never replaced by a sentence:

1. Accounts, one row per figure: total, new since the previous report, new this month, subscribers,
   on trial, active in 24 hours, active in 7 days.
2. Use, one row per day over 8 days: active accounts, requests of the published app, mutations,
   requests of development builds, wines added.

- The active accounts per day are the sign-ins of Firebase Auth (section 3), and the report names that
  source. Its days are in UTC. It counts accounts per day, so the 7-day figure is "not measured": the
  days added together would count one person several times.
- Nothing tells a trial from a paid subscription in an aggregate: "on trial" is "not measured". The
  subscribers of the month include the trials.
- A figure without a source says "not measured", never zero, and a day still running says so.
- Totals only: no identifier, name, email or IP address. The test account of the short production
  journey is created and deleted each night: say that the sign-ins include it.

If nothing else is wrong, say so in a few lines under the tables.
