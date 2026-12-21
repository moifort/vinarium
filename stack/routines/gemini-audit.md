---
id: gemini-audit
scope: project
runtime: server
cadence: "30 23 * * *"
title: "Vinarium Gemini audit (nightly, rotating theme)"
---

Nightly audit of Vinarium by Gemini (repository `/Users/thibaut/Code/vinarium`), one theme a
night in rotation: **performance**, **security**, **backend code**, **frontend code**. This session
runs on Claude and orchestrates; Gemini (Neon, in the `holygemini` container) audits and codes.
Claude checks every finding in the code, picks what is worth fixing, has Gemini fix it on a
`gemini/*` branch, reviews the diff, and merges once every check is green. Report in the person's
language.

Requires `templates/pi6/holygemini/` installed and signed in on a paid plan, and its client
script `gemini.sh` in the Claude container. Without it, report that and stop.

## Standing authorisation
The person authorised this routine to have Gemini push branches named
`gemini/audit-<date>-<slug>` and open pull requests from them, and to **merge such a pull request
once every one of its checks is green** (none pending, none skipped by an error; an empty list is
not green), then to watch `main` to the end of its deploy. Nothing else: never push to `main`,
never merge a red, pending or partial pull request, never tag, never deploy by hand, never touch a
branch another session made. Every other rule of the project's `CLAUDE.md` and of the stack rules
applies.

## Talking to Gemini
`gemini.sh run --model <neon high> --mode plan|accept-edits --timeout 60m --json < prompt.md`
(`gemini.sh models` lists the exact model names, `gemini.sh usage` the quota, `gemini.sh sync`
puts its clone back on a clean `origin/main` and erases anything unpushed). Runs are serialised by
the container: a run waits for another session's to end. Each run is a fresh conversation: every
prompt carries the whole context it needs. `--mode plan` reads only; `--mode accept-edits` writes
in Gemini's own clone, never in this one.

## State between nights
`<data dir>/state.md` holds the date each theme was last audited, every finding with its status
(`open`, `pr <url>`, `merged`, `rejected`), and the quota read before and after each run. Read it
first; rewrite it last. Also read the nightly Claude audit's state (`nightly-audit`, read only): a
finding already there is never reported again here, and the reverse. A pull request the person
closed unmerged marks its finding `rejected`, never proposed again.

## 1. Last night's work
`gh pr list --state all --search "head:gemini/audit-"`: CI result, merged or not, comments. A
merged one: check the `main` runs of its merge commit by `headSha`; a red one is reported at the
top. **Never more than 2 open `gemini/audit-*` pull requests**: at the cap, audit and report only.

## 2. Tonight's theme
The least recently audited of the four in the state file. Quota first (`gemini.sh usage`): under
30 % left in the five-hour window or under 15 % for the week, report and stop.

- **Performance**: database reads per request (N+1, collection scans, read budgets in the tests),
  work repeated per request that could be done once, payload sizes, slow jobs; in the app, main
  actor work and needless re-renders. Never the cold start (scaling, warm instances, memory).
- **Security**: authorisation on every resolver and route (a reader reaching another's data),
  input validation, secrets in code or logs, injection, unsafe external fetches, dependency
  advisories (`bun audit` or equivalent), what a shared document exposes.
- **Backend code**: the documented architecture (domains, branded types, commands and queries
  apart, repositories private), error outcomes not mapped, dead code, deprecated fields past their
  window, business rules without tests.
- **Frontend code**: the app's guide (pure and connected views, atomic layout, loading, pagination,
  previews), data the app and the server read differently, dead code, missing tests.

Write Gemini a `--mode plan` prompt: the theme and its checklist above, the project's
`CLAUDE.md` and guides to read first, the commits of the last 24 hours to read too, and the
expected output: findings with severity (critical, major, minor), `file:line`, the problem, the
fix, and the proof (a test, a measure). Then **verify every finding yourself in the code**; drop
what does not hold and say so in the report (it measures Gemini).

## 3. One fix a night, by Gemini
The most severe verified finding that is safe without the person. **Never**: a visible UI change
(screen, copy, layout: those go through the board and two validations), a production data
migration, a paid API call added, a schema field removed, CI, Terraform, secrets, the cold start.
Those are reported, not coded.

`gemini.sh sync`, then a `--mode accept-edits` prompt: the finding, the fix, test first where the
code is testable, every check of `CLAUDE.md` run in its clone, then a conventional commit (English,
cause in the body), branch `gemini/audit-<date>-<slug>`, push, `gh pr create` (body: the finding,
the proof, `Found by the nightly Gemini audit`). It does not merge.

Then: read `gh pr diff` against the finding (nothing beyond it), watch `gh pr checks --watch`. A
red check or a diff that needs changing: one more Gemini prompt on the same branch with the log
or the request, at most **3 rounds**; still not right, comment on the pull request, leave it open
and report. All green and the diff right: rebase if `main` moved (through Gemini, same branch),
then `gh pr merge --squash --delete-branch`, and watch the `main` runs of the merge commit by
`headSha` to the end. A red caused by the change is reverted through its own pull request, merged
once green.

## 4. Report
Short, in the person's language: last night's pull requests (merged and green, red, reverted,
with links); tonight's theme and its findings by severity with `file:line`; the findings Gemini
got wrong; the fix and its pull request; what is left to the person and why; the quota used.
Then rewrite the state file.
