---
id: stack-upgrade
scope: project
runtime: server
cadence: "0 7 * * *"
title: Stack upgrades
---

Work on this project only. Check both the read-only Renovate inventory and existing
stack PRs. Verify the current version on main and the latest version on the registry: the inventory has a date,
stated in the report, and may offer what main already has or lack what was published since.
If an applicable update has no PR, use a dedicated worktree and branch to prepare it.
Use the stack label and an isolated dependency diff. Never duplicate an open upgrade.
Other dependencies belong to the [dependency routine](dependency-upgrade.md).

## Stack pull request
1. Check out the pull request's branch in the repository's clone, install dependencies, and
   follow the `stack-upgrade` skill shipped by the package in
   `.claude/skills/`: sync, migrations one by one with their checks, preflight, a comment on the
   pull request with one line per migration, merge only when every migration is `safe`, applied or
   not applicable, every check passes and CI is green. Otherwise label `stack:review` and leave it
   open.
2. A pull request left open by an earlier pass is taken up before anything else, as the skill says
   (Taking up a pull request left open): the list of migrations is read again on the branch brought up
   to `main`, the new ones and those noted not applicable are examined, and the comment says what changed.
3. Put the clone back on `main`.

## Limits
- Never edit the package's rules from a consumer project; a rule that is wrong is reported.
- Never force-merge, never force-push, never touch a pull request without the `stack` label.
- At most one pull request per project per pass.

## Report
Per project: pull request, version from and to, migrations applied, not applicable, needing
review, merged or left open with the reason.
