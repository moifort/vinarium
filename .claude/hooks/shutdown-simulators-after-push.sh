#!/bin/bash
# PostToolUse hook (Bash): after a `git push`, shuts every simulator down; they
# otherwise stay booted and hold 50 to 70 % of the CPU. DeviceHub stays open: a
# simulator booted without it has no display.

command=$(/usr/bin/python3 -c 'import json, sys; print(json.load(sys.stdin).get("tool_input", {}).get("command", ""))' 2>/dev/null)

printf '%s' "$command" | grep -Eq '(^|[;&|[:space:]])git([[:space:]]+-C[[:space:]]+[^[:space:]]+)?[[:space:]]+push([[:space:]]|$)' || exit 0

booted=$(xcrun simctl list devices booted 2>/dev/null | grep -c '(Booted)')
[ "$booted" -eq 0 ] && exit 0

xcrun simctl shutdown all >/dev/null 2>&1

cat <<EOF
{"hookSpecificOutput": {"hookEventName": "PostToolUse", "additionalContext": "Push done: $booted simulator(s) shut down (shutdown-simulators-after-push hook)."}}
EOF
