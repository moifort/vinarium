#!/bin/bash
# The nightly iOS run on the Mac hub: the scenarios of scripts/e2e.sh on the hub's iPhone 17, with
# a report. pi6 starts it over SSH (ssh-entry.sh); nothing in it calls a model.
#
# Usage: ios/e2e/run.sh            play every scenario
#        ios/e2e/run.sh --status   say whether a run could start now, and start nothing
# Exit: 0 all green, 1 a scenario failed, 2 the run could not start or the app did not build.
# Output: $E2E_DATA/runs/<stamp>/ with report.md, junit.xml, e2e.log and, after a failure
# or a flaky scenario, the captures of the tries that failed; $E2E_DATA/runs/latest points at it.
set -uo pipefail

REPO=$(cd "$(dirname "$0")/../.." && pwd)
WORKING=${VINARIUM_WORKING_CHECKOUT:-$HOME/Code/vinarium}
E2E_DATA=${E2E_DATA:-$HOME/.claude/taches-donnees/vinarium-e2e-ios}
# One simulator for every project of the Mac, hence one lock: the one Boukin's run and sessions take.
SIMULATOR_LOCK=${SIMULATOR_LOCK:-$HOME/Code/shiori/build/ios-simulator.lock}
DEVICE_HUB=/Applications/Xcode.app/Contents/Applications/DeviceHub.app
PORTS="3000 8080 9099"
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
export JAVA_HOME=${JAVA_HOME:-/opt/homebrew/opt/openjdk@25/libexec/openjdk.jdk/Contents/Home}
export PATH=/opt/homebrew/bin:$JAVA_HOME/bin:/usr/bin:/bin:/usr/sbin:/sbin

# "<udid> <state>" of the one iPhone 17 of this Mac. None, or several, is not for a night to settle.
hub_iphone_17() {
  xcrun simctl list devices available -j | python3 -c '
import json, sys
found = [d for devices in json.load(sys.stdin)["devices"].values() for d in devices
         if d.get("name") == "iPhone 17"
         and d.get("deviceTypeIdentifier") == "com.apple.CoreSimulator.SimDeviceType.iPhone-17"]
if len(found) != 1:
    sys.exit(1)
print(found[0]["udid"], found[0]["state"])'
}
other_simulators() { # booted, the hub's own left out
  xcrun simctl list devices booted | grep -v "$1" | grep -c '(Booted)'
}
ports_taken() {
  local port
  for port in $PORTS; do lsof -ti "tcp:$port" -sTCP:LISTEN >/dev/null 2>&1 && printf '%s ' "$port"; done
}

if [ "${1:-}" = --status ]; then
  printf 'console user: %s (expected %s)\n' "$(stat -f %Su /dev/console)" "$(id -un)"
  printf 'target: %s\n' "$(hub_iphone_17 >/dev/null && echo 'hub iPhone 17' || echo 'hub iPhone 17 missing or ambiguous')"
  printf 'simulator lock: %s\n' "$([ -e "$SIMULATOR_LOCK" ] && echo busy || echo free)"
  printf 'xcodebuild: %s\n' "$(pgrep -x xcodebuild >/dev/null && echo running || echo none)"
  printf 'ports taken: %s\n' "$(ports_taken | grep . || echo none)"
  pmset -g | grep -E '^ *(sleep|womp) '
  exit 0
fi

stamp=$(date '+%Y-%m-%d_%H%M%S')
started=$(date +%s)
RUN=$E2E_DATA/runs/$stamp
mkdir -p "$RUN"
log() { printf '%s %s\n' "$(date '+%H:%M:%S')" "$*" | tee -a "$RUN/run.log"; }
abort() {
  log "ABORT: $*"
  printf '# E2E iOS — %s\n\n**Not run**: %s\n' "$stamp" "$*" >"$RUN/report.md"
  exit 2
}

# 1. What a run needs. A simulator only boots in the session of a person logged in.
[ "$(stat -f %Su /dev/console 2>/dev/null)" = "$(id -un)" ] ||
  abort "no graphical session for $(id -un): after a restart, log in on the Mac once"
for tool in bun xcodebuild; do command -v $tool >/dev/null || abort "$tool not found"; done
# Run, not looked up: macOS ships a java that only says there is none.
java -version >/dev/null 2>&1 || abort "no JDK in $JAVA_HOME"
taken=$(ports_taken)
[ -z "$taken" ] || abort "a server already listens on ${taken% }"
# Awake until this script ends, whatever the energy settings say.
caffeinate -dimsu -w $$ &

