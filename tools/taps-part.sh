#!/bin/sh
# A TRIAL THAT IS NEVER MERGED: the "parts" are the trial's three cases.
case ${1:-} in
once)
    echo "-only-testing:TrailLogTaps/TrialTaps/testFailsOnlyTheFirstTime"
    echo "-only-testing:TrailLogTaps/TrailLogTaps/testOpensOnTheTrips" # passes, so it must not run again
    ;;
always) echo "-only-testing:TrailLogTaps/TrialTaps/testAlwaysFails" ;;
crash) echo "-only-testing:TrailLogTaps/TrialTaps/testTrailLogCrashes" ;;
last) echo "-only-testing:TrailLogTaps/TrialTaps/testPassesWhileTrailLogCrashes" ;;
second) echo "-only-testing:TrailLogTaps/TrialTaps/testFailsFirstAndPassesThenWhileTrailLogCrashes" ;;
*) echo "taps: no such trial case: ${1:-}" >&2; exit 1 ;;
esac
