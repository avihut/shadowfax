#!/bin/sh
# TRIAL: runs the typing test with the shake as it was before V1.11. Green only where it fails by its own words.
#   trial-must-fail.sh <simulator>
set -eu
words="iOS's question is over the menu"
cp tools/trial-shake-before.swift Sources/Shadowfax/Shake.swift
if mise run taps --sim "$1" --part typing; then
    echo "::error::the test passed without the change"
    exit 1
fi
xcrun xcresulttool get test-results summary --path .build/taps/result.xcresult |
    jq -e '.failedTests == 1' >/dev/null || { echo "::error::it did not fail as one test does"; exit 1; }
xcrun xcresulttool get test-results tests --path .build/taps/result.xcresult | grep -F "$words" ||
    { echo "::error::it failed, and not by the words: $words"; exit 1; }
