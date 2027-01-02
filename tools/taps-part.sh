#!/bin/sh
# Prints what `xcodebuild test` is to be told so that it runs one part of the tap tests: `taps-part.sh 1/3` is the
# first of three. The parts run side by side, each in a job of its own (.github/workflows/ci.yml).
#
# The list, which every part reads: one line a part, naming the test classes it runs. The last part of a run has no
# line. It runs every test no line names, so a class that nobody lists still runs. One more job is one more line
# here and one more number in ci.yml's matrix.
set -eu
list='
ParityTaps
MendTaps ActionTaps
'

die() {
    echo "taps: $*" >&2
    exit 1
}
# TRIAL: `v115` is the tests of V1.15: typing, the share sheet, close and then the steps, and the close test.
if [ "$1" = v115 ]; then
    for test in \
        TrailLogTaps/testAShakeThatOpensTheMenuWhileTypingAsksToUndoNothing \
        TrailLogTaps/testAShakeAfterSigningOutAsksToUndoTheTypingAsAlways \
        TrailLogTaps/testAShakeThatIsHeldOffAsksToUndoTheTypingAsAlways \
        TrailLogTaps/testTheFieldHasItsKeyboardBackAfterTheMenu \
        TrailLogTaps/testWhatHearsAShakeByItselfHearsItAgainAfterTheMenu \
        TrailLogTaps/testTheAppsOwnMoveOfTheFocusStands \
        TrailLogTaps/testTheTypingGoesOnAfterWhatIsPutOverTheApp \
        TrailLogTaps/testNoKeyboardComesUpOverWhatTheAppPutUpMeanwhile \
        TrailLogTaps/testAFieldThatClearsAsEditingBeginsKeepsItsTextOverTheMenu \
        TrailLogTaps/testTheAppTakesATapAfterABackOutFromARowsShareSheet \
        TrailLogTaps/testTheAppTakesATapAfterABackOutFromAnEndingSaidOverIt \
        TrailLogTaps/testAFileThatAnActionSharesIsSavedWholeBeforeOursIsRemoved \
        TrailLogTaps/testAFileSharedWithTheMenuClosedIsSavedWhole \
        TrailLogTaps/testAFileSharedAsTheAppComesBackIsSavedWhole \
        TrailLogTaps/testASecondActionAfterABackOutWorksAndEndsTheShareSheet \
        TrailLogTaps/testAFileIsRemovedWhenTheShareSheetIsClosedAfterABackOut \
        TrailLogTaps/testCloseThenTheStepsRunOnceTenTimesInARow \
        TrailLogTaps/testACloseJustAfterASheetsButtonWaitsForTheSheetAndRunsTheStepsOnce \
        ParityTaps/testTheMenuClosesAndThenTheAppStartsItsScreensOver; do
        echo "-only-testing:TrailLogTaps/$test"
    done
    exit 0
fi
part=${1%/*}
of=${1#*/}
case "$part$of" in *[!0-9]* | "") die "a part is written as 1/2, not \"$1\"" ;; esac
[ "$part" -ge 1 ] && [ "$part" -le "$of" ] || die "there is no part $part of $of"

# The classes of part $1, from the list.
line() {
    printf '%s\n' "$list" | grep . | sed -n "${1}p"
}
if [ "$part" -lt "$of" ]; then
    [ -n "$(line "$part")" ] || die "part $part of $of has no line in the list of tools/taps-part.sh"
    for class in $(line "$part"); do
        echo "-only-testing:TrailLogTaps/$class"
    done
else
    named=1
    while [ "$named" -lt "$of" ]; do
        for class in $(line "$named"); do
            echo "-skip-testing:TrailLogTaps/$class"
        done
        named=$((named + 1))
    done
fi
