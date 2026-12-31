#!/bin/bash
# `mise run absent`: builds Trail Log's three setups as they go to the store, unsigned, for a device, and reads each
# finished app with tools/absent.sh. It also builds each setup with the package left in on purpose, which the check
# has to find: a check that finds nothing is only worth as much as what it is known to find.
set -euo pipefail

out=.build/absent
# Nothing of an earlier build may be in what is read.
rm -rf "$out"
mkdir -p "$out"
failures=

# A word of Trail Log's own debug menu: in the app only where the app's flag is on.
menu='menu.loadSampleTrips'

# build <target> <configuration>: the archive is $out/<target>-<configuration>.xcarchive.
build() {
    echo "absent: building $1, $2"
    xcodebuild archive -project Samples/TrailLog/TrailLog.xcodeproj -scheme "$1" -configuration "$2" \
        -destination 'generic/platform=iOS' -derivedDataPath "$out/DerivedData" -archivePath "$out/$1-$2.xcarchive" \
        CODE_SIGNING_ALLOWED=NO DEVELOPMENT_TEAM= BUNDLE_ID_PREFIX=com.example | xcbeautify --quiet
}

# check <target> <configuration> [--all]: builds, reads, and leaves the check's exit code in $status.
check() {
    build "$1" "$2"
    status=0
    bash tools/absent.sh ${3:+"$3"} "$out/$1-$2.xcarchive" || status=$?
}

fail() {
    echo "absent: FAILED: $*"
    failures="$failures
  $*"
}

has_menu() {
    grep -qa "$menu" "$out/$1-$2.xcarchive/Products/Applications/$1.app/$1"
}

echo
echo "== 1. A second app target: the store app is TrailLogStore"
check TrailLogStore Release
[ "$status" -eq 0 ] || fail "way 1: the store app holds Shadowfax, or could not be read (exit $status)"
echo "-- left in on purpose: the test app, TrailLogTest"
check TrailLogTest Release
[ "$status" -eq 1 ] || fail "way 1: the check did not find the package in the test app (exit $status)"

echo
echo "== 2. One target, linked in the test configurations only: TrailLog"
for config in Release StoreDebug; do
    check TrailLog "$config"
    [ "$status" -eq 0 ] || fail "way 2: the $config app holds Shadowfax, or could not be read (exit $status)"
done
echo "-- left in on purpose: the test configuration Beta"
check TrailLog Beta
[ "$status" -eq 1 ] || fail "way 2: the check did not find the package in the Beta app (exit $status)"

echo
echo "== 3. Linked in every configuration, used behind the app's flag: TrailLogLinked"
check TrailLogLinked Release --all
case $status in
0) third="absent" ;;
1) third="NOT absent: unused leftovers of Shadowfax, listed above. The app's own menu is not in it" ;;
*) third="not read" && fail "way 3: the store app could not be read (exit $status)" ;;
esac
! has_menu TrailLogLinked Release || fail "way 3: the app's debug menu is in the store app: the flag did not remove it"
echo "-- left in on purpose: the test configuration Beta"
check TrailLogLinked Beta
[ "$status" -eq 1 ] || fail "way 3: the check did not find the package in the Beta app (exit $status)"
has_menu TrailLogLinked Beta || fail "way 3: the menu's word is not found where the menu is, so its absence proves nothing"

echo
if [ -n "$failures" ]; then
    echo "absent: FAILED$failures"
    exit 1
fi
echo "absent: 1. a second app target:            absent"
echo "absent: 2. one target, per configuration:  absent (Release, StoreDebug)"
echo "absent: 3. linked everywhere, behind flag: $third"
echo "absent: left in on purpose, each of the three was found"