mkdir -p "$(dirname "$SIMULATOR_LOCK")"
mkdir "$SIMULATOR_LOCK" 2>/dev/null || abort "the hub's iPhone 17 is in use ($(cat "$SIMULATOR_LOCK/owner" 2>/dev/null || echo 'owner unknown'))"
trap 'rm -rf "$SIMULATOR_LOCK"' EXIT
trap 'exit 2' HUP INT TERM
printf 'vinarium ios/e2e/run.sh pid=%s started=%s\n' $$ "$(date '+%Y-%m-%d %H:%M:%S')" >"$SIMULATOR_LOCK/owner"
# Only now: a run turned away by the lock must not stand for the one that holds it.
ln -sfn "$RUN" "$E2E_DATA/runs/latest"
# A session that builds or captures without the lock: its work comes first.
pgrep -x xcodebuild >/dev/null && abort "another session is building (xcodebuild)"
target=$(hub_iphone_17) || abort "the hub's iPhone 17 is missing or ambiguous"
read -r udid state <<<"$target"
[ "$(other_simulators "$udid")" = 0 ] || abort "another simulator is booted"

# 2. The gitignored files a build needs, from the working checkout, and the generated code. Apollo's
# is written again only when the schema or an operation changed: rewritten, it recompiles whole.
cd "$REPO" || abort "cannot enter $REPO"
if [ "$REPO" != "$WORKING" ]; then
  for file in ios/Vinarium/GoogleService-Info.plist ios/Vinarium/Shared/Secrets.swift; do
    cmp -s "$WORKING/$file" "$file" || cp -p "$WORKING/$file" "$file" || abort "missing $WORKING/$file"
  done
fi
log "main $(git rev-parse --short HEAD), dependencies"
bun install --frozen-lockfile >"$RUN/setup.log" 2>&1 || abort "bun install failed (setup.log)"
generated=ios/Vinarium/Generated/GraphQL
source=$(find shared/schema.graphql ios/apollo-codegen-config.json ios/Vinarium.xcodeproj/project.xcworkspace/xcshareddata/swiftpm/Package.resolved \
  ios/Vinarium/Features -type f \( -name '*.graphql' -o -name '*.json' -o -name Package.resolved \) -print0 | sort -z | xargs -0 shasum | shasum | cut -d' ' -f1)
mkdir -p build
if [ "$(cat build/apollo.stamp 2>/dev/null)" != "$source" ] || [ ! -d "$generated/Operations" ]; then
  log "generating the Apollo code"
  xcodebuild -resolvePackageDependencies -project ios/Vinarium.xcodeproj -scheme Vinarium >>"$RUN/setup.log" 2>&1 ||
    abort "the Swift packages do not resolve (setup.log)"
  packages=$(xcodebuild -showBuildSettings -project ios/Vinarium.xcodeproj -scheme Vinarium 2>/dev/null | sed -n 's/^ *BUILD_DIR = //p' | head -1)
  cli=${packages%/Build/Products}/SourcePackages/checkouts/apollo-ios/CLI
  [ -x "$cli/apollo-ios-cli" ] || tar -xzf "$cli/apollo-ios-cli.tar.gz" -C "$cli" || abort "no apollo-ios-cli in $cli"
  (cd ios && "$cli/apollo-ios-cli" generate) >>"$RUN/setup.log" 2>&1 || abort "Apollo code generation failed (setup.log)"
  printf '%s\n' "$source" >build/apollo.stamp
fi

# 3. The simulator, always behind DeviceHub: booted alone it has no display and SpringBoard loops.
if [ "$state" != Booted ]; then
  open -g -a "$DEVICE_HUB" || abort "DeviceHub does not open"
  sleep 3
  xcrun simctl boot "$udid" 2>>"$RUN/run.log" || abort "the iPhone 17 does not boot"
fi
# simctl has no timeout of its own: a simulator that never comes up would hold the night.
xcrun simctl bootstatus "$udid" -b >/dev/null 2>&1 &
waiting=$!
for _ in $(seq 180); do kill -0 $waiting 2>/dev/null || break; sleep 1; done
kill $waiting 2>/dev/null && abort "the iPhone 17 never finished booting"
wait $waiting || abort "the iPhone 17 does not boot"
log "iPhone 17 ready ($udid)"

# 4. The local scenarios (0 EUR prod).
rm -rf build/e2e.xcresult
E2E_DESTINATION="platform=iOS Simulator,id=$udid" scripts/e2e.sh >"$RUN/e2e.log" 2>&1
status=$?
log "scenarios (local): exit $status"
xcrun simctl terminate "$udid" com.polyforms.vinarium.app 2>/dev/null

