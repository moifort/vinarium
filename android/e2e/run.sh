#!/bin/bash
# The nightly Android run on the test Pixel plugged into pi6: the e2e build of main, against the
# server and the Firebase emulators this run starts (scripts/e2e.sh). Nothing reaches production,
# and nothing in it calls a model.
#
# Usage: android/e2e/run.sh [--local-only] [--prod-smoke] [flow.yaml ...]
#   --local-only       run only the local flows + 3,000-event local monkey (E2E_MONKEY=1)
#   --prod-smoke       run only the short (< 3 min) production smoke flow
#   E2E_APK_RUN=<id>   the APK of that Build Android run (a pull request's) instead of main's
# Exit: 0 all green, 1 a flow failed, 2 the run could not start (phone, APK, tools, stack).
# Output: $E2E_DATA/runs/<stamp>/ with report.md, results.tsv, stack.log (the server's included), one
# folder per flow with its junit.xml and Maestro's output; $E2E_DATA/runs/latest points at the last whole run.
#
# The owner's own Vinarium is on the same phone, signed in to their real cellar: this run names
# com.polyforms.vinarium.app.e2e everywhere, and never the other one.
set -uo pipefail
# `adb shell` reads the standard input to its end. Called from a script itself fed on stdin (the
# runbook's `bash -s`), it would swallow the lines after this run, its verdict first: a red exits 0.
exec </dev/null

REPO=$(cd "$(dirname "$0")/../.." && pwd)
APP_ID=com.polyforms.vinarium.app.e2e
GH_REPO=moifort/vinarium
ARTIFACT=vinarium-e2e-apk
DATA=$HOME/.claude/taches-donnees
E2E_DATA=${E2E_DATA:-$DATA/vinarium-e2e-android}
# One phone for every project, hence one lock and one holder: Boukin's, which its night run and the
# development sessions of the Mac already take.
PHONE_DATA=${PHONE_DATA:-$DATA/shiori-e2e-android}
TOOLS=/opt/outils

export JAVA_HOME=${JAVA_HOME:-$TOOLS/jre25}
export PATH=$TOOLS/bun/bin:$TOOLS/android/bin:$TOOLS/maestro/bin:$JAVA_HOME/bin:$PATH
export MAESTRO_CLI_NO_ANALYTICS=1 MAESTRO_CLI_ANALYSIS_NOTIFICATION_DISABLED=true
# Maestro reads screenshots through AWT: an inherited DISPLAY without a server fails the flow. Its
# driver APK (about 100 MB a session) goes to the disk, /tmp being a small tmpfs.
unset DISPLAY
JAVA_TMP=$E2E_DATA/java-tmp
mkdir -p "$JAVA_TMP" && find "$JAVA_TMP" -mindepth 1 -mmin +180 -delete
export JAVA_TOOL_OPTIONS="-Djava.awt.headless=true -Djava.io.tmpdir=$JAVA_TMP"

run_local=1
run_prod_smoke=1
while [ $# -gt 0 ]; do
  case "${1:-}" in
    --local-only) run_prod_smoke=0; shift ;;
    --prod-smoke) run_local=0; shift ;;
    *) break ;;
  esac
