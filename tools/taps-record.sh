#!/bin/sh
# Notes what the Mac does while the tap tests run, so that the next false red says why (mise.toml, `taps`):
#   taps-record.sh <what xcodebuild prints> <folder> <the task's process id>
# Every 10 s a line in <folder>/record.txt: the time, the minutes since the Mac started, the load, and the five
# processes that use the most processor time. Once one and the same Trail Log has been asked to end for 20 s, one
# `sample` of it, and on a GitHub runner one `spindump` of the whole Mac. What it writes goes up to a public
# repository: names of processes, and no line that holds a path.
# It ends with the task, and nothing it does changes how the task ends.
set -u
log=$1 out=$2 task=$3
child=
trap '[ -z "$child" ] || kill "$child" 2>/dev/null; exit 0' HUP INT TERM

# In the background, so that a signal is heard at once, and takes the command along.
run() {
    "$@" &
    child=$!
    wait "$child"
    status=$?
    child=
    return "$status"
}

say() {
    echo "$(date -u +%H:%M:%SZ) $*" >>"$out/record.txt"
}

# How the log grows says that its lines come as they are printed.
note() {
    booted=$(sysctl -n kern.boottime | sed 's/^{ sec = \([0-9]*\).*/\1/')
    busiest=$(ps -Acro pcpu=,comm= | head -n 5 | awk '{ $1 = $1; printf "%s%s", between, $0; between = "; " }')
    lines=$(wc -l 2>/dev/null <"$log" || echo 0)
    say "up $((($(date +%s) - booted) / 60)) min, load $(sysctl -n vm.loadavg), log $((lines)) lines; busiest: $busiest"
}

# Keeps a report without the lines that hold a path: a path names folders, and may name a person. The report as it
# came is written beside the log, outside the folder that goes up, where a run broken off may leave it.
keep() {
    sed '/[[:space:]]\//d' "$1" >"$2"
    rm -f "$1"
}

# What is known of a Trail Log that does not end. The whole Mac first: it says whether anything got a turn.
record() {
    say "$1 was asked to end 20 s ago, and no step has followed"
    if [ -n "${GITHUB_ACTIONS:-}" ]; then
        # `-n`: it never asks. Printed and redirected, so that no file of root's is left behind. In time order, as
        # XCTest's own dumps are, and with a limit, so that one that hangs does not stop the notes.
        if run sudo -n spindump -notarget 5 -timeline -timelimit 60 -noBinary -stdout -o /dev/null \
            >"$log.spindump" 2>/dev/null; then
            keep "$log.spindump" "$out/spindump.txt"
            say "spindump.txt: the whole Mac, 5 s"
        else
            rm -f "$log.spindump"
            say "spindump: failed"
        fi
    fi
    if ! kill -0 "$1" 2>/dev/null; then
        say "sample: none, process $1 is gone"
    elif run sample "$1" 3 -file "$log.sample" >/dev/null 2>&1; then
        keep "$log.sample" "$out/sample.txt"
        say "sample.txt: process $1, 3 s"
    else
        say "sample: failed"
    fi
}

asked='' since=0 recorded='' tick=0
while kill -0 "$task" 2>/dev/null; do
    [ $((tick % 5)) -ne 0 ] || note
    tick=$((tick + 1))
    # XCTest prints each of its steps. While it waits for an app to end, that step stays the last one.
    pid=$(tail -n 100 "$log" 2>/dev/null | grep -a ' t = ' | tail -n 1 |
        sed -n 's/.* Terminate com\.example\.traillog:\([0-9][0-9]*\).*/\1/p')
    if [ "$pid" != "$asked" ]; then
        asked=$pid
        since=$(date +%s)
    # Only while that process is there: the next step waits for the new app's start too, which can take long.
    elif [ -n "$pid" ] && [ -z "$recorded" ] && kill -0 "$pid" 2>/dev/null && [ $(($(date +%s) - since)) -ge 20 ]; then
        recorded=yes # once a run, and no more
        record "$pid"
    fi
    run sleep 2
done
