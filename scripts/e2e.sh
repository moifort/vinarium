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
#        E2E_COMMAND='<command>' scripts/e2e.sh   plays that command against the same stack instead of
#                                                 the iOS scenarios: no Xcode, and Linux will do
#                                                 (android/e2e/run.sh, on pi6)
#
# Requires: bun, a JDK (the Firestore emulator runs on the JVM), and Xcode for the iOS scenarios.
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

# What to play instead of the iOS scenarios. Everything that touches Xcode or a simulator is skipped.
COMMAND="${E2E_COMMAND:-}"

# lsof sees every listener, whatever the address; without it (pi6), a connection says the same of the
# loopback, the only address used here.
port_taken() {
  if command -v lsof >/dev/null 2>&1; then
    lsof -ti "tcp:$1" -sTCP:LISTEN >/dev/null 2>&1
  else
    (exec 3<>"/dev/tcp/127.0.0.1/$1") 2>/dev/null
  fi
}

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
if [ -z "$COMMAND" ] && [ -z "${E2E_DESTINATION:-}" ]; then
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
# The iOS app carries the real project's plist. The Android e2e build names a project of its own,
# whose `demo-` prefix makes the emulators refuse to reach any real resource.
if [ -n "$COMMAND" ]; then
  PROJECT_ID=demo-vinarium
else
  PLIST=ios/Vinarium/GoogleService-Info.plist
  if [ ! -f "$PLIST" ]; then
    echo "error: $PLIST is missing — it is gitignored, copy it from the Firebase console." >&2
    exit 1
  fi
  PROJECT_ID=$(/usr/libexec/PlistBuddy -c 'Print :PROJECT_ID' "$PLIST")
fi

# Second phase: runs inside `emulators:exec`, with the emulators up.
if [ "${1:-}" = "--inner" ]; then
  # Fail-fast guard, deliberately redundant with the exports below. Without
  # these two, firebase-admin talks to the real project: the server would write
  # test bottles into production Firestore.
  : "${FIRESTORE_EMULATOR_HOST:?refusing to start: the Firestore emulator host is unset}"
  : "${FIREBASE_AUTH_EMULATOR_HOST:?refusing to start: the Auth emulator host is unset}"

  # Nitro silently moves to the next free port when :3000 is taken, and the app
  # would then talk to whatever already sits there. Better to stop.
  if port_taken "$NITRO_PORT"; then
    echo "error: something already listens on :$NITRO_PORT — stop it and retry." >&2
    exit 1
  fi

  SERVER_LOG=$(mktemp "${TMPDIR:-/tmp}/vinarium-e2e-server.XXXXXX")
  echo "==> Starting the Nitro server on :$NITRO_PORT (log: $SERVER_LOG)"
  # Job control gives the server its own process group, so the whole tree can be
  # signalled at once. `bun run dev` spawns nitro, which spawns a worker: killing
  # the parent alone leaves a listener holding :3000 for the next run.
  set -m
  NODE_OPTIONS="--require $PWD/scripts/e2e-keep-alive.cjs" bun run dev >"$SERVER_LOG" 2>&1 &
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

  set +e
  if [ -n "$COMMAND" ]; then
    echo "==> Running $COMMAND"
    bash -c "$COMMAND"
    STATUS=$?
  else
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

    xcodebuild test \
      -project ios/Vinarium.xcodeproj \
      -scheme Vinarium \
      -destination "$DESTINATION" \
      "${ONLY_TESTING[@]}" \
      -resultBundlePath build/e2e.xcresult \
      -retry-tests-on-failure -test-iterations 3
    STATUS=$?
  fi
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
  if port_taken "$port"; then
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

# Pinned: a run must not change tools overnight. The 16 line asks for Node 22 and Java 25, which pi6
# does not have, and brings nothing the emulators need.
FIREBASE_TOOLS=firebase-tools@15.40.0
# The CLI pulls re2, an optional native module of its static server, required in a try/catch that
# falls back to RegExp. Fetched without install scripts, it is never built: its compilation alone
# holds pi6 for minutes, and with no Node on the machine bunx runs the CLI under Bun, which
# segfaults loading it (seen on 1.4.2).
exec bunx --ignore-scripts "$FIREBASE_TOOLS" emulators:exec \
  --only "auth,firestore" \
  --project "$PROJECT_ID" \
  "$SELF --inner"
