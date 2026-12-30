# Commits

## The history is the golden source

The commit history is the source of truth for what was done and why. Every message is written for
the reader who comes back months later, Claude included: what changed, the decision behind it, the
alternative rejected, the cost of a paid call, the issue or feedback that triggered it. Before
taking a decision, read the history (`git log`, `git log -S`, `git blame`): what was tried, what was
reverted and why, which direction was chosen. A good split (one decision, one commit) and a good
message are what make that reading possible.

## Format

Conventional commits: `type(scope): subject`, English, lowercase, imperative, no trailing period.
Types: `feat`, `fix`, `refactor`, `perf`, `docs`, `test`, `chore`, `ci`. The scope is the business
domain deduced from the paths touched, never an invented taxonomy; a cross-cutting change takes
`deps`, `ci`, `config`. A commit needing two scopes is probably two commits.

The body explains the why, the decision taken and the alternative rejected, and states the cost of
a paid API call. It never paraphrases the diff. Every commit ends with the `Co-Authored-By`
trailer.

A commit that touches only documentation, a README, specs, or anything that does not change the
code, the served content or the app's strings ends its subject with `[skip ci]`: a full pipeline
with a deployment is not spent on prose. Never on a commit that touches the site (Pages would not
publish) or the served changelogs. See [04-push.md](04-push.md#no-ci-for-prose).

## Never ask

Neither the message nor the split is submitted for approval. Decide, write, commit.

## Granularity

One finished task, one commit, as soon as its verification passes. Group coherently; never bundle
unrelated tasks, so that a rollback is a clean revert. Stage explicit paths only: never `git add
-A`, `git add .` or `commit -a`.

## Iteration rounds are one commit

When the person iterates on one piece of UI round after round (a text size, an offset, a height
of the same card), the result is one commit describing the final state, not one per round:
keep amending that piece's own last commit, or squash the rounds before the push. Only while
they are unpushed, only after re-reading HEAD (below), and never across someone else's commit.

## Amend

Prefer a new commit to an amend, even when an earlier message has become inaccurate: an extra
commit costs nothing, a clobbered one costs someone else's work. When an amend is warranted,
re-read `git log -1` in the same command as the amend, never from a HEAD observed earlier.

## Branch

Work lands on `main`. No feature branch, no pull request, unless asked.

## Several sessions on one project

When several Claude sessions work on the same project at once, **only one of them changes code
in the main checkout**. As soon as a second session starts changing code, it moves into its own git
worktree (`<project>/build/wt-<session>`, on a branch of its own) and merges into `main` when
its task is done. If it already edited files on `main`, it carries only its own files over
(`git diff -- <its files>` applied in the worktree, then `git checkout -- <its files>` on
`main`) and leaves every other session's files untouched. An orchestrating session enforces
this: when it hands code work to a child while another is already changing code, the brief tells
the child to work in a worktree. The merge is part of the person's validation (« Valider et
fusionner dans main »): on that yes, the child rebases onto `main`, fast-forwards `main`, then
removes its worktree. It never pushes, and never offers to: [Push](#push). When the child is done, the orchestrator checks that the worktree is
gone, its branch merged and deleted, and `main` clean (`git worktree list`, `git branch`,
`git status`), and cleans up whatever the child left. It does the same sweep on each of the
person's messages: a worktree with no live session is removed without asking. If it holds
uncommitted or unmerged work, that work is first saved as a patch under `build/stale-worktrees/`
(`git diff` plus `git log main..HEAD -p`), and the person hears of it in one line. A fresh worktree lacks the
gitignored files the build needs (app secrets, Firebase plist, package resolution, generated API
client): copy them from the main checkout first, see [15-tooling.md](15-tooling.md).

**A session that waits checks that the one it waits for is alive.** Files left modified on `main` block
the merges and the installs of everyone, and an interrupted session never comes back for them. After
five minutes, look for who holds them in the list of sessions (`ListAgents`, `t3_thread_list`);
`scripts/orchestrator-sweep.sh`, where the project has it, gives the age of the oldest one and the
holder of each slot. An age signals, it decides nothing:

- the session is active, or there is a doubt: wait;
- it stopped, and the person had validated the work in its last exchange: wake it, or finish the work;
- it stopped before that: the work becomes a patch, proven on the last commit before any file is
  freed, and the person hears of it in one line, with the link of the session and the names of the
  untracked files, which stay where they are.

```bash
mkdir -p build/stale-worktrees && patch="$PWD/build/stale-worktrees/$(date +%F-%H%M%S).patch"
git diff --binary HEAD >"$patch" && git ls-files --others --exclude-standard
index=$(mktemp -u) && GIT_INDEX_FILE=$index git read-tree HEAD
GIT_INDEX_FILE=$index git apply --cached --check "$patch" && rm -f "$index"
```

Only once the last line succeeded are the files of the patch, and no other, given back to `HEAD`.

**No session hands back with tracked files modified on `main`**: they are committed, or they move to a
branch in a worktree, even when only the person's answer is missing.

Fallback rules when two sessions share a checkout anyway:

- commit with an explicit pathspec (`git commit -- <files>`), and before that, check `git diff`
  of every file outside your own folders: a file carrying someone else's changes is never staged
  into the shared index;
- never split the hunks of a generated file (an exported schema): a zero-context patch applies at
  the wrong place silently. Parse the staged blob before committing, or regenerate it whole;
- after committing, once other sessions have committed on top, grep `main` for your
  change before reporting it done: a stale copy of a file committed by another session can undo
  it.

## Push

Never on your own initiative, and never asked about. Several sessions finish within minutes of each
other: one push each means as many runs of every check, deploys and installs for the same result.

- **A session ends once its work is on `main`**, with one line that says what waits: « Merged into
  `main`, 3 commits wait for a push ». The count is `git rev-list --count origin/main..main`. When
  the oldest one dates from an earlier day, the line says so: until the push, that work exists on
  this machine alone.
- **It asks neither to push nor to install**, and no choice it offers contains either: « Validate
  and merge », never « Validate, merge and push ».
- **The person says "push" once, in any session.** It takes everything that waits on `main`, the
  commits of the other sessions included: a commit on `main` was validated by its merge. The
  checklist of [04-push.md](04-push.md) applies.

The one exception: a scheduled routine the person
has explicitly authorised to push (see [16-routines.md](16-routines.md)) pushes its own fixes and
watches CI like any push.
