---
name: stack-upgrade
description: Use when a reviewed inventory or a Renovate pull request bumps @moifort/stack in a project, to sync the rules and apply the version's migrations.
---

# Upgrade the stack in a project

1. Confirm the recommendation or pull request bumps `@moifort/stack`. If no matching PR exists,
   verify the registry and main, then prepare a dedicated upgrade PR. Never duplicate one.
2. In the pull request's branch, brought up to `main` first
   (`git merge-base --is-ancestor origin/main HEAD` must succeed, or stop): `bun install`, `bunx stack sync`, commit
   `chore(stack): sync to <version>`.
3. Read the **Upgrade** part of every `CHANGELOG.md` section between the two versions
   (`node_modules/@moifort/stack/CHANGELOG.md`), then `bunx stack migrations <old> <new> --json`: the migrations between the two versions, for
   this project's stacks, in order.
4. For each migration, in order:
   - read the rule it points to and its body (what changes, how to find it, how to fix it,
     when it does not apply);
   - find the affected code, fix it, run its `check` command until it exits 0;
   - commit `refactor(<scope>): <migration id>`;
   - when it does not apply, note why and commit nothing.
5. `bun run preflight` (and `bun run ios:build` with the ios stack). A failure caused by a
   migration: revert that migration's commit and mark it `needs review`.
6. If the version changed a routine (`stack/routines/`), update the scheduled task.
7. Edit the title or the body when the version changed, and read them back: where `gh pr edit` fails on
   `projectCards`, use `gh api -X PATCH repos/<owner>/<repo>/pulls/<n>`. Stop at the first error, with
   `-R <owner>/<repo>` on every `gh` command, and `test -s <file>` before a file is sent as the body: a
   read that failed leaves an empty one (`stack/rules/04-push.md`).
   Comment on the pull request: one line per migration, its outcome (applied, not applicable,
   needs review) and the files touched.
8. Merge only when every migration is `safe`, each applied or not applicable, every `check`
   passes and CI is green. Otherwise label `stack:review` and leave it open.

## Taking up a pull request left open

`main` moved while it waited, and may have brought a stack, an app or a folder. At each return, once
the branch contains `main`:

1. Run `bunx stack migrations <old> <new> --json` again and compare it with the list of the last comment.
2. Handle the migrations that are new, and read again each one noted not applicable. Those applied are
   not played again while their `check` passes.
3. Comment what changed: the migrations added, the outcomes that moved and why, or that nothing did.

This gives no new right to merge: step 8 holds as it is.

Never edit `stack/` by hand, never edit a rule from a project: a wrong rule is reported.
