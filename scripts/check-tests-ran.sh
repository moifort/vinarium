#!/usr/bin/env bash
# Fails when a test run played no test: `xcodebuild test` answers green for a scheme or a
# filter that names none, and a pull request then looks tested.
#
#   scripts/check-tests-ran.sh <result bundle>
set -euo pipefail
bundle="${1:?the .xcresult of the run}"
count=$(xcrun xcresulttool get test-results summary --path "$bundle" | jq -r '.totalTestCount // 0')
echo "Tests run: $count"
if ! [ "$count" -gt 0 ]; then
  echo "::error::No unit test ran: check the scheme's test target and the -only-testing filter"
  exit 1
fi
