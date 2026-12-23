# Push

A push never starts on its own: only when the person asks for it explicitly. Then this checklist
applies in order, then the push, then the watch, then the cleanup.

## Who pushes to main

**Only the person's own development sessions, on their own computer, push to `main` directly.**
Every scheduled routine, on a server, in the cloud or on the desktop, reaches `main` through a
pull request: it pushes a `claude/<routine>-*` branch, opens the pull request so every check
runs (tests, typecheck, linter, schema, the app builds), merges it once every check is green, then
watches `main` to the end of its deploy. A direct push only runs what `main` runs, and on a
project whose `main` deploys, it ships before anything checked it. The aim, later, is pull
requests for everyone and no direct push to `main` at all.

A pull request is only worth its checks: every guard `main` runs before it deploys runs on the
pull request too (typecheck, linter, the three test families, the production build, the schema
check, the app builds in the configuration the release compiles), so green on the pull request
means green on `main`. A check list still empty is not green: wait until every workflow the
change triggers has reported (`gh pr checks <n> --watch`), then merge.

## A pull request has one owner until main is green

**Whoever opens a pull request, or takes one over, stays on it until it is green, merged, and
`main` is green after it.** Opening it, or reporting that its checks run, finishes nothing.

1. **Until it is green.** Come back at every change of its checks: read the failing log, fix the
   cause on the branch, push, watch again. Likewise for a conflict or a review comment. A check is
   never weakened, skipped or deleted to get to green.
2. **Merge it** once every check is green, by squash, on the head that was checked.
3. **Until `main` is green.** Watch every run of the merge commit to the end, Deploy included. What
   only `main` can prove, a nightly or end-to-end suite the change repairs, is replayed after the
   merge. A red is fixed forward by the same owner, in a new pull request that follows this same
   list.

A session that must stop first (a limit of rounds or time, a tool that is down) says what is left
and is woken for it: a watch on the pull request, or the next run of the routine, which takes its
own open pull request up before any new work. It hands back to the person only what needs the
person: a decision, a secret, an access, a release. It then says what blocks and what it tried.

## A linear main

`main` has no merge commit. Work lands by rebase or fast-forward; a pull request is merged by
squash (`gh pr merge <n> --squash`), and dependency bots use the squash strategy too. GitHub
enforces it: the repository disables merge commits (`allow_merge_commit=false`) and a ruleset
« main: linear history » (`required_linear_history` on the default branch) refuses a push that
carries one. A push refused for a merge commit is rebased on `origin/main` and pushed again,
never forced. Merge commits already in the history stay: the history is never rewritten.

## Before

1. **Generated code.** If an API contract moved, regenerate and commit the produced files, so the
   typed clients match what is deployed.
2. **Linter in write mode.** `bun run lint:fix`, commit what it fixed. CI is not a linter: a
   lint error is never discovered from a red pipeline.
3. **Every check, in one verdict.** `scripts/pre-push.sh`, started in the background so the
   build output never enters the conversation: the typecheck, the three test families run
   separately ([01-workflow.md](01-workflow.md#verification-before-a-commit)), the linter, the
   schema check when the schema moved, and, when the commits waiting touch the app, its full test
   suite and its Release compile. Everything goes to `build/pre-push.log`; the last line is
   `✓ pre-push: …` or `✗ pre-push: <step> failed`. A tree that passed is remembered (prose left
   out), so a push of docs alone answers at once. A ticket runs no app test suite: the suite
   runs once per batch, here. The end-to-end suites are not part of it
   ([01-workflow.md](01-workflow.md#no-end-to-end-run-in-a-session)).
4. **Nothing else moves.** No changelog (written at release only), no README, no screenshots:
   captures are regenerated at release, not at push.

The format of a generated artefact belongs to its generator, not to the linter: every generated
file added to the repository is excluded from the linter in the same commit.

## Workflow files

Pushing a change under `.github/workflows` needs a token with the `workflow` scope. If the push is
refused, push over SSH (`git push git@github.com:<owner>/<repo>.git main`); the lasting
fix is `gh auth refresh -s workflow`, interactive, the person's to run.

## After

The push is not finished until every pipeline run for the pushed commit has been watched to the
end, Deploy included, and the result stated per workflow.

```bash
gh run list --limit 10 --json databaseId,name,status,conclusion,headSha --jq '.[] | select(.headSha | startswith("<sha>"))'
gh run watch <id> --exit-status
gh run view <id> --log-failed
```

- `gh run list --commit <sha>` returns nothing on some machines: filter on `headSha` client side.
- zsh does not word-split an unquoted variable in a `for`: loop over `${(f)ids}` or paste the ids.
  Never report CI green without the final per-run status list.
- `gh run view --log` reads a local cache (`~/.cache/gh/run-log-*.zip`) even after the logs were
  deleted on GitHub: verify a deletion against the API.

A failure is **fixed forward**: find the cause, fix it with a new verified commit, push, watch
again until green. Never force-push, never amend a pushed commit. If the cause is outside the code
(infrastructure, a secret), say so instead of guessing.

## Cleanup after the push

A successful push closes the session's working set:

- leave shared simulators and other sessions running. Never shut down the whole pool.
- stop every process started for the task that is no longer useful: dev server, watcher,
  preview, background build;
- delete what the session generated and that is not meant to be kept: capture files, scratch
  scripts, temporary clones and worktrees (`git worktree remove`, then `git worktree prune`),
  backups of files taken before an edit. Derived data is not on that list: it is reused from
  build to build ([15-tooling.md](15-tooling.md#derived-data-and-disk));
- leave the working tree with nothing untracked that belongs to the session.

What is kept is what the repository holds; everything else was scaffolding.

## Install on the phone

When the push carried app changes next to backend changes, the install on the person's phone
follows the push, once Deploy is green ([10-ios.md](10-ios.md#physical-device)). An app-only
change was installed before the push.

## No CI for prose

Deploy, schema and test workflows carry `paths-ignore` for `site/**`, `docs/**`,
`screenshots/**`, `README.md`, `CLAUDE.md`: a push touching only those runs nothing but the
Pages workflow. For prose outside those paths, end the subject with `[skip ci]`. Never `[skip ci]`
on a commit that touches the site (it would stop Pages), and never put the served changelogs in
`paths-ignore`: the server deploys them.