done
flows=("$@")
full_run=$([ $# -eq 0 ] && [ "$run_local" = 1 ] && echo 1 || echo 0)
[ $# -gt 0 ] && run_prod_smoke=0
[ "$full_run" = 0 ] || flows=("$REPO"/android/e2e/flows/*.yaml)

stamp=$(date '+%Y-%m-%d_%H%M%S')
started=$(date +%s)
# A run of chosen flows never stands for a night: apart, it moves neither `latest` nor the count kept.
RUN=$E2E_DATA/runs/$([ "$full_run" = 1 ] || echo partial/)$stamp
mkdir -p "$RUN"
log() { printf '%s %s\n' "$(date '+%H:%M:%S')" "$*" | tee -a "$RUN/run.log"; }
abort() {
  log "ABORT: $*"
  printf '# E2E Android — %s\n\n**Not run**: %s\n' "$stamp" "$*" >"$RUN/report.md"
  exit 2
}
# Absolute: they are played from the checkout, wherever this was called from.
for i in "${!flows[@]}"; do flows[i]=$(realpath -e "${flows[i]}" 2>/dev/null) || abort "no such flow: $*"; done
for tool in bun java adb maestro gh jq flock; do command -v $tool >/dev/null || abort "$tool not found"; done

# 1. The phone to this run alone. The lock is fd 9, closed for every child that outlives a command
# (an adb server would otherwise hold the phone for good).
adb() { command adb "$@" 9>&-; }
mkdir -p "$PHONE_DATA"
exec 9>>"$PHONE_DATA/phone.lock"
if ! flock -n 9; then
  log "phone in use ($(cat "$PHONE_DATA/phone.holder" 2>/dev/null)): waiting 45 min at most"
  flock -w 2700 9 || abort "the phone is still in use ($(cat "$PHONE_DATA/phone.holder" 2>/dev/null))"
fi
printf 'who=vinarium-e2e since=%s pid=%s\n' "$(date +%s)" $$ >"$PHONE_DATA/phone.holder"
# Only now: a run turned away by the lock must not stand for the one that holds it.
[ "$full_run" = 0 ] || ln -sfn "$RUN" "$E2E_DATA/runs/latest"

# The one phone of this host, found rather than named: its serial number has no place in a public
# repository. Never a guess between two.
adb start-server >/dev/null 2>&1
for _ in $(seq 30); do
  phones=$(adb devices | tr -d '\r' | awk 'NR > 1 && NF { print $1, $2 }')
  [ "$(cut -s -d' ' -f2 <<<"$phones")" = device ] && break
  sleep 2
done
state=$(cut -s -d' ' -f2 <<<"$phones" | tr '\n' ' ')
[ "$state" = 'device ' ] || abort "one phone expected, seen: ${state:-none} (USB cable or debugging authorisation)"
export ANDROID_SERIAL=${phones% device}
battery=$(adb shell dumpsys battery | awk -F': ' '/^  level/{print $2}' | tr -d '\r')
[ "${battery:-0}" -ge 15 ] || abort "battery at ${battery:-?}%: the run would not finish"
log "Pixel ready, battery $battery%"

# 2. The build: kept by the newest green Build Android run on main that still has it. Debug keys
# differ from one CI machine to the next, so another build always replaces the app whole; it holds
# nothing to keep.
apk_run=${E2E_APK_RUN:-}
if [ -z "$apk_run" ]; then
  for id in $(gh run list -R $GH_REPO --workflow build-android.yml --branch main --status success --limit 15 --json databaseId --jq '.[].databaseId'); do
    kept=$(gh api "repos/$GH_REPO/actions/runs/$id/artifacts" --jq "[.artifacts[] | select(.name==\"$ARTIFACT\" and (.expired|not))] | length")
    [ "${kept:-0}" -gt 0 ] && apk_run=$id && break
  done
fi
[ -n "$apk_run" ] || abort "no $ARTIFACT on the last green Build Android runs of main (gh workflow run build-android.yml makes one)"
apk_sha=$(gh run view "$apk_run" -R $GH_REPO --json headSha --jq .headSha) || abort "gh cannot read run $apk_run"
if [ "$(cat "$E2E_DATA/installed" 2>/dev/null)" != "$apk_run" ] || ! adb shell pm path $APP_ID >/dev/null 2>&1; then
  rm -rf "$E2E_DATA/apk" "$E2E_DATA/installed"
  gh run download "$apk_run" -R $GH_REPO -n $ARTIFACT -D "$E2E_DATA/apk" >/dev/null || abort "the APK of run $apk_run does not download"
  adb uninstall $APP_ID >/dev/null 2>&1
  out=$(adb install "$E2E_DATA/apk/app-e2e.apk" 2>&1) || abort "install failed: $out"
  echo "$apk_run" >"$E2E_DATA/installed"
fi
log "APK ${apk_sha:0:8} (run $apk_run), server $(git -C "$REPO" rev-parse --short HEAD)"

cd "$REPO" || abort "cannot enter $REPO"
bun install --frozen-lockfile >"$RUN/setup.log" 2>&1 || abort "bun install failed (setup.log)"

# 3. The phone's settings, put back by the phone itself if this host disappears.
# shellcheck source=guard-client.sh
source "$REPO/android/e2e/guard-client.sh"
release_phone() {
  adb shell am force-stop $APP_ID
  adb reverse --remove tcp:3000 >/dev/null 2>&1
  adb reverse --remove tcp:9099 >/dev/null 2>&1
  adb shell input keyevent KEYCODE_SLEEP
  guard_stop || { log "ERROR: the phone's settings are not confirmed restored"; return 1; }
  log "phone settings restored"
}
restore() { [ -z "$guard_pid" ] || release_phone || exit 1; }
trap restore EXIT
# The local stack, in a process group of its own: the guard's signal (the cable pulled, the phone taken
# back) must end the flows and the monkey at once, where bash would wait for a foreground child.
stack_pid=''
stop_stack() {
  [ -n "$stack_pid" ] || return 0
  kill -TERM -- "-$stack_pid" 2>/dev/null || true
  wait "$stack_pid" 2>/dev/null || true
  stack_pid=''
}
trap 'log "stopped: the phone no longer answers, or the run was interrupted"; stop_stack; exit 1' HUP INT TERM
guard_start || abort "could not arm the guard of the phone's settings"
adb shell input keyevent KEYCODE_WAKEUP
adb shell wm dismiss-keyguard
# The phone reaches the server and the Auth emulator on its own loopback, through the cable.
adb reverse tcp:3000 tcp:3000 >/dev/null && adb reverse tcp:9099 tcp:9099 >/dev/null || abort "adb reverse refused"

# 4. Phase A: all local flows + 3,000-event monkey inside the local stack (0 EUR prod).
expected_rows=0
if [ "$run_local" = 1 ]; then
  export APP_ID RUN FULL_RUN=$full_run
  set -m
  E2E_COMMAND="android/e2e/play.sh$(printf ' %q' "${flows[@]}")" scripts/e2e.sh </dev/null >"$RUN/stack.log" 2>&1 9>&- &
  stack_pid=$!
  set +m
  wait "$stack_pid"
  log "stack (local + monkey): exit $?"
  stack_pid=''
  # The monkey has its row when it plays (play.sh).
  expected_rows=$((${#flows[@]} + (full_run && ${E2E_MONKEY:-0})))
fi

adb shell am force-stop "$APP_ID"
adb reverse --remove tcp:3000 >/dev/null 2>&1 || true
adb reverse --remove tcp:9099 >/dev/null 2>&1 || true

# Phase B: short production smoke test (< 3 min, creation -> deletion, no household/friend).
# Requires src/e2e/google-services.json baked into the APK (ANDROID_E2E_GOOGLE_SERVICES_JSON).
if [ "$run_prod_smoke" = 1 ]; then
  prod_account="${VINARIUM_PROD_SMOKE_ACCOUNT:-shiori.e2e.a@gmail.com}"
  if [ "${VINARIUM_ENABLE_PROD_SMOKE:-1}" = 1 ] && [ -f "$E2E_DATA/apk/app-e2e.apk" ] && \
     unzip -p "$E2E_DATA/apk/app-e2e.apk" resources.arsc 2>/dev/null | grep -a -q google_app_id && \
     adb shell "run-as $APP_ID sh -c 'mkdir -p files && printf prod > files/e2e-target'" 2>/dev/null; then
    smoke_started=$(date +%s)
    smoke_verdict=pass
    smoke_note=''
    mkdir -p "$RUN/smoke-prod"
    adb shell pm clear "$APP_ID" >/dev/null
    adb shell "run-as $APP_ID sh -c 'mkdir -p files && printf prod > files/e2e-target'"
    adb shell cmd locale set-app-locales "$APP_ID" --user 0 --locales fr-FR
    adb shell am start -W -n "$APP_ID/com.polyforms.vinarium.MainActivity" >/dev/null 2>&1
    if timeout 180 maestro --device "$ANDROID_SERIAL" test "$REPO/android/e2e/flows/smoke-prod/01-prod-smoke.yaml" \
      -e APP_ID="$APP_ID" -e PROD_ACCOUNT="$prod_account" \
      --format junit --output "$RUN/smoke-prod/junit.xml" --test-output-dir "$RUN/smoke-prod/artifacts" \
      >"$RUN/smoke-prod/maestro.log" 2>&1 9>&-; then
      smoke_verdict=pass
    else
      smoke_verdict=FAIL
      smoke_note=$(sed -n 's/.*<failure[^>]*>\([^<]*\).*/\1/p' "$RUN/smoke-prod/junit.xml" 2>/dev/null | head -1 | tr '\t|' ' /' | cut -c1-200)
      [ -n "$smoke_note" ] || smoke_note='prod smoke failed or exceeded 180s (smoke-prod/maestro.log)'
    fi
    adb shell "run-as $APP_ID rm -f files/e2e-target" 2>/dev/null || true
    printf 'smoke-prod\t%s\t%s\t%s\n' "$smoke_verdict" "$(($(date +%s) - smoke_started))" "$smoke_note" >>"$RUN/results.tsv"
    log "prod smoke: $smoke_verdict ($(($(date +%s) - smoke_started))s)"
    expected_rows=$((expected_rows + 1))
  else
    log "prod smoke skipped: set VINARIUM_ENABLE_PROD_SMOKE=1 with ANDROID_E2E_GOOGLE_SERVICES_JSON"
  fi
fi

release_phone || abort "the phone's settings are not confirmed restored (the flows are in stack.log)"

# 5. The report. A flow without a result was never played: the stack did not start, or fell.
[ -s "$RUN/results.tsv" ] || abort "no flow was played: $(grep -m3 -iE 'error' "$RUN/stack.log" | tr '\n' ' ' | cut -c1-600)"
failed=$(awk -F'\t' '$2 == "FAIL"' "$RUN/results.tsv" | wc -l)
missing=$((expected_rows - $(wc -l <"$RUN/results.tsv")))
[ "$missing" -lt 0 ] && missing=0
status=$([ "$failed" -eq 0 ] && [ "$missing" -eq 0 ] && echo 0 || echo 1)
seconds=$(($(date +%s) - started))
{
  printf '# E2E Android — %s\n\n- APK: `%s` (run %s%s)\n- Server and flows: `%s`\n- Battery at start: %s%%\n- Verdict: **%s**\n\n' \
    "$stamp" "$apk_sha" "$apk_run" "${E2E_APK_RUN:+, chosen}" "$(git rev-parse HEAD)" "$battery" "$([ "$status" -eq 0 ] && echo 'all green' || echo 'FAILED')"
  printf '| Flow | Result | Time |\n|---|---|---|\n'
  awk -F'\t' '{ printf "| %s | %s%s | %s s |\n", $1, $2, ($4 == "" ? "" : ": " $4), $3 }' "$RUN/results.tsv"
  [ "$missing" -eq 0 ] || printf '\n%s flow(s) never played: the stack fell (stack.log).\n' "$missing"
  printf '\nTime: %dmin %02ds\n' $((seconds / 60)) $((seconds % 60))
} >"$RUN/report.md"
cat "$RUN/report.md"

# Fourteen nights kept, and three days of partial runs.
ls -1d "$E2E_DATA"/runs/20* 2>/dev/null | head -n -14 | xargs -r rm -rf
find "$E2E_DATA/runs/partial" -mindepth 1 -maxdepth 1 -mtime +3 -exec rm -rf {} + 2>/dev/null
exit "$status"
