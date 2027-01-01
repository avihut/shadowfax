#!/bin/bash
# `mise run device`: builds Trail Log for a connected iPhone, signed with the team in Config/Local.xcconfig, installs
# it and opens it. $1 is the iPhone's name, needed only when more than one is connected.
# No id is printed. The team, the bundle id prefix and the iPhone's ids are taken out of the log, but it can still
# hold a name, such as the signer's, or the id of an account, a profile or another device, so it isn't for sharing.
# Xcode keeps a log of its own of the same build under .build/DerivedData/Logs, with nothing taken out.
set -euo pipefail

name=${1:-}
project=Samples/TrailLog/TrailLog.xcodeproj
data=.build/DerivedData
log=.build/device.log

die() {
    echo "device: $*" >&2
    exit 1
}

# xcodebuild reads Config/Local.xcconfig, this script doesn't. What it answers holds the team, so it is never printed.
settings=$(xcodebuild -showBuildSettings -project "$project" -scheme TrailLog -configuration Debug \
    -destination 'generic/platform=iOS' -derivedDataPath "$data" 2>/dev/null) ||
    die "can't read the project's settings, open it with \`mise run xcode\` to see why"
setting() { sed -nE "/^ *$1 = /{s///p;q;}" <<<"$settings"; }
team=$(setting DEVELOPMENT_TEAM)
prefix=$(setting BUNDLE_ID_PREFIX)
if ! [[ $team =~ ^[A-Z0-9]{10}$ ]] || [ -z "$prefix" ] || [ "$prefix" = com.example ]; then
    die "copy Config/Local.example.xcconfig to Config/Local.xcconfig, and set your team and your bundle id prefix there"
fi
# Where the settings say the app is built, whatever folder that is.
app=$(setting TARGET_BUILD_DIR)/$(setting WRAPPER_NAME)

list=$(mktemp -t shadowfax-devices)
trap 'rm -f "$list"' EXIT
xcrun devicectl list devices --timeout 15 --quiet --json-output "$list" >/dev/null 2>&1 || true
# A name can come in either of Unicode's forms, an ü as one letter or as u and its two dots, typed as much as pasted,
# and jq tells them apart: the name asked for and the list's names are compared in one form. Shown is the phone's own.
nfc() { perl -CSD -MUnicode::Normalize -pe '$_ = NFC($_)'; }
# On a line of its own, so that a failure stops here: an empty name would take any iPhone.
wanted=$(printf %s "$name" | nfc)
# A name of line breaks alone comes out empty, which would take any iPhone.
[ -z "$name" ] || [ -n "$wanted" ] || die "can't read the name asked for"
# A simulator and an iPad are on the list too. A phone on a cable has no tunnel until something uses it, so only
# "unavailable" means that it can't be reached. A name as iOS gives it, "Ann’s iPhone", is typed with a plain '.
# shortcut: Xcode 27.3's devicectl calls these three dictionaries deprecated. Once they are gone no iPhone is found:
# read its `properties` then.
# Without the second list no iPhone is taken: each would count as "(no name)".
phones=$(jq -c --arg name "$wanted" --slurpfile nfc <(nfc <"$list") 'def plain: gsub("\u2019"; "\u0027");
    [[.result.devices, ($nfc[0].result.devices // error("no second list"))] | transpose[]
    | (.[1].deviceProperties.name // "(no name)" | plain) as $same | .[0]
    | select(.hardwareProperties.deviceType == "iPhone" and .hardwareProperties.reality == "physical")
    | select(.connectionProperties.pairingState == "paired" and .connectionProperties.tunnelState != "unavailable")
    | select($name == "" or $same == ($name | plain))
    | {id: .identifier, udid: .hardwareProperties.udid, name: (.deviceProperties.name // "(no name)"),
       ids: [.identifier, .hardwareProperties.udid, (.hardwareProperties.udid | strings | gsub("-"; "")),
             .hardwareProperties.ecid, .hardwareProperties.serialNumber]}]' "$list" 2>/dev/null) || phones=
[ -n "$phones" ] || phones='[]' # no list, or an empty one
case $(jq length <<<"$phones") in
0) die "found no connected iPhone${name:+ named \"$name\"}: plug it in, unlock it, and trust this Mac" ;;
1) ;;
*)
    [ -z "$name" ] ||
        die "more than one connected iPhone is named \"$name\": unplug one, or rename it in its Settings"
    die "more than one iPhone is connected, say which with --phone: $(jq -r 'map("\"\(.name)\"") | join(", ")' <<<"$phones")"
    ;;
esac
phone=$(jq -r '.[0].id' <<<"$phones")
ids=$(jq -r '.[0].ids[] | select(. != null and . != "")' <<<"$phones")
name=$(jq -r '.[0].name' <<<"$phones")
# xcodebuild knows the iPhone by this one, devicectl by the other.
udid=$(jq -r '.[0].udid // empty' <<<"$phones")
[ -n "$udid" ] || die "the list of devices gives no UDID for $name, so Trail Log can't be built for it"

mkdir -p .build
: >"$log"
# Runs a command with all it says in the log, with the ids taken out as plain text, whatever signs they hold.
logged() {
    "$@" 2>&1 | TEAM=$team PREFIX=$prefix IDS=$ids perl -pe '
        s/\Q$ENV{TEAM}\E/<team>/gi; s/\Q$ENV{PREFIX}\E/<prefix>/gi;
        for $id (split /\n/, $ENV{IDS}) { s/\Q$id\E/<phone>/gi }' >>"$log"
}

# No line of the log is printed: one of Xcode's errors can name the signer, the account or a profile.
# For this iPhone and no generic one: Xcode registers only the destination's device with the account.
echo "device: building Trail Log for $name"
logged xcodebuild build -project "$project" -scheme TrailLog -configuration Debug \
    -destination "id=$udid" -derivedDataPath "$data" \
    -allowProvisioningUpdates -allowProvisioningDeviceRegistration ||
    die "the build failed, see $log, which isn't for sharing"
logged xcrun devicectl device install app --device "$phone" "$app" ||
    die "it couldn't be installed: unlock the iPhone and try again, or see $log, which isn't for sharing"
logged xcrun devicectl device process launch --device "$phone" "$prefix.traillog" ||
    die "it is installed but didn't open: unlock the iPhone and tap Trail Log, or see $log, which isn't for sharing"
echo "device: Trail Log is open on $name"
