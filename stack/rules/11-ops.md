# Operations

## Deployment goes through CI only

Never `terraform apply`, never a backend deploy, never a migration from the local machine. The
Deploy workflow on a push to `main` is the only path to production: build, `terraform
apply`, then `POST /admin/migrate`. If production looks stale, `gh run list --workflow deploy.yml`
first; fix the pipeline, never the machine.

## Migrations

Forward-only, sequential, no rollback, in `server/system/migration/migrations/`, registered in
its index, tracked in a `migration-meta` collection, triggered by `POST /admin/migrate` from the
Deploy workflow right after `terraform apply`. After a push that adds one, read that step's log
line (`{"outcome":"migrated","from":7,"to":8,"applied":1}`) instead of telling anyone to run it.

**The numbers of the index have no hole and no double**, which the unit test beside it refuses. Only the
last version applied is stored: 102 deployed before 101, still on another branch, would leave 101
skipped for good and without an error. The one that lands first takes the lower number; a number
already deployed never changes.

Between the push and the end of the deploy, a local server runs new code against unmigrated data:
errors in that window are expected.

**Migrate when** renaming a field, changing its structure, changing enum values, removing stale
data. **No migration** for a new optional field, a new collection, or changed query logic. Every
migration has its `.int.test.ts`.

## Indexes

Indexes follow queries: when a query changes, add the indexes it needs and drop the dead ones.
Only the necessary: a sort done in memory after the read needs none. The index file is the source
of truth read by Terraform, not a console action.

## API evolution

The GraphQL schema is not versioned: installed builds keep asking for what they were built
against, for weeks after a release. So the schema only grows, and what the app stops using leaves
in two steps.

1. **Deprecate, in the commit where the app stops asking.** The operations stop selecting the
   field or argument; the server marks it with a `deprecationReason` that names the version and
   the date it was deprecated and what replaces it (`"since 1.3 (2026-10-21): use coverSources"`).
   The resolver keeps working. `bun run schema:check` in CI refuses any breaking change that
   was not deprecated first.
2. **Remove, once no build on sale asks for it.** `bun run deprecations` finds, for each
   deprecated element, the first build whose operations no longer select it and compares it
   with what the store sells: removable when a build without it has been on sale for **fourteen
   days**, in grace until then, waiting while the store still sells a build that asks for it.
   One commit removes the removable elements (schema, resolver, the code and tests only they
   used) and raises the minimum supported build to the floor the script proposes, which sends
   older builds to the update screen at their next launch. Several releases in one day change
   nothing: the fourteen days count from the release that stopped asking, not from the next one.

The removal runs as a **scheduled routine** (monthly by default, see
[16-routines.md](16-routines.md)), and may be run by hand at a release. The comparison key is the
build number, never the marketing version. The gate fails open: if the configuration is
unreachable, the app stays usable. A deploy whose floor is above the build on sale fails: readers
must never be blocked with no update to install.

| Change | Breaks installed builds | What to do |
|---|---|---|
| Added field, query, mutation, optional argument, enum value | No | Nothing: an unknown enum value is read as a neutral one by the app |
| Field or argument the app stops using | No | Deprecate it in the same commit |
| Removal, rename, type change, argument made required, non-null made nullable | Yes | Deprecate first; the routine removes it fourteen days after a build without it is on sale |

## Scale to zero

Never a warm instance (`min_instance_count`), whatever the p95 says. Scaling to zero is the point;
cold starts are absorbed by the launch screen, and when traffic grows the users keep instances
warm. A p95 driven by cold starts is a figure to report, not an action item. `bun run rules:check`
refuses a `min_instance_count` or a `minInstances` above zero.

What is worked on instead is the cold start itself, **measured before it is changed**: the
`boot steps` line each instance logs says where a cold start goes, and a change is compared
locally on the built bundle before it is pushed. What the template already does and how to
measure: the `cold-start` skill.

**Nothing external loads before the port binds.** The entry bundle (`.output/server/index.mjs`)
imports Node builtins only: Firebase, Sentry, the App Store library, the GraphQL schema and
Apollo load on the first request that needs them (`ensureFirebase()`, `ensureSentry()`,
`getApollo()`), and the image is one executable compiled by `bun build --compile --bytecode`,
with no `node_modules`. A static import of an external package from a plugin, a middleware or a
module they reach puts it back on every cold start.

**The server waits as long as Cloud Run.** `Bun.serve()` closes a request that sends nothing for
10 s unless told otherwise, and a scheduled job or an AI call is often silent longer. The image
sets `NITRO_BUN_IDLE_TIMEOUT` to the service's `timeout` in `infra/function.tf` (Bun accepts
at most 255 s); changing one changes the other.

## Monitoring and Sentry

