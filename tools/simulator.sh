#!/bin/sh
# Prints the id of the simulator named $1 on the newest installed iOS that the selected Xcode's SDK can run,
# making an iPhone 17 of that name when there is none. Says on stderr which iOS it took. Used by `mise run sim`
# and `mise run taps`.
set -eu
die() {
    echo "simulator: $*" >&2
    exit 1
}
sdk=$(xcrun --sdk iphonesimulator --show-sdk-version)
runtimes=$(xcrun simctl list runtimes available -j) || die "can't read the list of iOS versions"
devices=$(xcrun simctl list devices available -j) || die "can't read the list of simulators"
# Else a list that came back empty or broken would read as "no such simulator", and a second one would be made.
printf '%s' "$devices" | jq -e '.devices | objects' >/dev/null || die "can't read the list of simulators"

# Versions are compared by major.minor, as numbers.
runtime=$(printf '%s' "$runtimes" | jq -er --arg sdk "$sdk" '
    def number: split(".")[:2] | map(tonumber);
    [.runtimes[] | select(.identifier | contains(".SimRuntime.iOS-")) | select((.version | number) <= ($sdk | number))]
    | max_by(.version | number) | .identifier') || die "found no installed iOS that SDK $sdk can run"
echo "simulator: iOS $(echo "${runtime##*.iOS-}" | tr - .)" >&2

udid=$(printf '%s' "$devices" |
    jq -r --arg runtime "$runtime" --arg name "$1" 'first(.devices[$runtime][]? | select(.name == $name) | .udid) // empty')
[ -n "$udid" ] || udid=$(xcrun simctl create "$1" "iPhone 17" "$runtime")
echo "$udid"
