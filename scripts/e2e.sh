#!/usr/bin/env bash
#
# End-to-end run: the whole product, locally, with nothing reaching production.
#
#   Firebase emulators (auth + firestore)  ← the only storage and identity
#     └─ Nitro dev server on :3000         ← the real backend, with a stubbed scan
#          └─ iPhone simulator             ← the real app, driven by XCUITest
#
# Everything starts empty and is thrown away at the end, so the run needs no
# reset endpoint, no test account in the cloud project, and costs no AI quota.
#
# Usage: scripts/e2e.sh
#
# Requires: bun, Xcode, and a JDK (the Firestore emulator runs on the JVM).
#
set -euo pipefail

# Absolute, because the second phase is re-entered by `emulators:exec`, which
# runs the command through a shell of its own.
SELF="$(cd "$(dirname "$0")" && pwd)/$(basename "$0")"
cd "$(dirname "$SELF")/.."

NITRO_PORT=3000
AUTH_PORT=9099
FIRESTORE_PORT=8080
# The simulator the scenarios run on. Pinned to the runtime the project targets
# rather than left to xcodebuild, which takes the newest one installed: a beta
# runtime fails the scenarios on a different symptom every run (testmanagerd
# never returns the accessibility hierarchy, the app loses its connection,
# sign-in never completes). iOS 27.0, final since Xcode 27, replays all four
# cleanly. CI overrides this with E2E_DESTINATION, its image carrying only the
# runtime of its own Xcode.
SIMULATOR="${E2E_SIMULATOR:-iPhone 17}"
SIMULATOR_OS="${E2E_SIMULATOR_OS:-27.0}"
# The scenarios that gate a release, space-separated. They share one emulator
# run: each test signs in with an account of its own, so they stay isolated.
TESTS="${E2E_TESTS:-VinariumUITests/CellarFlowTest VinariumUITests/FavoriteFlowTest VinariumUITests/GiveAsGiftFlowTest VinariumUITests/RecommendationFlowTest VinariumUITests/ScanIntoCellarFlowTest}"

# Optional shard partition: E2E_SHARD=<1-based-index>/<total> deterministically
# assigns every test in TESTS to exactly one shard. Index 0 (CellarFlowTest, the
# longest flow) carries weight 2 so shards stay balanced as scenarios are added.
if [ -n "${E2E_SHARD:-}" ]; then
  SHARD_INDEX="${E2E_SHARD%/*}"
  SHARD_TOTAL="${E2E_SHARD#*/}"
  if ! [[ "$SHARD_INDEX" =~ ^[0-9]+$ && "$SHARD_TOTAL" =~ ^[0-9]+$ ]] \
    || [ "$SHARD_TOTAL" -lt 1 ] || [ "$SHARD_INDEX" -lt 1 ] || [ "$SHARD_INDEX" -gt "$SHARD_TOTAL" ]; then
    echo "error: invalid E2E_SHARD='$E2E_SHARD' (expected <index>/<total>, e.g. 1/2)" >&2
    exit 2
  fi
  ALL_TESTS=()
  for target in $TESTS; do ALL_TESTS+=("$target"); done
  SHARD_LOADS=()
  i=0
  while [ "$i" -lt "$SHARD_TOTAL" ]; do
    SHARD_LOADS+=(0)
    i=$((i + 1))
  done
  SHARD_TESTS=()
  idx=0
  for target in "${ALL_TESTS[@]}"; do
    weight=1
    [ "$idx" -eq 0 ] && weight=2
    best=0
    j=1
    while [ "$j" -lt "$SHARD_TOTAL" ]; do
      if [ "${SHARD_LOADS[$j]}" -lt "${SHARD_LOADS[$best]}" ]; then
        best=$j
      fi
      j=$((j + 1))
    done
    SHARD_LOADS[$best]=$((SHARD_LOADS[$best] + weight))
    if [ $((best + 1)) -eq "$SHARD_INDEX" ]; then
      SHARD_TESTS+=("$target")
    fi
    idx=$((idx + 1))
  done
  TESTS="${SHARD_TESTS[*]}"
  export E2E_TESTS="$TESTS"
  unset E2E_SHARD
fi

if [ "${1:-}" = "--print-shard" ]; then
  printf '%s\n' "$TESTS"
  exit 0
fi

# The Firestore emulator runs on the JVM. Homebrew's openjdk is keg-only, so it
# is not on the PATH unless the shell profile puts it there — find it rather than
# asking every developer to edit their profile.
# Note the `java -version` probe rather than `command -v java`: macOS ships a
# /usr/bin/java stub that exists but only prints "Unable to locate a Java Runtime".
if ! java -version >/dev/null 2>&1; then
  for candidate in /opt/homebrew/opt/openjdk/bin /usr/local/opt/openjdk/bin; do
    if [ -x "$candidate/java" ]; then
      export PATH="$candidate:$PATH"
      break
    fi
  done
