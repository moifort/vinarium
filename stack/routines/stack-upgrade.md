---
id: stack-upgrade
scope: machine
runtime: cloud
cadence: "0 7 * * *"
title: Upgrades (daily, after Renovate)
---

Apply the stack package upgrades Renovate opened overnight, on every project of the organisation.
Report in the person's language. The other dependency pull requests, minor and major, belong to
the [ci-autofix](ci-autofix.md) routine, which merges them once their checks are green.

## Discovery
The task's repositories are cloned at the start of the run: work in them. For each one, list the
open pull requests labelled `stack`:
`gh pr list --repo <owner>/<name> --label stack --state open --json number,title,headRefName`.
A pull request bumping `@moifort/stack` follows "Stack pull request"; anything else is left to
ci-autofix.

## Stack pull request
1. Check out the pull request's branch in the repository's clone, install dependencies, and
   follow the `stack-upgrade` skill shipped by the package in
   `.claude/skills/`: sync, migrations one by one with their checks, preflight, a comment on the
   pull request with one line per migration, merge only when every migration is `safe`, applied or
   not applicable, every check passes and CI is green. Otherwise label `stack:review` and leave it
   open.
2. Put the clone back on `main`.

## Limits
- Never edit the package's rules from a consumer project; a rule that is wrong is reported.
- Never force-merge, never force-push, never touch a pull request without the `stack` label.
- At most one pull request per project per pass.

## Report
Per project: pull request, version from and to, migrations applied, not applicable, needing
review, merged or left open with the reason.
