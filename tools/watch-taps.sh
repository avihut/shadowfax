#!/bin/bash
# TRIAL, on a GitHub runner only: `mise run taps`, watched. If what xcodebuild prints stands still for 10 minutes, the
# run is ended, the simulator started afresh and the tests run once more, one time only. The first run's result, its
# log and how its simulator started are kept in .build/taps/first-run/. Nothing runs past END_AFTER_MINUTES after
# JOB_STARTED, so that there is time left to send the results up.
#   watch-taps.sh <part>        with IOS_VERSION and JOB_STARTED (seconds since 1970) set
# The first run of part 1 on 26.0 is why: the simulator shut itself down in the third test, and what xcodebuild printed
# stood still for 68 minutes, until the job's limit.
set -u

part=$1
name="Shadowfax iOS 26"
log=.build/xcodebuild-taps.log
still=$((${STILL_MINUTES:-10} * 60))
end_at=$((${JOB_STARTED:?} + ${END_AFTER_MINUTES:-112} * 60))
every=${EVERY_SECONDS:-10}

now() { date +%s; }
say() { echo "$(date -u +%H:%M:%SZ) $*"; }
device() {
    xcrun simctl list devices -j |
        jq -r --arg name "$name" --arg what "$1" 'first(.devices[][] | select(.name == $name) | .[$what]) // "gone"'
}

# A process and everything it started, listed before any of it is ended.
tree() {
    local child
    echo "$1"
    for child in $(pgrep -P "$1"); do
        tree "$child"
    done
}

# Ends the task this script started, and what that started: asked first, and made to after a minute.
end() {
    local all
    all=$(tree "$1")
    kill $all 2>/dev/null
    for _ in $(seq 12); do
        kill -0 $all 2>/dev/null || break
        sleep 5
    done
    kill -9 $all 2>/dev/null
    wait "$1" 2>/dev/null
}

# One run of the tests. Its own end, or 124 for a log that stood still, or 125 for the job's time.
run() {
    local task size seen='' since
    rm -f "$log"
    mise run taps --sim "$name" --part "$part" &
    task=$!
    since=$(now)
    while kill -0 "$task" 2>/dev/null; do
        size=$(wc -c 2>/dev/null <"$log" || echo none)
        if [ "$size" != "$seen" ]; then
            seen=$size
            since=$(now)
        elif [ $(($(now) - since)) -ge "$still" ]; then
            say "what xcodebuild prints has stood still for $((still / 60)) minutes; the simulator is $(device state)"
            end "$task"
            return 124
        fi
        if [ "$(now)" -ge "$end_at" ]; then
            say "the job's time is nearly up: the tests are ended"
            end "$task"
            return 125
        fi
        sleep "$every"
    done
    wait "$task"
}

run
status=$?
if [ "$status" -eq 125 ]; then
    echo "::error::the tap tests did not finish in the job's time."
    exit 1
fi
[ "$status" -eq 124 ] || exit "$status"

echo "::warning::the tap tests stood still and were ended. The simulator is started afresh and they run once more."
rm -rf .build/taps-first
mv .build/taps .build/taps-first 2>/dev/null || mkdir -p .build/taps-first
[ ! -f "$log" ] || cp "$log" .build/taps-first/xcodebuild.log
[ ! -d .build/ios26 ] || cp -R .build/ios26 .build/taps-first/
udid=$(device udid)
[ "$udid" = gone ] || xcrun simctl shutdown "$udid" || say "shutting it down did not end well"
mkdir -p .build/ios26
IOS_VERSIONS=$IOS_VERSION SKIP_FETCH=1 START_MINUTES=20 bash tools/ios26.sh 2>&1 | tee .build/ios26/start-again.txt
if [ "${PIPESTATUS[0]}" -eq 0 ]; then
    run
    status=$?
    [ "$status" -eq 0 ] || echo "::error::the second run of the tap tests ended with $status (124: stood still again)."
else
    echo "::error::the simulator did not start again: no second run."
    status=1
fi
mkdir -p .build/taps
mv .build/taps-first .build/taps/first-run
echo "::notice::The first run stood still. Its result is in first-run/, the second run's beside it."
exit "$status"