# 4b. Short production smoke test (< 3 min, creation -> deletion, no household/friend).
# Runs when ~/Code/.vinarium-e2e.env provides VINARIUM_PROD_SMOKE_EMAIL and PASSWORD and maestro is installed.
smoke_env="${VINARIUM_E2E_ENV:-$HOME/Code/.vinarium-e2e.env}"
prod_smoke_note=''
if [ -f "$smoke_env" ] && command -v maestro >/dev/null 2>&1; then
  VINARIUM_PROD_SMOKE_EMAIL='' VINARIUM_PROD_SMOKE_PASSWORD=''
  # shellcheck disable=SC1090
  . "$smoke_env"
  if [ -n "$VINARIUM_PROD_SMOKE_EMAIL" ] && [ -n "$VINARIUM_PROD_SMOKE_PASSWORD" ]; then
    smoke_started=$(date +%s)
    xcrun simctl terminate "$udid" com.polyforms.vinarium.app 2>/dev/null || true
    xcrun simctl spawn "$udid" defaults delete com.polyforms.vinarium.app serverURL >/dev/null 2>&1 || true
    SIMCTL_CHILD_VINARIUM_PROD_SMOKE_EMAIL="$VINARIUM_PROD_SMOKE_EMAIL" \
    SIMCTL_CHILD_VINARIUM_PROD_SMOKE_PASSWORD="$VINARIUM_PROD_SMOKE_PASSWORD" \
      xcrun simctl launch "$udid" com.polyforms.vinarium.app >/dev/null 2>>"$RUN/run.log"
    if maestro --device "$udid" test "$REPO/ios/e2e/flows/smoke-prod/01-prod-smoke.yaml" \
      --format junit --output "$RUN/junit-smoke-prod.xml" --test-output-dir "$RUN/smoke-prod" \
      >>"$RUN/smoke-prod.log" 2>&1; then
      smoke_secs=$(($(date +%s) - smoke_started))
      prod_smoke_note="pass (${smoke_secs}s)"
      [ "$smoke_secs" -le 180 ] || { prod_smoke_note="FAIL (${smoke_secs}s > 180s)"; status=1; }
    else
      prod_smoke_note="FAIL (see smoke-prod.log)"
      status=1
    fi
    xcrun simctl terminate "$udid" com.polyforms.vinarium.app 2>/dev/null || true
    log "prod smoke (iOS): $prod_smoke_note"
  fi
fi

# 5. The report. No result at all is a run that never reached a scenario, not a red one.
[ -d build/e2e.xcresult ] && xcrun xcresulttool get test-results tests --path build/e2e.xcresult >"$RUN/tests.json" 2>>"$RUN/run.log"
summary=$(bun ios/e2e/report.ts "$RUN/tests.json" "$RUN/junit.xml" 2>>"$RUN/run.log")
if [ -z "$summary" ]; then
  abort "no scenario was played: $(grep -m3 -E 'error:' "$RUN/e2e.log" | tr '\n' ' ' | cut -c1-600)"
fi
# A scenario xcodebuild skipped or never finished is not a green one, whatever its exit code.
grep -q '<failure ' "$RUN/junit.xml" && status=1
# XCTest keeps the captures of the attempts that failed alone. A flaky scenario has some too, and
# its failed try may not come back for weeks.
if [ $status -ne 0 ] || grep -q '| flaky' <<<"$summary"; then
  xcrun xcresulttool export attachments --path build/e2e.xcresult --output-path "$RUN/failures" >/dev/null 2>>"$RUN/run.log"
fi
seconds=$(($(date +%s) - started))
{
  printf '# E2E iOS — %s\n\n- Build: main `%s`\n- Simulator: iPhone 17 (`%s`)\n- Verdict: **%s**\n\n' \
    "$stamp" "$(git rev-parse HEAD)" "$udid" "$([ $status -eq 0 ] && echo 'all green' || echo 'FAILED')"
  printf '%s\n\nTime: %dmin %02ds\n' "$summary" $((seconds / 60)) $((seconds % 60))
} >"$RUN/report.md"
cat "$RUN/report.md"

# Fourteen runs kept (BSD head has no negative count).
ls -1d "$E2E_DATA"/runs/20* | sort -r | tail -n +15 | while read -r old; do rm -rf "$old"; done
[ $status -eq 0 ] && exit 0 || exit 1
