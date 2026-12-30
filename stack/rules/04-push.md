# Push

A push never starts on its own: only when the person asks for it explicitly, and no session asks
whether to push ([02-commits.md](02-commits.md#push)). Then this checklist applies in order, then
the push, the watch, the install and the cleanup.

## One push for everything that waits

**A "push" takes all of `main`, whichever session it is said to**: one run of the checks, one push,
one deploy, one install, one report. A session never pushes its own commits alone and leaves the
others behind.

`scripts/push.sh` does it, started in the background. It runs the checks of the list below, then
pushes the very commit they passed on, and prints what left. Never a `git push` to `main` typed by
hand beside it.

- **One session at a time.** The script holds a lock for the whole repository, worktrees included. A
  second session told "push" waits, then finds its commits gone: « nothing waits ». It stops there,
  and leaves the watch and the install to the first.
- **From a checkout where nothing else lives.** The checks read the files on disk: another session's
  unfinished files would be tested and not pushed, and a merge into the main checkout changes them
  under the checks. The script refuses both. While other sessions work, it runs from a worktree with
  the gitignored files copied ([02-commits.md](02-commits.md#several-sessions-on-one-project)), which
  it moves onto `main` and whose packages it installs itself.
  Never stash or commit another session's files to get there.
- **A red check pushes nothing.** The script names the commits that waited. The session that pushes
  finds the one at fault and fixes it on `main` with a new commit, whoever wrote it, unless the
  session that wrote it is already on it.
- **What lands on `main` during the checks waits** for the next push: it was not checked.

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

**An error of `gh` is not a missing check.** A loop that waits on checks reads them with `gh pr view --json
statusCheckRollup` (the `gh` of a server may refuse `--json` on `gh pr checks`), and tells three things
apart: a check still running or an empty list, where it waits; a verdict, where it stops; a `gh` that
fails, where it stops at the third failure in a row with its message. It has an end in any case.

```bash
# checks: waits for the verdict of pull request $pr of $repo
failures=0
end=$((SECONDS + ${limit:-3600}))
while [ "$SECONDS" -lt "$end" ]; do
  if said=$(gh pr view "$pr" -R "$repo" --json statusCheckRollup --jq '
      [.statusCheckRollup[] | if .status then
         (if .status == "COMPLETED" then .conclusion else "PENDING" end) else .state end]
      | if length == 0 or any(. == "PENDING" or . == "EXPECTED") then "waiting"
        elif all(. == "SUCCESS" or . == "SKIPPED" or . == "NEUTRAL") then "green"
        else "red" end' 2>&1); then
    failures=0
    case "$said" in
      green) echo green; exit 0 ;;
      red) echo red; exit 1 ;;
    esac
  else
    failures=$((failures + 1))
    if [ "$failures" -ge 3 ]; then echo "gh failed: $said" >&2; exit 2; fi
  fi
  sleep "${pause:-30}"
done
echo "no verdict in time" >&2
exit 2
```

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

**The head that is tested contains `main`.** After bringing `main` into a branch, and before any check:
`git merge-base --is-ancestor origin/main HEAD`. A merge or a rebase that failed behind a pipe
(`git merge … | tail`) leaves the old base, whose checks pass and prove nothing. Without a git
identity on the host the merge fails too: the agent gives its own through `GIT_AUTHOR_*` and
`GIT_COMMITTER_*` for that command, never the person's, and changes no git configuration.

**A pull request edited is read back**, and an empty text is never sent. Where `gh pr edit` stops on
`projectCards`, it changed nothing: `gh api -X PATCH` does it with the same token. A read that failed
leaves an empty file behind its redirection, which that call sends without an error. So the first error
stops, every `gh` command names the repository, and the file is tested before it leaves:

```bash
# body: reads the body of pull request $pr of $repo, edits it, sends it, reads it back
set -euo pipefail
file=$(mktemp)
gh pr view "$pr" -R "$repo" --json body --jq .body > "$file"
# the edit of "$file" goes here
test -s "$file"
gh api -X PATCH "repos/$repo/pulls/$pr" -F body=@"$file" --silent
gh pr view "$pr" -R "$repo" --json title,body
```

Reading back stays due: a text cut short is not empty.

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
3. **Every check, in one verdict.** `scripts/push.sh` runs `scripts/pre-push.sh` (the preflight in a
   project without an app), in the background so the build output never enters the conversation: the
   typecheck, the three test families run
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

Pushing a change under `.github/workflows` needs a token with the `workflow` scope. When the push is
refused for it, `scripts/push.sh` pushes over SSH. The lasting fix is `gh auth refresh -s workflow`,
interactive, the person's to run.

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

The "push" covers the install: when it carried app changes, the session that pushed installs the
pushed commit on the person's phone, once, as soon as Deploy is green, without asking
([10-ios.md](10-ios.md#physical-device)). A push that starts no Deploy is installed at once.

## No CI for prose

Deploy, schema and test workflows carry `paths-ignore` for `site/**`, `docs/**`,
`screenshots/**`, `README.md`, `CLAUDE.md`: a push touching only those runs nothing but the
Pages workflow. For prose outside those paths, end the subject with `[skip ci]`. Never `[skip ci]`
on a commit that touches the site (it would stop Pages), and never put the served changelogs in
`paths-ignore`: the server deploys them.
