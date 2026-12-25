#!/usr/bin/env bash
# One push for everything that waits on main, whichever session merged it: the checks once, then
# the push of the very commit they passed on. Started in the background by the session the person
# said "push" to. It prints a few lines, the details are in build/pre-push.log.
#
#   scripts/push.sh    exits 0 when nothing waits any more, anything else when nothing was pushed
#
# One session at a time in the whole repository, worktrees included: a second one waits here, then
# finds its commits already gone and stops. The kernel holds the lock, so a session that dies
# frees it. The checks read the files on disk, so nothing else may live or change there: when the
# main checkout holds another session's files, it runs from a worktree, which it moves onto main.
set -uo pipefail

cd "$(dirname "$0")/.."
main_checkout=$(cd "$(git rev-parse --git-common-dir)/.." && pwd -P)
mkdir -p build "$main_checkout/build"

if [ "${PUSH_LOCKED:-}" != 1 ]; then
  export PUSH_LOCKED=1
  lock="$main_checkout/build/push.lock"
  # Neither hands the lock to what it runs: a build service left behind would hold it for ever.
  if command -v flock >/dev/null; then exec flock --close "$lock" bash scripts/push.sh; fi
  exec lockf -k "$lock" bash scripts/push.sh
fi

refuse() {
  echo "✗ push: $1"
  exit 1
}

git fetch --quiet origin main || refuse "origin cannot be reached"
commit=$(git rev-parse --verify --quiet refs/heads/main) || refuse "there is no local main"
git merge-base --is-ancestor HEAD "$commit" || git merge-base --is-ancestor HEAD origin/main ||
  refuse "this checkout has commits main lacks: merge them into main first, or start it from another worktree"
if git merge-base --is-ancestor "$commit" origin/main; then
  echo "✓ push: nothing waits, origin/main is at $(git rev-parse --short origin/main)"
  exit 0
fi
git merge-base --is-ancestor origin/main "$commit" ||
  refuse "origin/main has commits main lacks: rebase main on origin/main, then start again"
[ -z "$(git status --porcelain)" ] ||
  refuse "uncommitted or untracked files here would be checked and not pushed: start it from a clean worktree"
if [ "$(git rev-parse HEAD)" != "$commit" ]; then
  [ "$(pwd -P)" != "$main_checkout" ] || refuse "the main checkout is not on main"
  git checkout --quiet --detach "$commit" || refuse "this worktree cannot move onto main"
fi

# A worktree left on an older main holds its older packages.
[ ! -f bun.lock ] || bun install --frozen-lockfile >build/pre-push.log 2>&1 ||
  refuse "the packages do not install (log: $PWD/build/pre-push.log)"

waiting=$(git log --format='  %h %s' "origin/main..$commit")
files=$(git diff --name-only "origin/main...$commit")
if [ -f scripts/pre-push.sh ]; then
  verdict=$(bash scripts/pre-push.sh)
else
  verdict="✗ preflight"
  bun run preflight >build/pre-push.log 2>&1
fi || {
  printf '✗ push: nothing left, a check failed on these commits\n%s\n%s\n' "$verdict" "$waiting"
  echo "log: $PWD/build/pre-push.log"
  exit 1
}
if [ "$(git rev-parse HEAD)" != "$commit" ] || [ -n "$(git status --porcelain)" ]; then
  rm -f build/pre-push.passed
  refuse "files changed here during the checks, which prove nothing: start it again from a clean worktree"
fi
# The lock lives in the parent. Gone, this run was cancelled: another one may have started.
kill -0 "$PPID" 2>/dev/null || refuse "cancelled during the checks"

push_to() { git push "$1" "$commit:refs/heads/main" 2>&1; }
answer=$(push_to origin)
pushed=$?
# A token without the `workflow` scope cannot push a change of .github/workflows, SSH can.
if [ "$pushed" -ne 0 ] && grep -q 'workflow.* scope' <<<"$answer"; then
  answer=$(push_to "$(git remote get-url --push origin | sed -E 's#^https://([^@/]*@)?github.com/#git@github.com:#')")
  pushed=$?
  # A push to an address leaves origin/main where it was.
  git fetch --quiet origin main
fi
if [ "$pushed" -ne 0 ]; then
  tail -5 <<<"$answer"
  refuse "refused by origin"
fi

echo "✓ push: $(wc -l <<<"$waiting" | tr -d ' ') commit(s) pushed, origin/main is at $(git rev-parse --short "$commit")"
echo "$waiting"
later=$(git rev-list --count "$commit..refs/heads/main")
[ "$later" -eq 0 ] || echo "  $later more landed on main during the checks and wait for the next push"
if grep -q '^ios/' <<<"$files"; then
  echo "next: CI to the end, then one install on the phone, after Deploy when this push started one"
else
  echo "next: CI to the end, nothing to install"
fi

# A machine whose owner shuts the simulators after a push does it from a hook, which only sees a
# `git push` typed by a session.
hook="${HOME:-}/.claude/hooks/shutdown-simulators-after-push.sh"
[ ! -x "$hook" ] || "$hook" <<<'{"tool_input":{"command":"git push"}}' >/dev/null 2>&1
exit 0
