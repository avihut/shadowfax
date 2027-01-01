#!/bin/bash
# TRIAL: everything that doesn't compile with the selected Xcode, in one run. It goes on after a failure, and exits 1
# at the end if anything failed.
set -uo pipefail
failed=0
xcodebuild -version
sdk=$(xcrun --sdk iphonesimulator --show-sdk-path)
platform=$(xcrun --sdk iphonesimulator --show-sdk-platform-path)
out=.build/every-error
mkdir -p "$out"
# The compiler by itself, a module at a time. A module that fails is written all the same, so that what depends on it
# is read too: xcodebuild would skip it.
flags=(-sdk "$sdk" -target arm64-apple-ios18.0-simulator -swift-version 6 -I "$out" -parse-as-library
    -continue-building-after-errors -Xfrontend -experimental-allow-module-with-compiler-errors)
sweep() { # <module> <folder> <flags>...
    local module=$1 folder=$2
    shift 2
    echo "::group::compiler: $module"
    # shellcheck disable=SC2046
    xcrun --sdk iphonesimulator swiftc "${flags[@]}" -module-name "$module" "$@" $(find "$folder" -name '*.swift') \
        2>&1 | tee "$out/$module.log" || { echo "::error::the compiler failed on $module"; failed=1; }
    echo "::endgroup::"
    if grep -q "error:" "$out/$module.log"; then
        failed=1
    fi
}
for module in Shadowfax ShadowfaxDiagnostics ShadowfaxReports; do
    sweep "$module" "Sources/$module" -package-name shadowfax -emit-module -emit-module-path "$out/$module.swiftmodule"
done
sweep TrailLog Samples/TrailLog/Sources -D TRAIL_LOG_MENU -typecheck
sweep TrailLogTaps Samples/TrailLog/Taps -typecheck -F "$platform/Developer/Library/Frameworks" \
    -I "$platform/Developer/usr/lib"

# The real build, which is the proof: the sweep only type-checks.
build() { # <name> <xcodebuild's arguments>...
    local name=$1
    shift
    echo "::group::build: $name"
    xcodebuild "$@" -destination 'generic/platform=iOS Simulator' -derivedDataPath .build/DerivedData \
        -IDEBuildingContinueBuildingAfterErrors=YES ARCHS=arm64 2>&1 | tee "$out/build-$name.log" |
        xcbeautify --quiet || { echo "::error::$name did not build"; failed=1; }
    echo "::endgroup::"
}
build package build -scheme Shadowfax-Package
[ -e .build/DerivedData/Build/Products/Debug-iphonesimulator/ShadowfaxReports.o ] ||
    { echo "::error::ShadowfaxReports was not built"; failed=1; }
mise run xcode:gen
# shellcheck disable=SC2086
build trail-log build-for-testing -project Samples/TrailLog/TrailLog.xcodeproj -scheme TrailLog $SIM_BUILD

echo "== every error, once"
cat "$out"/*.log | grep "error:" | grep -v "^ " | sort -u
exit "$failed"