One Sentry project per side (`<app>-node`, `<app>-ios`), org `polyforms`. Triage of an issue:

1. Load the token from the local environment, never print or commit it.
2. Read the issue and its latest event through the API.
3. Walk the stack to the domain code, fix the cause, not the symptom.
4. For a serious functional bug, write the failing test before the fix.
5. Verify locally, commit.
6. Mark the issue `resolvedInNextRelease` (never plain `resolved`, so a regression is flagged)
   only after the push **and** a green pipeline. That takes it out of `is:unresolved` while the old
   build is still on sale: it is followed by hand until the build with the fix is, with the thresholds
   of [sentry-autofix](../routines/sentry-autofix.md#1b-fixes-not-on-sale-yet).

An app fix is judged on a build that has it. A green release workflow proves a submission, not a
version on sale: before calling an iOS error a relapse, or a fix confirmed, check the store of the
reader's country ([sentry-autofix](../routines/sentry-autofix.md) says how).

**No error is only good news when events still arrive.** Before concluding to a quiet day, read what the
project received: the `spans` dataset says whether the server and the version on sale still send, and which
scheduled jobs it saw. Traces are sampled (10 %): a run absent from it is never proof that it did not
happen, and a count is an extrapolation.

**No issue stays open without a reason.** One whose cause is understood and needs no code change
(a third party down, a timeout, a quota), one a deployed fix already covers, or one silent for
seven days with no usable lead is ignored until its next occurrence:
`{"status":"ignored","statusDetails":{"ignoreCount":1}}`, checked by reading the issue back.
Never an ignore without `ignoreCount`, which would hide the issue for good; never on a
regression, nor on an error the code mishandles. An issue that keeps coming back gets a fix
(retry, fallback, handling) before it is ignored again.

**User feedback is read every night.** The app's feedback form lands in Sentry under
`issue.category:feedback`, which the normal issue search leaves out: it is queried apart. A bug
confirmed in the code or an event is fixed and reported; a feature request is reported with a
proposal and built only once the person validates it. A feedback issue is never ignored
automatically, and the sender's identity is never looked up or written down unasked.

Source maps upload is part of the release workflow, never asked again.

## Backups and recovery

The `(default)` database has delete protection and seven-day point-in-time recovery. Until the
app has paying users, there is no backup outside it; from the first paying user, a weekly
managed export of the database to a bucket of the project (`gcloud firestore export`, run by
Cloud Scheduler, 90-day lifecycle on the bucket) is provisioned by Terraform: a deletion found on
the eighth day is then still recoverable. When data is lost (deleted documents, a failed
migration, a deleted database or project) follow the project's `docs/data-recovery.md` before
acting, and never restore the whole database over live writes.

## Secrets

A secret lives in the gitignored local `.env`, with `.env.example` beside it, and in the CI's
secret store. The chain to production: GitHub secret, Terraform variable, Secret Manager, function
environment. Every place a token is replicated is listed in `project-context.md`; a rotation that
forgets one is found by an outage. A local API key is distinct from production's; keys are
compared by fingerprint (`printf '%s' "$k" | shasum`), never displayed.

**A secret leaves in two deploys.** In the first, the service stops naming it and the secret stays,
with its value. The next one removes it from Terraform. Removed in one go, Terraform destroys the
secret before it updates the service, whatever `depends_on` or `create_before_destroy` say: an
instance started in between, or after a rollout that failed, finds no secret and does not boot, and
a service scaled to zero starts one at the next request.

## Dependencies

Use the [read-only inventory](12-ci.md#renovate-inventory) and keep the reason for each
local version constraint in the Renovate rule. Preserve compatibility bounds and test the
production install. Review existing upgrade PRs before opening a new one. Keep staging
checks for major changes where configured. Never treat missing checks as successful.

Read Dependabot alerts independently. Local Renovate lookups cannot certify the absence
of vulnerabilities. Prioritize a verified fix and check the alert after delivery. Report
unavailable access explicitly and never disable existing protection.

**An empty list of alerts proves nothing for a Bun project.** GitHub reads the direct dependencies of
`package.json`, not what `bun.lock` installs: some twenty packages out of several hundred. `bun audit` reads
the lock file, and completes the alerts:

- `bun audit --prod --json` for what production runs, `bun audit --json` for the build tools too, reported
  apart. Only the advisories not reported before are news.
- It exits 1 both on an advisory and on a registry it cannot reach. A JSON object on the standard output, `{}`
  included, is an answer; anything else is a check that failed, said so and never counted as zero.
- The report gives the number of packages checked (`bun pm ls --all`, its first line apart).
- Never `bun audit fix`. A fix inside the ranges already asked is taken as the
  [dependency routine](../routines/dependency-upgrade.md) says.
