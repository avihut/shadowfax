#!/bin/bash
# TRIAL, on a GitHub runner only: gets iOS 26.0, builds its shared cache, and starts "Shadowfax iOS 26", an iPhone 17
# on it. If 26.0 can't be had or won't start, the same with 26.5. What it writes of a start that failed stays in
# .build/ios26/. On success it writes SIM_IOS_MAX to $GITHUB_ENV, for tools/simulator.sh. IOS_VERSIONS names other
# versions to try, and START_MINUTES how long each may take. With SKIP_FETCH nothing is downloaded.
#
# The first run (8ee4176) is why: on both Macs `simctl bootstatus -b`, asked of an iOS installed minutes before, ended
# with "Connection interrupted" while update_dyld_sim_shared_cache was still at work.
set -u

name="Shadowfax iOS 26"
notes=.build/ios26
caches=${CACHE_ROOT:-/Library/Developer/CoreSimulator/Caches/dyld}
logs=${SIM_LOGS:-$HOME/Library/Logs}
start_limit=$((${START_MINUTES:-22} * 60)) # for one iOS, from its cache to a calm Mac
versions=${IOS_VERSIONS:-26.0 26.5}
cache_limit=$((12 * 60))
calm_limit=$((15 * 60))
calm_load=60
asks=3
udid=
mkdir -p "$notes"

now() { date +%s; }
say() { echo "$(date -u +%H:%M:%SZ) $*"; }
free() { say "free disk $1:"; df -h /; }
load() { sysctl -n vm.loadavg | awk '{ print int($2) }'; }

# Runs a command and ends it at $deadline, with 124. It ends nothing that it did not start.
limited() {
    "$@" &
    local child=$!
    while kill -0 "$child" 2>/dev/null; do
        if [ "$(now)" -ge "$deadline" ]; then
            kill "$child" 2>/dev/null
            sleep 5
            kill -9 "$child" 2>/dev/null
            wait "$child" 2>/dev/null
            echo "ended at the time limit: $*"
            return 124
        fi
        sleep 5
    done
    wait "$child"
}

# Is an iOS of version $1 ready to use? A 26.0.1 counts as 26.0.
there() {
    xcrun simctl list runtimes available -j | jq -e --arg version "$1" 'any(.runtimes[];
        (.identifier | contains(".SimRuntime.iOS-")) and (.version | split(".")[:2] | join(".")) == $version)' >/dev/null
}

# Downloads iOS $1, and gives it five minutes to be listed.
fetch() {
    local begun
    free "before the download of iOS $1"
    begun=$(now)
    if ! xcodebuild -downloadPlatform iOS -buildVersion "$1"; then
        say "iOS $1: the download failed after $(($(now) - begun)) s"
        return 1
    fi
    say "iOS $1: the download took $(($(now) - begun)) s"
    free "after it"
    for _ in $(seq 30); do
        if there "$1"; then
            xcrun simctl list runtimes -j | jq -r '.runtimes[] | select(.identifier | contains(".SimRuntime.iOS-26-"))
                | "installed: \(.name), version \(.version), build \(.buildversion), available: \(.isAvailable)"'
            return 0
        fi
        sleep 10
    done
    say "iOS $1: xcodebuild ended well, and no such iOS is listed"
    return 1
}

cache_built() { ls "$caches"/*/"$1".*/dyld_sim_shared_cache_* >/dev/null 2>&1; }
cache_at_work() { pgrep -f update_dyld_sim_shared_cache >/dev/null 2>&1; }

# Asks for the shared cache of runtime $1, and waits for it. A start is asked for whether it came or not.
cache() {
    local begun until idle=0
    begun=$(now)
    until=$((begun + cache_limit))
    say "asking for the shared cache of ${1##*.}"
    limited xcrun simctl runtime dyld_shared_cache update "$1" ||
        limited xcrun simctl runtime dyld_shared_cache update --all ||
        say "simctl did not take the request: what builds it by itself is waited for"
    while [ "$(now)" -lt "$until" ]; do
        if cache_at_work; then
            idle=0
        elif cache_built "$1"; then
            say "the shared cache is there after $(($(now) - begun)) s, load $(load)"
            return 0
        else
            idle=$((idle + 1))
            # Nothing is building, and nothing is where it was looked for: a minute of that is enough.
            if [ "$idle" -ge 6 ]; then
                say "nothing is building a cache, and none was found under $caches, after $(($(now) - begun)) s"
                return 0
            fi
        fi
        sleep 10
    done
    say "the shared cache was not seen finished after $(($(now) - begun)) s, load $(load)"
}

