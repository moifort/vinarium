---
id: ci-autofix
scope: machine
runtime: server
cadence: "once a day at 11:00 (Paris), behind a gate script"
title: CI and pull requests (daily)
---

For supervised projects check failing workflows only in this repository. Leave all
dependency and stack updates, including existing PRs and their checks, to their respective
upgrade routines. The standalone procedure below applies only outside supervision.

Keep every CI of the repositories checked out under `/Users/thibaut/Code` green, without the person:
repair any workflow left red on the default branch or a release tag, whatever started it (a push,
a schedule such as a nightly TestFlight, a manual run, a tag); once a day, go over every branch
and every open pull request too, merge the dependency pull requests whose checks pass, and repair
the red ones. Write a report in the person's language. This routine runs on a server (a Docker
host with Claude Code and Remote Control, no Xcode, no Android SDK). Work inline, never a
subagent.

A red run nobody repairs is a broken promise to readers: a Release-only compile error once kept a
nightly TestFlight red two nights running, and a tester stayed on an old build until a person
noticed; dependency pull requests waited three weeks with every check green.

## One pass a day
The session that pushed follows its CI to the end and fixes forward
([04-push.md](../rules/04-push.md#after)); this routine repairs what is still red after that, and
red runs nobody pushed (a nightly TestFlight, a schedule, a tag). The host runs the
[gate script](#appendix-the-gate-script) once a day at 11:00, Paris time, after the nightly
workflows have finished. It writes `<data dir>/pending.json` (`{"daily": true, "runs": [...]}`)
and starts the session:

- **The red runs**: it lists each repository's runs (`gh run list --limit 200`), keeps the default
  branch and the release tags (`^[a-z-]*v[0-9]`), takes the latest completed run of each
  workflow, and hands over the ones that are `failure`, `timed_out` or `startup_failure`, less
  than 7 days old, never handed before (key: repository, run, attempt), at most 3 times for one
  workflow on one commit. A newer run of the same workflow hides an older red. Workflows GitHub
  manages itself (event `dynamic`, Dependabot) are ignored.
- **The daily round**: every repository, every red run, branch and pull request (step 5).

A lock younger than 3 hours stops the gate, so passes never overlap. The host runs the gate as the
scheduler's start condition (a systemd `ExecCondition`: exit 1 skips the pass, at no cost).

## Standing authorisation
The person authorised this routine, without asking them, to:

- push a branch `claude/ci-<run id>` and open a pull request from it for **every fix**, server
  code included: the pull request runs every check before anything reaches the default branch
  ([04-push.md](../rules/04-push.md#who-pushes-to-main)); never a direct push to the default
  branch;
- push fixes onto a dependency pull request's branch, and onto a red branch of a routine whose
  session is gone (step 5);
- on a `claude/*` branch whose routine session is gone (step 5): rerun a check that was cancelled,
  timed out or never ran, open the pull request a branch was left without, merge it under its own
  routine's rules, and delete the branch once the default branch contains all of it;
- close **any** pull request with no commit for 7 days, a person's included (Renovate's apart),
  and delete **any** branch with no commit for 7 days, merged or not; an unmerged one is first
  archived under a tag `archive/<branch>` on its last commit, so it can be restored, and that
  tag is deleted after 30 days (steps 4 and 5);
- **merge any dependency pull request, minor or major, once every one of its checks is green**,
  and merge its own `claude/ci-*` pull requests on the same condition;
- rerun a failed run (`gh run rerun`), start a workflow by hand on the default branch or on a
  branch of its own (`gh workflow run`), open or comment on issues labelled `decision`.

Nothing else: never push to the default branch directly, never tag (an `archive/<branch>` tag apart, step 5), never release, never deploy by hand, never terraform, migrate or touch a
secret, never force-push a branch it did not create, never
push to, rerun, merge or open a pull request for a person's branch, never close a pull request
or delete a branch that had a commit in the last 7 days (steps 4 and 5). Every rule of each project's `CLAUDE.md` and
of the stack rules applies: language, commit style, changelog never touched, verification before
commit, deprecate rather than remove an API field.

## Never make CI green by weakening it
A fix repairs the cause. It never deletes, skips, disables or loosens a test, a lint rule, a type
check, a schema check, a build step or a workflow condition; never adds `continue-on-error`,
`|| true`, `@ts-ignore` or a lint suppression to pass; never lowers a threshold; never holds a
dependency back to dodge a failure without a bound that says why (`allowedVersions` with its
`description`). A flaky test is made deterministic, not retried in a loop. When the only way to
green is to weaken a check, stop: it is a `decision` issue.

## State
`<data dir>/state.md` lists every run handled with its outcome (`fixed <commit or pr>`,
`rerun green`, `superseded`, `decision <issue>`, `gave up`), the open `claude/ci-*` pull requests,
the dependency pull requests merged or blocked, and the issues opened. Read it first; rewrite it
last. Remove each run from `pending.json` once handled; delete the file when done.

## 0. Lock (first)
Write `<data dir>/lock`; remove it at the end, also when stopping early. Remove the worktrees
earlier passes left behind (`git worktree prune`). The checkouts are shared with other sessions:
work only in worktrees, never commit, stash, reset or switch branch in a checkout. Run a command
that edits files only once `cd` into the worktree has succeeded (`cd <worktree> && ...`), never
after a chain that may have failed.

## 1. Still red?
For each run of `pending.json`: `gh run list --repo <repo> --workflow "<workflow>" --limit 5`.
A newer run of that workflow exists: in progress, watch it (`gh run watch <id> --exit-status`);
green, the run is `superseded`, nothing to do; red, handle the newer one instead. An open pull
request, or a commit on the default branch after the red one, that already fixes the cause:
watch it rather than fix it twice.
A workflow with no trigger but `workflow_call` never gets a newer run of its own: its next runs show
under the workflow that calls it. Its red is `superseded` only by a green run of the caller, after
the fix, whose job is named in the state (`gh run view <caller's run> --json jobs`).

## 2. Diagnose
Read the failure: `gh run view <id> --attempt <n> --log-failed` (stale logs survive in
`~/.cache/gh`: remove the run's cached file if what you read does not match the run), the job and
step that failed, and the annotations at the top of the run (an Xcode error is there, raw). Sort it:

- **Code**: a compile error (Release-only included), a failing test, a lint or format error, a
  schema break, a script or workflow file that is wrong, a dependency upgrade that broke the
  build. Step 3.
- **Transient**: a runner lost or cancelled, a network timeout, a registry or store answering 5xx,
  a simulator that did not boot, the same job green on a neighbouring run. Rerun once
  (`gh run rerun <id> --failed`) and watch it. Green: `rerun green`. Red again on the same error:
  sort it again, never a second blind rerun.
- **Infrastructure or account**: an expired secret, certificate or provisioning profile, an
  agreement to accept, a quota or prepaid credit used up, a permission refused, a billing limit,
  a service deprecated. No code fixes it. Open (or comment on the open one) a GitHub issue
  labelled `decision` in that repository: what failed, the log lines, what the person must do,
  how to rerun after. Report it at the top.
- **Unclear**: say what you found, open a `decision` issue, do not guess.

## 3. Fix
1. Worktree on a new branch from the default branch:
   `git -C <checkout> worktree add build/wt-ci-<run id> -b claude/ci-<run id> origin/<default branch>`
   (for a red pull request or branch, a worktree on that branch instead). Install dependencies as
   the project requires.
2. Reproduce what can run here (typecheck, tests, linter, schema check), then fix the root cause.
   Look for the same cause elsewhere (the same mistake in other files, the same symbol under the
   same condition) and fix it in the same change.
3. Verify what runs here, as the project prescribes. Never push a fix that fails a check run here.
4. Commit: conventional commit, English, body with the cause and the run's URL, then the
   `Co-Authored-By` trailer.
5. Push the branch and open a pull request (`gh pr create --label ci`, create the label if
   missing; body: the failed run, the cause, the fix, where else it was looked for, how it was
   verified); then step 4.

## 4. Verify, merge, run again
1. **Merge only what a run of the branch really exercised**: the job that failed must have run
   green on the branch. The pull request's checks count when they run that job in the same
   configuration (a Debug pull request build does not prove a Release-only fix). Otherwise start
   the failed workflow itself on the branch with its no side effect input
   (`gh workflow run <file> --ref claude/ci-<run id> -f <input>`, for instance an upload skipped)
   and watch it. When nothing on a branch can exercise the job, the pull request stays open for
   the person, labelled `ci`, and the report says so.
2. `gh pr checks <n> --watch`, once every workflow the change triggers has reported (an empty
   list is not green). Red: read the log, fix, commit, push, watch again. At most
   **4 rounds**; still red, leave the pull request open with the last error in a comment, open a
   `decision` issue, move on. All green: the default branch moved meanwhile, rebase on it, push
   (`--force-with-lease`, this branch only), watch again; a conflicting rebase is aborted and
   reported. Then `gh pr merge <n> --squash --delete-branch`.
3. **Run the failed workflow again until green**:
   - started by a push: the new commit's own runs are the new run; watch every one of them, by
     `headSha` (`gh run list --branch <default branch> --json databaseId,headSha,name,status,conclusion`;
     `--commit` returns nothing), deploy included;
   - started by a schedule or by hand: `gh workflow run <file> --ref <default branch>` (with the
     inputs the failed run had), then watch it;
   - started by a release tag: never move or create a tag. A transient failure is rerun
     (`gh run rerun`); a code fix on the default branch does not reach the tag, so the report says
     a new release tag is needed and a `decision` issue asks for it.
   Red again on a new cause: back to step 2, the same caps apply. A red the fix caused is fixed
   forward, or reverted, each through a pull request, if not green within 2 rounds.
4. Remove the worktree.

## 5. The daily round
Only when `daily` is true. For every repository:

1. **The default branch and the tags**: every workflow whose latest run is red, handed or not,
   gets steps 1 to 4 (the gate may have reached its cap: say so).
2. **Dependency pull requests** (labelled `dependencies`; the `stack` label apart, which the
   upgrade routine owns):
   - every check green and mergeable: merge it (`gh pr merge <n> --squash --delete-branch`), minor
     or major alike, then watch the default branch's runs of the merge commit as in step 4.3;
   - checks pending: watch them, within the pass;
   - a check red: diagnose it (step 2). A transient failure is rerun. A code failure is fixed on
     the pull request's branch (the code the new version requires, a workflow input a new major
     renamed), verified, pushed, watched, merged once green. A version that cannot work here (a
     peer it breaks, a runtime it drops) gets an `allowedVersions` bound in the Renovate
     configuration with its reason, through a pull request as in step 3.5, and the pull request is closed with
     that reason;
   - conflicting: tick the rebase box in the pull request body (`- [ ] <!-- rebase-check -->`
     becomes `- [x] <!-- rebase-check -->`) and leave it to the next Renovate run.
   For a **major** merged, find why it was offered and what it brings: the pull request body
   (Renovate pastes the release notes), else the package's releases (`gh release view` on its
   repository) or its `CHANGELOG`.
   Renovate's own branches (`renovate/*`, `dependabot/*`) are left to Renovate.
3. **Who owns a branch.** A `claude/*` branch belongs to the routine its prefix names
   (`claude/ci-*` this one, `claude/sentry-*` Sentry triage, `claude/android-*` the Android
   catch-up...). Its owner is **gone** when no session of that routine is running (`tmux ls`, the
   routine's lock or state file) and the branch has not moved for 24 hours; otherwise it is left to
   its owner, untouched. Any other branch is **a person's**: never pushed to, rerun, merged or
   opened as a pull request; it is closed or deleted only by the 7-day rule (steps 4 and 5).
4. **Every other open pull request**, whatever its checks say. Read them all
   (`gh pr view <n> --json statusCheckRollup`; an error of `gh` is not a missing check,
   [04-push](../rules/04-push.md#who-pushes-to-main)) and the workflows its changes should
   trigger. A check is green only when it succeeded: **cancelled, timed out, skipped where the
   change should run it, pending or queued for more than 6 hours, or missing is not green**, like an
   empty check list. For a routine's pull request whose owner is gone:
   - a check red: diagnose it (step 2), fix it on its branch (step 3 from its worktree), then its
     own routine's rules for merging;
   - a check cancelled, timed out or stuck: rerun it (`gh run rerun <id>`, `gh run cancel` first
     when stuck) and watch it; a workflow that never ran: start it on the branch
     (`gh workflow run <file> --ref <branch>`) when it takes a manual start, else close and reopen
     the pull request (`gh pr close <n> && gh pr reopen <n>`), which fires its `pull_request`
     workflows again. Cancelled again on the same commit: sort it (step 2; a concurrency group, a
     runner timeout), never a third blind rerun;
   - every check green: its own routine's rules for merging (Sentry triage: a check built the code
     it changes, iOS included), then watch the default branch as in step 4.3.
   A person's pull request is listed: number, title, age, the state of its checks.
   **A pull request with no commit for 7 days**, Renovate's apart, whoever opened it, that the
   rules above did not merge in this pass (a person's, one left for the person, one still red
   after its rounds): close it (`gh pr close <n> --comment "<why, the archive tag, how to bring
   it back>"`), then its branch goes as in the next step (archived when unmerged, then deleted).
   A `decision` issue it was waiting on stays open. Nothing stays open more than a week without
   moving: a pull request to keep gets a commit.
5. **Every remote branch, pull request or not.** List them
   (`gh api repos/<repo>/branches --paginate --jq '.[].name'`), leaving out the default branch,
   `gh-pages`, the release and publication branches the project's `CLAUDE.md` names, Renovate's,
   and the branches of an open pull request (the step above). For each, its distance to the
   default branch and its last commit
   (`gh api repos/<repo>/compare/<default branch>...<branch> --jq '{ahead_by, behind_by, status}'`,
   `gh api repos/<repo>/commits/<branch> --jq '.commit.committer.date, .commit.message'`). A
   branch is **merged** when `ahead_by` is 0, or when a pull request from it was merged
   (`gh pr list --head <branch> --state merged`) and it has no commit after that merge (a squash
   merge leaves it "ahead").
   A branch's **age** is the time since its last commit.
   - merged, a routine's, owner gone: delete it
     (`gh api -X DELETE repos/<repo>/git/refs/heads/<branch>`) and note it in the state;
   - ahead, a routine's, owner gone, no pull request ever: open one
     (`gh pr create --head <branch> --base <default branch> --label <its routine's label>`, body:
     the branch was left without a pull request, by which routine, what its commits do), then the
     step above within this pass;
   - **older than 7 days, whoever owns it, merged or not**: deleted. A merged one is deleted
     outright. An unmerged one (a person's, or a routine's whose last pull request was closed
     unmerged) is first archived on its last commit,
     `gh api repos/<repo>/git/refs -f ref=refs/tags/archive/<branch> -f sha=<sha>` (an existing
     `archive/<branch>` gets a `-<date>` suffix), then deleted, and the state records the day.
     A branch whose open pull request is younger than 7 days follows the step above;
   - younger than 7 days, a person's or a routine's whose last pull request was closed unmerged:
     listed with its age, merged or `ahead_by` and `behind_by`, its last commit's subject, and the
     day it will be deleted;
   - **`archive/*` tags older than 30 days** (their day in the state; a tag the state does not
     know gets today's day, and goes 30 days later): deleted
     (`gh api -X DELETE repos/<repo>/git/refs/tags/archive/<branch>`). The work is then gone.
6. **Scheduled workflows that did not run** (no run for twice their period) are listed.

## Limits
- At most 3 new pull requests per pass across all repositories, the deploy and release workflows
  first, pull requests opened for a branch left without one included; at most 3 open
  `claude/ci-*` pull requests per repository. At most 10 branches deleted per repository and
  pass, the oldest first, pull requests closed included; tags without a limit.
- Never touch infrastructure, secrets or migrations to make a run green. Never comment on a design
  board.

## Report (short, scannable)
Starts with what needs the person (`decision` issues, pull requests waiting for them, a release
tag needed). Then one block per run handled: repository, workflow, how it started, the cause in
one sentence, what was done (pull request, rerun, issue), the result of the run again.
On a daily round, the dependency updates merged (minor ones on one line each: package, from, to)
and, for **each major merged**: the package, `from → to`, why it was taken (a security fix, the
end of support of the old major, a feature or fix the project needs, or simply the current
major), and in two or three lines what the new version brings, from its changelog or release
notes. Then a **Branches** part, per repository: the routine branches deleted, the pull
requests opened for a branch left without one, the checks rerun and their result, then the
pull requests closed after 7 days without a commit, the branches deleted after 7 days (merged,
or archived with the command that restores them:
`git push origin archive/<branch>:refs/heads/<branch>`), the `archive/*` tags deleted and those
due within 7 days, the branches and pull requests younger than 7 days with the day they will go, the person's pull requests with their checks, and the routine branches
left to an owner still at work. A pass where every run was
superseded says so in one line.

## Appendix: the gate script
`detect.sh`, run on the host as the routine's user once a day at 11:00, the systemd start condition
of the routine's service. Exit 0 with `<data dir>/pending.json` written when there is work; exit
1 otherwise.

```sh
#!/bin/sh
# Gate of the ci-autofix routine: no Claude, costs nothing when there is nothing to do.
# Exit 0, with pending.json ({"daily": ..., "runs": [...]}) written, when a workflow is red on the
# default branch (or a release tag) of a repository under CI_AUTOFIX_CODE and was never handed
# over, or when the daily round is due (once a day from DAILY_HOUR, Paris time); exit 1 otherwise.
# For a trial: CI_AUTOFIX_DATA, CI_AUTOFIX_REPOS ("owner/name ..."), CI_AUTOFIX_BRANCH,
# CI_AUTOFIX_GRACE (minutes), CI_AUTOFIX_DAILY_HOUR.
set -eu
DATA=${CI_AUTOFIX_DATA:?the routine's data directory}
CODE=${CI_AUTOFIX_CODE:-/Users/thibaut/Code}
BRANCH=${CI_AUTOFIX_BRANCH:-main}
GRACE=${CI_AUTOFIX_GRACE:-20}   # minutes after the run ended: a run still being repaired is left alone
DAYS=7                          # an older red is left alone
MAX=3                           # passes at most for one workflow on one commit
DAILY_HOUR=${CI_AUTOFIX_DAILY_HOUR:-11}   # the daily round, once the nightly workflows are done
mkdir -p "$DATA"
touch "$DATA/handed.tsv"

# A pass still running (lock younger than 3 hours): no new prompt.
if [ -f "$DATA/lock" ] && [ $(( $(date +%s) - $(date -r "$DATA/lock" +%s) )) -lt 10800 ]; then
  exit 1
fi

REPOS=${CI_AUTOFIX_REPOS:-$(for d in "$CODE"/*/; do
  git -C "$d" remote get-url origin 2>/dev/null |
    sed -En 's#^(https://github\.com/|git@github\.com:)([^/]+/[^/]+)$#\2#p' | sed 's/\.git$//'
done)}

found=$(mktemp)
for repo in $REPOS; do
  # A gh failure (network, rate limit) is not a red: the next day tries again.
  gh run list --repo "$repo" --limit 200 \
    --json databaseId,attempt,workflowName,status,conclusion,headBranch,headSha,event,createdAt,updatedAt,url \
    2>/dev/null |
  jq -c --arg repo "$repo" --arg branch "$BRANCH" --argjson grace "$GRACE" --argjson days "$DAYS" '
    map(select(.event != "dynamic"))   # Dependabot and other workflows GitHub manages
    | map(select(.headBranch == $branch or (.event == "push" and (.headBranch | test("^[a-z-]*v[0-9]")))))
    | group_by([.workflowName, .headBranch == $branch])
    | map(max_by(.createdAt))
    | map(select(.status == "completed"
        and (.conclusion | IN("failure", "timed_out", "startup_failure"))
        and (.createdAt | fromdateiso8601) > (now - $days * 86400)
        and (.updatedAt | fromdateiso8601) < (now - $grace * 60)))
    | .[] | {repo: $repo, run: .databaseId, attempt, workflow: .workflowName, branch: .headBranch,
             sha: .headSha, event, url, failedAt: .updatedAt}' >>"$found" || true
done

pending=$(mktemp)
while IFS= read -r line; do
  [ -n "$line" ] || continue
  key=$(printf '%s' "$line" | jq -r '[.repo, .run, .attempt] | @tsv')
  streak=$(printf '%s' "$line" | jq -r '[.repo, .workflow, .sha] | @tsv')
  grep -qxF "$key" "$DATA/handed.keys" 2>/dev/null && continue
  # Past MAX passes on one commit the session has reported it: stop insisting.
  [ "$(grep -cxF "$streak" "$DATA/handed.tsv")" -ge "$MAX" ] && continue
  printf '%s\n' "$key" >>"$DATA/handed.keys"
  printf '%s\n' "$streak" >>"$DATA/handed.tsv"
  printf '%s\n' "$line" >>"$pending"
done <"$found"
rm -f "$found"

# The daily round: once a day, from DAILY_HOUR.
daily=false
today=$(TZ=Europe/Paris date +%Y-%m-%d)
if [ "$(TZ=Europe/Paris date +%H)" -ge "$DAILY_HOUR" ] &&
   [ "$(cat "$DATA/last-daily" 2>/dev/null)" != "$today" ]; then
  daily=true
  printf '%s\n' "$today" >"$DATA/last-daily"
fi

if [ -s "$pending" ] || [ "$daily" = true ]; then
  # Runs handed to a pass that never handled them (session gone) stay in the list.
  [ -f "$DATA/pending.json" ] && jq -c '.runs[]?' "$DATA/pending.json" >>"$pending"
  earlier=$(jq -r '.daily // false' "$DATA/pending.json" 2>/dev/null || echo false)
  [ "$earlier" = true ] && daily=true
  jq -s --argjson daily "$daily" '{daily: $daily, runs: .}' "$pending" >"$DATA/pending.json.new" &&
    mv "$DATA/pending.json.new" "$DATA/pending.json"
  rm -f "$pending"
  exit 0
fi
rm -f "$pending"
exit 1
```
