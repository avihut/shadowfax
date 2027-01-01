#!/bin/sh
# A TRIAL THAT IS NEVER MERGED: how a crash case came out, from what the run printed ($1) and left behind.
echo "--- why it is red"
grep -a '::error::' "$1"
for result in .build/taps/*.xcresult; do
    echo "--- ${result##*/}"
    xcrun xcresulttool get test-results summary --path "$result" |
        jq -r '"passed \(.passedTests), failed \(.failedTests)", .testFailures[].failureText'
    folder=$(mktemp -d)
    xcrun xcresulttool export diagnostics --path "$result" --output-path "$folder/d" >/dev/null
    echo "reports of Trail Log's in its diagnostics:"
    find "$folder" -name 'TrailLog*.ips' | sed 's|.*/||'
done
echo "--- reports macOS wrote, and how often each names a simulator"
find "$HOME/Library/Logs/DiagnosticReports" "$HOME/Library/Developer/CoreSimulator/Devices" -name 'TrailLog*.ips' \
    -exec sh -c 'echo "${1##*/}: $(grep -c "CoreSimulator/Devices\|SimDevice" "$1")"' _ {} \;
