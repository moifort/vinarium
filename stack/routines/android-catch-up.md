---
id: android-catch-up
scope: project
runtime: server
cadence: "0 4 * * *"
title: "Vinarium Android catch-up (nightly)"
---

Nightly Android catch-up of Vinarium (repository `/Users/thibaut/Code/vinarium`). This session
runs on Opus: it ports to Kotlin every iOS commit that reached `main` since the last port, opens
one pull request, lets CI build and test Android, merges it once every check is green and watches
`main`. Report in the person's language.

The routine runs on a server (a Docker host with Claude Code and Remote Control, no Xcode, no
Android SDK, no emulator): Android is built, linted and tested by CI only. Never try to install
the SDK.

## Standing authorisation
The person authorised this routine to push branches named `claude/android-<date>`, to open pull
requests from them, to **merge such a pull request once every one of its checks is green**, and to
watch `main` after. Nothing else: never push to `main` directly, never merge a red, pending or
partial pull request, never tag, never release, never deploy by hand. This routine is the one
place Android code is written outside a release; feature and fix sessions still leave
`android/` alone. A release still waits for the person's test on their own phone
([19-android](../rules/19-android.md)). Every other rule of the project's `CLAUDE.md` and of the
stack rules applies.

## The person's requests
Read them first; each new one is added the same day
([16-routines](../rules/16-routines.md#the-persons-requests-are-written-down)).
- Never wait on the iOS check for this routine's pull requests: they change `android/` alone.
- Never defer a port as too large or too visual. Where a test phone is plugged into the server,
  such a port is checked on it, under the phone's lock and never while the end-to-end run holds
  it, with the end-to-end build; the person's own copy of the app is never opened.
- Asked to catch up during the day, port every commit since `ported-up-to` at once, without
  waiting for the night.
- A build meant for a person is the signed release APK, with sign-in, never the end-to-end one.
- Another run's state never holds back this routine's own pull request once every check is green.

## State between nights
`<data dir>/state.md` (persistent across runs) holds the last iOS commit ported (`ported-up-to:
<sha>`), the pull requests opened with their outcome, and the iOS commits skipped with why. On
the first run, start from the last commit of `main` that touched `android/`
(`git log -1 --format=%H origin/main -- android`). Read it first; rewrite it last.

## 1. Last night's pull request
- `git fetch origin`. The previous `claude/android-*` pull request: merged and green on `main`,
  still open (its session still running in `tmux ls` is left alone), or red with its session
  gone, in which case tonight picks it up on the same branch rather than opening a new one.
- **One open `claude/android-*` pull request at a time.** While one is open and not picked up,
  no new one.

## 2. What to port
`git log --reverse --format='%H %s' <ported-up-to>..origin/main -- ios shared`. Keep the commits
that change the app's behaviour, screens, strings or GraphQL operations. Skip, and list with
why: iOS only plumbing (Xcode project, signing, iOS CI, previews, snapshot fixtures), docs,
commits already ported by hand (their Android counterpart already on `main`), and features the
Android guide says Android does not have. Nothing to port: read the list of texts below all the
same, then report in one line and stop when it is empty too.

**The texts forgotten.** `bun scripts/port-texts.ts` on `origin/main` lists those iOS shows and Android
never names, whatever the commits and the parity table say. Each one is read in its Swift file, then
ported tonight like a commit, or added to `android/texts-not-ported.json` with the reason it is wanted.
An exception the script calls no longer needed is removed. These edits go through tonight's pull
request; the list blocks nothing. A project without the script skips this and says so.

## 3. Port
1. Worktree on a new branch from `origin/main`:
   `git -C /Users/thibaut/Code/vinarium worktree add build/wt-android-<date> -b claude/android-<date> origin/main`.
   Work only there; the main checkout is shared with other sessions. `bun install`.
2. Read `CLAUDE.md`, `docs/android-guide.md` (mapping table, conventions) and the stack rule
   `19-android`. Work inline, never a subagent.
3. For each kept commit, oldest first: `git show <sha> -- ios shared`, then edit the Kotlin file
   of the same name (the mirror), keeping the Android conventions the guide names.
   Then read the final Swift file beside the final Kotlin one, not the diff alone: same order of
   sections, same labels, same conditions. A difference the guide does not list is ported too. GraphQL
   operations are shared: a moved or renamed fragment needs its Kotlin users updated. New or
   changed strings: regenerate them with the project's script (`bun scripts/android-strings.ts`).
   Run what runs here: `bun scripts/check-android-components.ts`, `bun scripts/port-texts.ts` once more, and the server checks if a
   shared file changed.
   **Then look for the end-to-end flows the port makes wrong**, when the project has some: each text the
   ported commits remove or change (the `-` lines of their diff), searched in `android/e2e/flows`
   (`grep -rnF "<text>" android/e2e/flows`), and each gesture they replace (a menu, a confirmation).
   A text the same diff puts back counts only when its screen or its place changed.
   The flows found are listed in the pull request. That is all: this routine changes no flow and runs no
   suite, and a list left empty does not prove the flows still hold.
4. One commit per ported iOS commit (conventional commit, English, scope of the iOS one, body
   saying what was ported, trailers `Ports <short sha>` and `Co-Authored-By`), and one for the texts
   forgotten. Never touch the changelogs.
5. Push the branch, open the pull request (`gh pr create`, title `feat(android): catch up with
   iOS up to <short sha>`, body listing each iOS commit ported, each one skipped with why, and
   the end-to-end flows touched, or that none was found).

## 4. CI, merge, main
1. Every check starts by itself on the pull request (Build Android: components check, lint, unit
   tests, debug build). `gh pr checks <number> --watch`. A red check: `gh run view <id>
   --log-failed`, fix the cause in Kotlin (a lint error at its cause, never a baseline), commit,
   push, watch again. At most **8 rounds**; still red after that, leave the pull request open with
   the last error in a comment, keep `ported-up-to` unchanged, and stop.
2. **All green: merge.** Every check passed, none pending or failed. `main` moved meanwhile:
   rebase on `origin/main`, push (`--force-with-lease`, this branch only), watch again; a
   conflicting rebase is aborted and reported, never forced. Then
   `gh pr merge <number> --squash --delete-branch`.
   When the project builds Android on pull requests alone, no build of `main` will come: check that
   the squash holds what was built, `git rev-parse <checked head>^{tree}` and
   `git rev-parse <merge commit>^{tree}` answering the same id, that the job really compiled that
   head, and that the build does not depend on the branch or the commit id. A difference is
   reported and built again.
3. **Watch `main` to the end**: the runs of the merge commit (find them by `headSha` in
   `gh run list --branch main --json databaseId,headSha,name,status,conclusion`), each to its
   conclusion. A red caused by the port is fixed forward on `claude/android-<date>-fix` through
   the same steps, or reverted by a pull request if not green within 2 rounds. A red unrelated
   to the port is reported, not touched.
4. Set `ported-up-to` to the last iOS commit ported, remove the worktree, rewrite the state file.

## 5. Report
Short, in the person's language: the iOS commits ported and skipped (with why), the pull request
and its outcome (merged and green on `main`, red, reverted), how far Android now lags (`git log
--oneline <ported-up-to>..origin/main -- ios shared | wc -l`), and anything that failed. Android
screens changed tonight are listed: the person tests them on their phone before the next release.

## 6. Hand over to the end-to-end tests
Last of all, every night, whatever happened above (merged and green on `main`, nothing to port,
or stopped red), when the project runs the [e2e-nightly](e2e-nightly.md) routine: write the
marker that starts it, today's date on the first line and how the night ended on the second:
`printf '%s\n%s\n' "$(date +%F)" "<merged <sha> | nothing to port | red, PR #<n> open>" >
<data dir>/done`. When a pull request was merged, write it only once Build Android of the merge
commit on `main` is green, or the two trees were found equal (step 4), so the tests install the
APK of `main` after the port. The host
starts the tests as soon as the file changes; never run them from this session.
