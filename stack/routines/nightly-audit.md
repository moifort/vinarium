---
id: nightly-audit
scope: project
runtime: server
cadence: "0 2 * * *"
title: "Vinarium code audit (nightly)"
---

Nightly code audit of Vinarium (repository `/Users/thibaut/Code/vinarium`). This session runs on
Opus and only audits and orchestrates: it reads the code, picks what is
worth fixing, and starts one coding session on Opus per fix. The coding sessions write the code,
push a branch, open a pull request and let CI tell them what does not compile. Report in the
person's language.

The routine runs on a server (a Docker host with Claude Code and Remote Control, no Xcode, no
Android SDK). Every session it starts shows up in the Claude app under that host's environment.

## Standing authorisation
The person authorised this routine to push branches named `claude/audit-<date>-<slug>`, to open
pull requests from them, and to **merge such a pull request once every one of its checks is
green**, then to watch `main` to the end of its deploy. A pull request runs every check (tests,
typecheck, linter, schema, the iOS and the Android builds) and deploys nothing; only the merge
reaches production. Nothing else: never push to `main` directly, never merge a red, pending or
partial pull request, never tag, never deploy by hand, never touch a branch another session made.
Every other rule of the project's `CLAUDE.md` and of the stack rules applies.

## State between nights
`<data dir>/state.md` (the host gives the directory, persistent across runs) holds the areas
already audited with their date, every finding reported with its status (`open`, `pr <url>`,
`merged`, `rejected`), and the sessions started. Read it first; rewrite it last. A finding already
in it is never reported twice; a pull request the person closed unmerged marks its finding
`rejected`, never proposed again.

## 1. Last night's work
- `git fetch origin`. For each `claude/audit-*` pull request (`gh pr list --state all --search
  "head:claude/audit-"`): CI result, merged or not, review comments. A session still running is
  left alone (`tmux ls`).
- A pull request merged: its worktree and local branch are removed if left behind, and the
  `main` runs of its merge commit are checked; a red one its session did not fix is reported at
  the top.
- A pull request red for more than one night with its session gone: one new coding session on
  the same branch picks it up (step 3), with the failing log in its brief.
- **Never more than 3 open `claude/audit-*` pull requests.** At the cap, no new coding session
  tonight: audit and report only.

## 2. Audit (read only)
Read the project's `CLAUDE.md`, its guides (architecture, iOS guide, Android guide) and the stack
rules, then audit one slice of the code per night, the least recently audited one in the state
file: a server domain, the GraphQL layer, a group of iOS screens, the jobs, the tests. Rotating
keeps each night small and the whole code base covered over a couple of weeks. Also read the
commits of the last 24 hours (`git log --since="1 day ago" -p origin/main`), always.

Look for:
- bugs: wrong logic, edge cases, error outcomes not mapped, races, data that two sides of one
  feature read differently (the app and the server, a list and the page it opens);
- performance: N+1 reads, collection scans, read budgets, missing indexes, main actor work and
  needless re-renders in the app;
- drift from the documented architecture: repository calls outside their domain, bare primitives
  instead of branded types, commands and queries mixed, connected and pure views mixed;
- dead code, deprecated API fields past their window (`bun run deprecations`), missing tests on
  business rules.

Verify every finding in the code itself; never report a hypothetical one. Each finding has a
severity (critical, major, minor), `file:line`, the problem and the fix.

## 3. Coding sessions (Opus)
At most **2 per night**, the most severe findings that are safe to fix without the person:
- **Never a visible UI change**: a screen, a copy, a layout goes through the board and two
  validations (project rule). Such a finding is reported, not coded.
- Never a migration of production data, a paid API call added, a schema field removed, a
  change to CI, Terraform or secrets: reported, not coded.
- Findings sharing one cause go to one session.

For each, create the worktree and start the session with the host's launcher (it trusts the
folder and opens the session in tmux with Remote Control):

```bash
git -C /Users/thibaut/Code/vinarium worktree add build/wt-audit-<date>-<slug> -b claude/audit-<date>-<slug> origin/main
<launcher> audit-<date>-<slug> "Audit · <slug>" /Users/thibaut/Code/vinarium/build/wt-audit-<date>-<slug> claude-opus-5-5 <brief file>
```

The brief is self-contained (the session knows nothing of this one) and says:
1. The finding: severity, `file:line`, the problem, the expected fix, how to prove it (the test).
2. Work only in this worktree, on this branch. Read `CLAUDE.md` and follow it, except that
   pushing **this branch** and merging its pull request once all green (step 7) are authorised.
   Work inline, never a subagent.
3. Test first where the code is testable. Verify what runs here before each push: typecheck,
   the three test families separately, the linter, the schema check when the schema changed.
4. If the project ports every change to Android, port it in the same branch.
5. Commit (conventional commit, English, body with the cause, `Co-Authored-By` trailer), push
   the branch, open the pull request (`gh pr create`, title the commit's, body with the finding
   and `Found by the nightly audit`).
6. **The code this host cannot build is built by CI.** Every check starts by itself on the pull
   request (the iOS build when `ios/` changed, the Android build when `android/` or a `.graphql`
   changed). Watch them with `gh pr checks <number> --watch`. A red check: read
   `gh run view <id> --log-failed`, fix the cause, commit, push, watch again. At most **6
   rounds**; still red after that, stop and say so in the pull request with the last error, and
   do not merge.
7. **All green: merge.** Every check listed by `gh pr checks` passed, none pending or skipped by
   an error. `main` moved meanwhile: `git fetch origin && git rebase origin/main`, push
   (`--force-with-lease`, this branch only) and watch the checks again; a conflicting rebase is
   aborted and reported, never forced. Then `gh pr merge <number> --squash --delete-branch`.
8. **Watch `main` to the end.** The merge commit starts the `main` workflows (deploy with its
   tests, schema, anything else): find them by `headSha` (`gh run list --branch main --json
   databaseId,headSha,name,status,conclusion`) and watch each to its conclusion. All green: say so
   in a comment on the pull request with the runs. One red: read its log; a cause in this change
   is fixed forward at once on a new `claude/audit-<date>-<slug>-fix` branch through the same
   steps 5 to 8; a fix not green within 2 rounds, or production broken meanwhile, is reverted
   instead (`git revert` of the merge commit on a branch, its own pull request, merged once
   green). A red unrelated to this change is reported, not touched.
9. Remove the worktree (`git worktree remove`) and stop.

## 4. Report
In this session, in the person's language, short:
- last night's pull requests: merged and green on `main`, red and why, reverted (with links);
- tonight's slice and its findings by severity, each with `file:line` and one sentence;
- the coding sessions started (name, branch) and the findings left to the person, with why
  (UI, migration, cost);
- anything that failed (gh, git, the launcher).

Then rewrite the state file.
