#!/bin/bash
# The flows, one after the other, once the stack is up: called by scripts/e2e.sh for run.sh, which
# holds the phone and exports APP_ID and RUN. Each flow starts from an empty app and an account of its
# own, so none sees another's cellar and any of them can be played alone.
#
# One line per flow in $RUN/results.tsv: name, pass | flaky | FAIL, seconds, what failed first.
set -uo pipefail

# The app as its first launch finds it: no data, in French whatever the phone speaks, the camera
# allowed (clearing the data takes both away), signed in by the launch itself.
open_app() { # <account>
  adb shell input keyevent KEYCODE_WAKEUP
  adb shell cmd statusbar collapse
  adb shell pm clear "$APP_ID" >/dev/null &&
    adb shell cmd locale set-app-locales "$APP_ID" --user 0 --locales fr-FR &&
    adb shell pm grant "$APP_ID" android.permission.CAMERA &&
    adb shell am start -W -n "$APP_ID/com.polyforms.vinarium.MainActivity" --es e2eAccount "$1"
}

play() { # <flow> <folder>
  local flow=$1 out=$2
  local account
  account=e2e-$(basename "$flow" .yaml)-$(date +%s)@vinarium.test
  mkdir -p "$out"
  adb logcat -b crash -c
  # The file a flow exports, under a name no reader's own export bears.
  adb shell rm -f '/sdcard/Download/vinarium-e2e*.json'
  open_app "$account" >"$out/launch.log" 2>&1 || {
    echo "the app does not open (launch.log)" >"$out/failure.txt"
    return 1
  }
  maestro --device "$ANDROID_SERIAL" test "$flow" -e APP_ID="$APP_ID" -e ACCOUNT="$account" \
    --format junit --output "$out/junit.xml" --test-output-dir "$out/artifacts" >"$out/maestro.log" 2>&1
  local status=$?
  # A crash the flow walked over is a failure all the same.
  adb logcat -b crash -d 2>/dev/null | grep -F "$APP_ID" >/dev/null && {
    adb logcat -b crash -d >"$out/crash.log"
    echo "the app crashed (crash.log)" >"$out/failure.txt"
    return 1
  }
  [ $status -eq 0 ] && return 0
  sed -n 's/.*<failure[^>]*>\([^<]*\).*/\1/p' "$out/junit.xml" 2>/dev/null | head -1 | tr '\t|' ' /' | cut -c1-200 >"$out/failure.txt"
  [ -s "$out/failure.txt" ] || echo "maestro exit $status (maestro.log)" >"$out/failure.txt"
  return 1
}

red=0
for flow in "$@"; do
  name=$(basename "$flow" .yaml)
  began=$(date +%s)
  verdict=pass
  said=$RUN/$name/failure.txt
  # A second try on a new account tells a slow phone from a broken journey. The report names it.
  if ! play "$flow" "$RUN/$name"; then
    verdict=flaky
    play "$flow" "$RUN/$name-retry" || { verdict=FAIL; red=1; said=$RUN/$name-retry/failure.txt; }
  fi
  printf '%s\t%s\t%s\t%s\n' "$name" "$verdict" "$(($(date +%s) - began))" "$(cat "$said" 2>/dev/null)" >>"$RUN/results.tsv"
  echo "$name: $verdict"
done

# 3,000-event local monkey pass against the local Nitro + Firebase emulators (never production).
# The phone is somebody's: the monkey's random keys (« play » among them) reach the player of the
# owner's audiobook and lose their place, and its gestures reach the home screen. The keys are off
# and the shade is closed (phone-guard.sh), but it plays only when asked (E2E_MONKEY=1), until a run
# watched with the owner shows that nothing starts.
if [ "${FULL_RUN:-0}" = 1 ] && [ "${E2E_MONKEY:-0}" = 1 ]; then
  seed=$(date +%Y%m%d)
  monkey_account="e2e-monkey-${seed}@vinarium.test"
  monkey_started=$(date +%s)
  monkey_verdict=pass
  monkey_note=''
  adb logcat -b crash -c
  open_app "$monkey_account" >"$RUN/monkey-launch.log" 2>&1 || true
  adb shell pm revoke "$APP_ID" android.permission.CAMERA 2>/dev/null
  adb shell touch /sdcard/Download/.vinarium-e2e-monkey-start
  echo "monkey (local): 3000 events, seed $seed"
  adb shell monkey -p "$APP_ID" -s "$seed" --throttle 25 --pct-syskeys 0 --pct-appswitch 0 --pct-anyevent 0 \
    -v 3000 >"$RUN/monkey.log" 2>&1
  for f in $(adb shell "find /sdcard/Pictures /sdcard/DCIM -type f -newer /sdcard/Download/.vinarium-e2e-monkey-start 2>/dev/null" | tr -d '\r'); do
    adb shell rm -f "$f"
    adb shell am broadcast -a android.intent.action.MEDIA_SCANNER_SCAN_FILE -d "file://$f" >/dev/null
  done
  if grep -qE "// CRASH|// NOT RESPONDING|ANR in" "$RUN/monkey.log" || adb logcat -b crash -d 2>/dev/null | grep -F "$APP_ID" >/dev/null; then
    monkey_verdict=FAIL
    monkey_note='crash or ANR (monkey-crash.log)'
    red=1
    adb logcat -d -b crash >"$RUN/monkey-crash.log" 2>&1
    adb exec-out screencap -p >"$RUN/monkey-crash.png"
  fi
  printf 'monkey\t%s\t%s\t%s\n' "$monkey_verdict" "$(($(date +%s) - monkey_started))" "$monkey_note" >>"$RUN/results.tsv"
  echo "monkey: $monkey_verdict"
fi

exit $red