fi
if ! java -version >/dev/null 2>&1; then
  echo "error: the Firestore emulator needs a JDK — 'brew install openjdk'." >&2
  exit 1
fi

# xcode-select points at CommandLineTools on the dev Mac; CI sets this already.
if [ -z "${DEVELOPER_DIR:-}" ] && [ -d /Applications/Xcode.app ]; then
  export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
fi

# The pinned runtime is not always there: an Xcode upgrade takes it away, and a
# runtime weighs gigabytes nobody wants to download for a run. When it is missing
# the newest installed one is used instead, and a simulator is created on it if
# none carries that name yet. An explicit E2E_SIMULATOR_OS is never second-guessed.
if [ -z "${E2E_DESTINATION:-}" ]; then
  if [ -z "${E2E_SIMULATOR_OS:-}" ] && ! xcrun simctl list runtimes | grep -q "^iOS $SIMULATOR_OS "; then
    INSTALLED_OS=$(xcrun simctl list runtimes | sed -n 's/^iOS \([0-9.]*\) .*/\1/p' | sort -V | tail -1)
    if [ -z "$INSTALLED_OS" ]; then
      echo "error: no iOS simulator runtime is installed." >&2
      exit 1
    fi
    echo "==> iOS $SIMULATOR_OS is not installed, using iOS $INSTALLED_OS"
    SIMULATOR_OS="$INSTALLED_OS"
  fi
  if ! xcrun simctl list devices available "iOS $SIMULATOR_OS" | grep -q "^ *$SIMULATOR ("; then
    xcrun simctl create "$SIMULATOR" "$SIMULATOR" "iOS$SIMULATOR_OS" >/dev/null
  fi
fi
DESTINATION="${E2E_DESTINATION:-platform=iOS Simulator,name=${SIMULATOR},OS=${SIMULATOR_OS}}"

# The emulators must run under the project the app is built against: a Firebase
# ID token carries its project as audience, and verifyIdToken rejects any other.
PLIST=ios/Vinarium/GoogleService-Info.plist
if [ ! -f "$PLIST" ]; then
  echo "error: $PLIST is missing — it is gitignored, copy it from the Firebase console." >&2
  exit 1
fi
PROJECT_ID=$(/usr/libexec/PlistBuddy -c 'Print :PROJECT_ID' "$PLIST")

