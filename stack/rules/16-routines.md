# Scheduled routines

An opted-in project uses the private supervisor and its own independent scheduled tasks.
Each uses an isolated checkout at the latest main revision. Rebase, test the resulting
revision, follow integration and verify the outcome. Keep evidence for retries and interrupted
runs. Never weaken a test, change product intent or exceed permissions to reach green.
Each task reports its own results and improvement proposals. A scheduled run never waits
for a proposal decision. Dependency updates belong exclusively to the dependency routine
and package migrations to the stack upgrade routine. The supervisor owns scheduling,
quota checks and project-specific runbooks. The catalogue below describes legacy defaults
for independent installations.

## When a routine cannot decide

Document blockers in the private task report. Shared improvements go to the private
approval inbox, where the person decides them once a day: the report names their ids and asks for
no decision ([00-collaboration.md](00-collaboration.md#where-feedback-goes)). Never publish a question,
decision or report externally without permission.

| Routine | Cadence, runtime | Does | Never |
|---|---|---|---|
| Sentry triage | Every night at 1:00, server, every app | Reads unresolved issues, fixes the cause in a `claude/sentry-*` pull request, merges it once CI is green and a check built the changed code (iOS included), watches `main` and Deploy, marks `resolvedInNextRelease`; ignores the noise until its next occurrence ([11-ops.md](11-ops.md#monitoring-and-sentry)); reads user feedback, fixes the confirmed bugs and submits the feature requests for validation | Pushes to `main` directly; merges a fix nothing built; marks plain `resolved`; ignores an issue without a threshold of one occurrence; builds a feature request without the person's yes |
| CI and pull requests | Once a day at 11:00, behind a shell gate; server, every repository checked out there | Any workflow red on `main` or a release tag, whatever started it (push, schedule, by hand): diagnoses the log, reruns a transient failure once, fixes it through a `claude/ci-*` pull request merged once every check is green and a branch run exercised the failed job, then runs the failed workflow again until green. Daily: every remote branch and every pull request, whatever its checks say: merges every green dependency pull request (majors included, each summarised from its changelog), repairs the red ones, reruns a cancelled or missing check, opens the pull request a routine branch was left without, deletes a merged routine branch, lists a person's branches, closes any pull request and deletes any branch idle for 7 days, Renovate's apart (an unmerged one archived under a tag `archive/<branch>` first, the tag deleted after 30 days). An infrastructure or account failure becomes a `decision` issue | Weakens a check to get green; pushes to `main` directly; pushes to or merges a person's branch; closes a pull request or deletes a branch with a commit in the last 7 days; moves or creates a release tag; touches a secret or infrastructure |
| Daily health | Noon, desktop, per app | Through the observer account: spend from the billing export, performance, monitoring; fixes and pushes what is code; reports cold starts as a figure | Proposes a warm instance; reads errors (Sentry's job) |
| Upgrades | Every morning after Renovate, cloud | Stack pull requests (label `stack`): the `stack-upgrade` skill, sync, migrations with their checks, merge when every migration is safe and CI is green | Force-merges; edits rules; touches a pull request without the `stack` label |
| Deprecations | Monthly, cloud, per app | Runs the deprecations script, removes what is removable, raises the build floor, pushes, watches CI and Deploy | Removes anything in grace or still asked; raises the floor by hand |
| iOS disk cleanup | Weekly, desktop, the machine | Trims old derived data, unavailable simulators, stale Swift package caches, Xcode caches; reports runtimes and `/tmp` to clean by hand | Deletes a runtime, an archive, a project or anything under `/tmp`; downloads a runtime |

## The person's requests are written down

Everything the person asks of a routine, in its session or anywhere else, outlives that session:
the same day, before the reply, it is written

- in the routine's own document on the machine (its instructions, or the "requests" section of
  its state file when the instructions are read-only there), with its date;
- in this package, when it holds for every project: the rule or the prompt in `routines/`,
  without a project's name or a person's, through a pull request.

The routine reads these requests first at every run. A newer request replaces the older text it
contradicts, which is corrected in the same edit. A request that lifts a guard lifts that one
alone, in the case it was given for.

A routine is independent of the others: another run being closed, late or failed never holds back
its own finished work. When run tracking refuses a reservation only because an earlier pass is
closed, the routine goes on and merges its own pull request, every check green, and says so in
its report. A file another session is changing, or a red, pending or missing check, still stops
it.

## Shipped by the package, installed on the machine

The routines' prompts live in `routines/` of this package, with placeholders for the project's
facts. A routine is `scope: machine` (one instance for every project: Sentry triage, stack
upgrades) or `scope: project` (one per project: daily health). `sync` renders them into the
project's `stack/routines/<id>.md`; the `stack-install` and `stack-upgrade` skills then create
the scheduled task from that file when it does not exist (named `<id>-<app>` for a project
routine) and update its prompt and cadence when it does, through the app's scheduled-tasks tools. A routine
is never edited by hand on the machine: the change goes into the package and reaches every machine
and project at the next version.

## Rules

- A routine verifies before committing, then goes through a pull request: it never pushes to
  `main` directly, it merges once every check is green, and it stays on it until `main` is green
  ([04-push.md](04-push.md#a-pull-request-has-one-owner-until-main-is-green)).
- Size shell and background-command timeouts for the full chained work (retries and mandatory
  cleanup included) so account or lock cleanup is never killed mid-flight; routine tracking
  accepts automatic background-wake turns on the same open occurrence while continuing to reject
  manual follow-up turns.
- A routine pushes at most three commits per pass (Sentry) or one (the others), and a report
  that says "pushed" always carries the CI result per workflow.
- A routine never asks the person in its session; a decision becomes a `decision` issue.
- A routine reads production through the observer account, never through the person's login.
- **A routine proves where it stands before it works.** The Bun it runs is the project's:
  `bun --version` equals `.bun-version`, or it uses that version from the machine's cache, or stops
  and says so. Its worktree exists: an empty path makes `cd ""` succeed in the shared checkout, so
  the path is tested (`[ -n "$wt" ]`), `git rev-parse --show-toplevel` answers it and `HEAD` is the
  commit expected, before any lock or script.
- **Room before installs.** `df -h` and `df -i` on the volume of the worktrees and of `TMPDIR`: `/tmp` is
  often a small memory disk shared by every session. Heavy installs go one after the other, with
  the worktree and `TMPDIR` on the disk, and a routine frees only what its own finished run left. A
  publication cut short by a full disk is resumed by looking at the remote branch and the pull
  request first.
- A routine that enriches records runs after the ones that create them.
- No workflow stays red on `main`: the session that pushed follows its CI and fixes forward, the
  CI and pull requests routine (`ci-autofix`) takes, once a day, every red run left, whatever
  started it, and the daily health routine reports one still red after that round.
- The daily health routine checks the last run of every other routine and reports one that
  missed two cadences: nothing else watches the routines.
- The routine's prompt lives in the machine's scheduled tasks; the skills it follows are shipped
  by this package.
