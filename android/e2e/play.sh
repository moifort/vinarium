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
exit $red