# Second phase: runs inside `emulators:exec`, with the emulators up.
if [ "${1:-}" = "--inner" ]; then
  # Fail-fast guard, deliberately redundant with the exports below. Without
  # these two, firebase-admin talks to the real project: the server would write
  # test bottles into production Firestore.
  : "${FIRESTORE_EMULATOR_HOST:?refusing to start: the Firestore emulator host is unset}"
  : "${FIREBASE_AUTH_EMULATOR_HOST:?refusing to start: the Auth emulator host is unset}"

  # Nitro silently moves to the next free port when :3000 is taken, and the app
  # would then talk to whatever already sits there. Better to stop.
  if lsof -ti "tcp:$NITRO_PORT" -sTCP:LISTEN >/dev/null 2>&1; then
    echo "error: something already listens on :$NITRO_PORT — stop it and retry." >&2
    exit 1
  fi

  SERVER_LOG=$(mktemp -t vinarium-e2e-server)
  echo "==> Starting the Nitro server on :$NITRO_PORT (log: $SERVER_LOG)"
  # Job control gives the server its own process group, so the whole tree can be
  # signalled at once. `bun run dev` spawns nitro, which spawns a worker: killing
  # the parent alone leaves a listener holding :3000 for the next run.
  set -m
  bun run dev >"$SERVER_LOG" 2>&1 &
  SERVER_PID=$!
  set +m
  # shellcheck disable=SC2317  # called through the trap
  cleanup() {
    kill -TERM -"$SERVER_PID" 2>/dev/null || kill "$SERVER_PID" 2>/dev/null || true
    wait "$SERVER_PID" 2>/dev/null || true
  }
  trap cleanup EXIT

  for _ in $(seq 60); do
    if curl -fsS "http://127.0.0.1:$NITRO_PORT/app-config" >/dev/null 2>&1; then break; fi
    if ! kill -0 "$SERVER_PID" 2>/dev/null; then
      echo "error: the server died on startup" >&2
      cat "$SERVER_LOG" >&2
      exit 1
    fi
    sleep 1
  done
  if ! curl -fsS "http://127.0.0.1:$NITRO_PORT/app-config" >/dev/null 2>&1; then
    echo "error: the server never answered on :$NITRO_PORT" >&2
    cat "$SERVER_LOG" >&2
    exit 1
  fi

  # An optional command to run once the server answers, before the tests. The
  # scenarios seed themselves through the UI, so this stays empty for a gate
  # run; the screenshots need a cellar nobody would sit through building by hand
  # (scripts/screenshots.sh sets it).
  if [ -n "${E2E_SEED:-}" ]; then
    echo "==> Seeding: $E2E_SEED"
    eval "$E2E_SEED"
  fi

  echo "==> Running $TESTS on $DESTINATION"
  # Two retries. Every CI failure so far landed on a different step — a tap that
  # missed, a sheet that had not settled — while the server answered every single
  # request under 3s (the dev request log below proves it), and the same run is
  # green locally. That is the simulator being slow, not the product being wrong.
  # A scenario that fails three times in a row is a real failure.
  #
  # Signing stays on, unlike the compile-only CI job: a simulator build signs
  # ad-hoc with no certificate, and without it the app gets no entitlements —
  # Firebase Auth then fails every keychain write with -34018 and never signs in.
  ONLY_TESTING=()
  for target in $TESTS; do ONLY_TESTING+=("-only-testing:$target"); done

  XCODE_ACTION="test"
  if [ "${E2E_TEST_WITHOUT_BUILDING:-0}" = "1" ]; then
    XCODE_ACTION="test-without-building"
  fi
  XCODE_EXTRA=()
  if [ -n "${E2E_DERIVED_DATA:-}" ]; then
    XCODE_EXTRA+=(-derivedDataPath "$E2E_DERIVED_DATA")
  fi
  if [ -n "${E2E_SOURCE_PACKAGES:-}" ]; then
    XCODE_EXTRA+=(
      -clonedSourcePackagesDirPath "$E2E_SOURCE_PACKAGES"
      -disableAutomaticPackageResolution
      -onlyUsePackageVersionsFromResolvedFile
    )
  fi

  set +e
  xcodebuild "$XCODE_ACTION" \
    -project ios/Vinarium.xcodeproj \
    -scheme Vinarium \
    -destination "$DESTINATION" \
    ${XCODE_EXTRA[@]+"${XCODE_EXTRA[@]}"} \
    "${ONLY_TESTING[@]}" \
    -resultBundlePath build/e2e.xcresult \
    -retry-tests-on-failure -test-iterations 3
  STATUS=$?
  set -e

  if [ $STATUS -ne 0 ]; then
    echo "==> Tests failed — last 200 lines of the server log:" >&2
    # The server logs one line per request in dev, so this is the record of what
    # the app actually asked for and how long each answer took.
    tail -200 "$SERVER_LOG" >&2
  fi
  exit $STATUS
fi

# First phase: bring the emulators up, then re-enter this script.
# A previous run still shutting down holds these ports, and the emulators fail
# with a bare "port taken" halfway through — check up front instead.
for port in "$AUTH_PORT" "$FIRESTORE_PORT" "$NITRO_PORT"; do
  if lsof -ti "tcp:$port" -sTCP:LISTEN >/dev/null 2>&1; then
    echo "error: port $port is already in use — a previous run may still be shutting down." >&2
    exit 1
  fi
done

echo "==> Starting the Firebase emulators for project $PROJECT_ID"
rm -rf build/e2e.xcresult

export GCLOUD_PROJECT="$PROJECT_ID"
export GOOGLE_CLOUD_PROJECT="$PROJECT_ID"
export FIRESTORE_EMULATOR_HOST="127.0.0.1:$FIRESTORE_PORT"
export FIREBASE_AUTH_EMULATOR_HOST="127.0.0.1:$AUTH_PORT"
# The scan answers with a fixed label instead of calling Gemini: the models cost
# money, take seconds, and never answer twice the same.
export NITRO_SCAN_STUB=1
export NITRO_GOOGLE_API_KEY=stub
export NITRO_ADMIN_TOKEN=stub
# The dev auth bypass must stay off: the app sends a real emulator token, and a
# blank bypass would hide a broken sign-in behind a working test.
export NITRO_DEV_USER_ID=

# firebase-tools pulls re2, an optional native module of its static server. With
# no Node on the machine bunx runs the CLI under Bun, and Bun 1.4.2 segfaults
# loading it: the whole run dies before the emulators start. The module is only
# an accelerator, required in a try/catch that falls back to RegExp, so it is
# taken out of bunx's cache. With Node installed, as on CI, nothing is touched.
if ! command -v node >/dev/null 2>&1; then
  bunx firebase-tools --version >/dev/null
  rm -rf "${TMPDIR:-/tmp}/bunx-$(id -u)-firebase-tools@latest/node_modules/re2"
fi

exec bunx firebase-tools emulators:exec \
  --only "auth,firestore" \
  --project "$PROJECT_ID" \
  "$SELF --inner"
