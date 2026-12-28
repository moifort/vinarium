#!/bin/bash
# What pi6's key may do on the Mac, and nothing else: the forced command of its line in
# ~/.ssh/authorized_keys (docs/ops/e2e-ios.md). pi6 names the action as the SSH command:
#
#   ssh mac status    whether a run could start now: session, simulator, locks, sleep
#   ssh mac run       update the night checkout to origin/main, then play ios/e2e/run.sh from it
#   ssh mac results   the last run's report, JUnit, logs and failure captures, as a tar on stdout
#
# The night checkout is a clone of its own (~/Code/vinarium-e2e), never a worktree of the working
# checkout: a run never touches the code someone is editing, and no worktree sweep removes it.
# This file runs from the working checkout: a change to it applies once that checkout has it.
set -uo pipefail

WORKING=${VINARIUM_WORKING_CHECKOUT:-$HOME/Code/vinarium}
NIGHT=${VINARIUM_NIGHT_CHECKOUT:-$HOME/Code/vinarium-e2e}
E2E_DATA=${E2E_DATA:-$HOME/.claude/taches-donnees/vinarium-e2e-ios}
export VINARIUM_WORKING_CHECKOUT=$WORKING E2E_DATA
export PATH=/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin

action=${SSH_ORIGINAL_COMMAND:-${1:-status}}
case $action in
  run)
    # Before the checkout moves: a run still alive, after a lost connection, builds from it.
    lock=${SIMULATOR_LOCK:-$HOME/Code/shiori/build/ios-simulator.lock}
    [ ! -e "$lock" ] || { echo "the hub's iPhone 17 is in use ($(cat "$lock/owner" 2>/dev/null))" >&2; exit 2; }
    [ -d "$NIGHT/.git" ] || git clone -q https://github.com/moifort/vinarium.git "$NIGHT" || {
      echo "cannot clone the night checkout into $NIGHT" >&2
      exit 2
    }
    git -C "$NIGHT" fetch -q origin main && git -C "$NIGHT" checkout -q --force --detach origin/main || {
      echo "cannot update $NIGHT to origin/main" >&2
      exit 2
    }
    exec "$NIGHT/ios/e2e/run.sh"
    ;;
  results)
    latest=$(readlink "$E2E_DATA/runs/latest") || { echo "no run yet" >&2; exit 2; }
    tar -czf - -C "$E2E_DATA/runs" "$(basename "$latest")"
    ;;
  status)
    exec "$WORKING/ios/e2e/run.sh" --status
    ;;
  *)
    echo "unknown action: $action (status, run, results)" >&2
    exit 64
    ;;
esac
