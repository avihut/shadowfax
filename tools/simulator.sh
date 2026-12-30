#!/bin/sh
# Prints the id of the simulator named $1 on the selected Xcode's iOS, making an iPhone 17 of that name when
# there is none. Used by `mise run sim` and `mise run taps`.
set -eu
ios=$(xcrun --sdk iphonesimulator --show-sdk-version | tr . -)
runtime="com.apple.CoreSimulator.SimRuntime.iOS-$ios"
udid=$(xcrun simctl list devices available -j |
    jq -r --arg runtime "$runtime" --arg name "$1" 'first(.devices[$runtime][]? | select(.name == $name) | .udid) // empty')
[ -n "$udid" ] || udid=$(xcrun simctl create "$1" "iPhone 17" "$runtime")
echo "$udid"