state() {
    xcrun simctl list devices -j |
        jq -r --arg udid "$udid" 'first(.devices[][] | select(.udid == $udid) | .state) // "gone"'
}

# Waits for the load to stay down. A Mac that does not calm is not a simulator that did not start.
calm() {
    local begun until seen=0 at
    begun=$(now)
    until=$((begun + calm_limit))
    [ "$until" -le "$deadline" ] || until=$deadline
    while [ "$(now)" -lt "$until" ]; do
        at=$(load)
        if [ "$at" -lt "$calm_load" ]; then seen=$((seen + 1)); else seen=0; fi
        if [ "$seen" -ge 3 ]; then
            say "the load is down to $at after $(($(now) - begun)) s"
            return 0
        fi
        sleep 30
    done
    say "the load is still $(load) after $(($(now) - begun)) s: going on"
}

# Keeps what the simulator said about iOS $1, and prints the end of it.
keep() {
    local to="$notes/$1" file
    mkdir -p "$to"
    deadline=$(($(now) + 60))
    say "what the simulator said of iOS $1:"
    if [ -f "$logs/CoreSimulator/CoreSimulator.log" ]; then
        tail -n 4000 "$logs/CoreSimulator/CoreSimulator.log" >"$to/CoreSimulator.log"
        echo "--- the last 60 lines of CoreSimulator.log"
        tail -n 60 "$to/CoreSimulator.log"
    else
        echo "there is no CoreSimulator.log"
    fi
    for file in "$caches"/*/*SimRuntime.iOS-"${1//./-}".*/*.txt "$caches"/*/inc/*/*.txt; do
        [ ! -f "$file" ] || cp "$file" "$to/"
    done
    # Names alone: which programs crashed meanwhile.
    ls -t "$logs/DiagnosticReports" 2>/dev/null | head -n 30 >"$to/crash-report-names.txt"
    limited xcrun simctl list devices >"$to/devices.txt" 2>&1
    free "now"
}

# Starts "Shadowfax iOS 26" on iOS $1. Its runtime is checked here: a 27 is never started.
start() {
    local runtime want ask status said
    want="com.apple.CoreSimulator.SimRuntime.iOS-$(echo "$1" | tr . -)"
    deadline=$(($(now) + start_limit))
    udid=$(SIM_IOS_MAX=$1 sh tools/simulator.sh "$name") || return 1
    runtime=$(xcrun simctl list devices available -j |
        jq -r --arg udid "$udid" '.devices | to_entries[] | select(any(.value[]; .udid == $udid)) | .key')
    if [ "$runtime" != "$want" ]; then
        say "\"$name\" is on '${runtime##*.}' and not on iOS $1"
        return 1
    fi
    cache "$runtime"
    for ask in $(seq "$asks"); do
        if [ "$(now)" -ge "$deadline" ]; then
            say "the time for iOS $1 is up"
            return 1
        fi
        said="$notes/bootstatus-$1-$ask.txt"
        say "start $ask of $asks, load $(load)"
        limited xcrun simctl bootstatus "$udid" -b >"$said" 2>&1
        status=$?
        tail -n 8 "$said"
        if [ "$status" -eq 0 ]; then
            say "bootstatus says it has started, load $(load)"
            calm
            if [ "$(state)" = Booted ]; then
                say "\"$name\" is running iOS $1"
                return 0
            fi
            say "and it is not running any more: $(state)"
        else
            say "start $ask ended with $status"
        fi
        sleep 30
    done
    return 1
}

for version in $versions; do
    if [ -z "${SKIP_FETCH:-}" ] && ! fetch "$version"; then
        echo "::warning::iOS $version could not be had."
        continue
    fi
    if start "$version"; then
        echo "SIM_IOS_MAX=$version" >>"$GITHUB_ENV"
        echo "::notice::\"$name\" started on iOS $version."
        free "before the taps"
        exit 0
    fi
    echo "::warning::iOS $version did NOT START in the simulator."
    keep "$version"
    if [ -n "$udid" ]; then
        deadline=$(($(now) + 120))
        limited xcrun simctl shutdown "$udid" || say "shutting it down did not end well"
        udid=
    fi
done
echo "::error::no iOS is running of those tried ($versions): no tap test is run."
exit 1
