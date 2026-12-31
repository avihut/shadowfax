#!/bin/bash
# Reads what built code of the package needs from the system, and fails on any interface that Apple asks an app to
# give a reason for. So an app that adds the package declares nothing for it.
#
#   reasons.sh <product's object file or binary>...
#
# Exit 0: none of them. 1: some, each named with its product. 2: a file could not be read, which is never "none".
#
# The list is Apple's, as it stood on 31 December 2026. The page is
# https://developer.apple.com/documentation/bundleresources/describing-use-of-required-reason-api
# and the interfaces are listed under each value of the manifest's key NSPrivacyAccessedAPIType, which it links.
set -euo pipefail
export LC_ALL=C
# The system's own tools, as in absent.sh.
export PATH=/usr/bin:/bin:/usr/sbin:/sbin

die() {
    echo "reasons: $*" >&2
    exit 2
}

[ $# -gt 0 ] || die "usage: reasons.sh <object file>..."
scratch=$(mktemp -d -t shadowfax-reasons) || die "can't make a folder to work in"
# Only the verdict at the end may say 0 or 1, as in absent.sh.
verdict=
finish() {
    status=$?
    rm -rf "$scratch"
    [ -n "$verdict" ] || status=2
    exit "$status"
}
trap finish EXIT

# One interface a line: the category, the interface, and what needs it looks like. A name is either a symbol the code
# leaves for the system to give, or `selector:` and an Objective-C method it may call. A `UserDefaults` that the app
# hands over leaves neither class nor constant: the code's own Swift names say its type, and its calls their names.
cat >"$scratch/rules" <<'EOF'
FileTimestamp FileAttributeKey.creationDate ^_NSFileCreationDate$
FileTimestamp FileAttributeKey.modificationDate ^_NSFileModificationDate$
FileTimestamp UIDocument.fileModificationDate ^(selector:|_objc_msgSend\$)fileModificationDate$
FileTimestamp URLResourceKey.contentModificationDateKey ^_NSURLContentModificationDateKey$|URLResourceValuesV[0-9]+contentModificationDate
FileTimestamp URLResourceKey.creationDateKey ^_NSURLCreationDateKey$|URLResourceValuesV[0-9]+creationDate
FileTimestamp stat ^_stat(\$INODE64)?$
FileTimestamp fstat ^_fstat(\$INODE64)?$
FileTimestamp fstatat ^_fstatat(\$INODE64)?$
FileTimestamp lstat ^_lstat(\$INODE64)?$
FileTimestamp getattrlistbulk ^_getattrlistbulk$
FileTimestamp,DiskSpace getattrlist ^_getattrlist$
FileTimestamp,DiskSpace fgetattrlist ^_fgetattrlist$
FileTimestamp,DiskSpace getattrlistat ^_getattrlistat$
SystemBootTime ProcessInfo.systemUptime ^(selector:|_objc_msgSend\$)systemUptime$
SystemBootTime mach_absolute_time ^_mach_absolute_time$
DiskSpace URLResourceKey.volumeAvailableCapacityKey ^_NSURLVolumeAvailableCapacityKey$|URLResourceValuesV[0-9]+volumeAvailableCapacity[^A-Za-z]
DiskSpace URLResourceKey.volumeAvailableCapacityForImportantUsageKey ^_NSURLVolumeAvailableCapacityForImportantUsageKey$|volumeAvailableCapacityForImportantUsage
DiskSpace URLResourceKey.volumeAvailableCapacityForOpportunisticUsageKey ^_NSURLVolumeAvailableCapacityForOpportunisticUsageKey$|volumeAvailableCapacityForOpportunisticUsage
DiskSpace URLResourceKey.volumeTotalCapacityKey ^_NSURLVolumeTotalCapacityKey$|URLResourceValuesV[0-9]+volumeTotalCapacity
DiskSpace FileAttributeKey.systemFreeSize ^_NSFileSystemFreeSize$
DiskSpace FileAttributeKey.systemSize ^_NSFileSystemSize$
DiskSpace statfs ^_statfs(\$INODE64)?$
DiskSpace statvfs ^_statvfs$
DiskSpace fstatfs ^_fstatfs(\$INODE64)?$
DiskSpace fstatvfs ^_fstatvfs$
ActiveKeyboards UITextInputMode.activeInputModes ^(selector:|_objc_msgSend\$)activeInputModes$
UserDefaults UserDefaults ^_OBJC_CLASS_\$_NSUserDefaults$
UserDefaults UserDefaults.handed-over So14NSUserDefaultsC
UserDefaults UserDefaults.reading ^(selector:|_objc_msgSend\$)(bool|integer|float|double|string|array|stringArray|data|URL|dictionary)ForKey:$
UserDefaults UserDefaults.writing ^(selector:|_objc_msgSend\$)(set(Bool|Integer|Float|Double|URL):forKey|registerDefaults):$
UserDefaults SwiftUI.AppStorage ^_\$s7SwiftUI10AppStorageV
EOF

findings=$scratch/findings
: >"$findings"
products=
for file in "$@"; do
    [ -f "$file" ] && [ -r "$file" ] || die "can't read $file"
    product=${file##*/}
    product=${product%.o}

    nm -arch all -u -j "$file" >"$scratch/needs" 2>"$scratch/errors" || die "can't read the symbols of $file"
    # Built code always needs something of the system. A file that needs nothing was not read.
    [ -s "$scratch/needs" ] || die "found no symbol that $file needs"
    # The names of what the code holds itself, for the types they spell.
    nm -arch all -j "$file" >"$scratch/holds" 2>"$scratch/errors" || die "can't read the symbols of $file"
    status=0
    /usr/bin/grep -F So14NSUserDefaultsC "$scratch/holds" >>"$scratch/needs" || status=$?
    [ "$status" -le 1 ] || die "a search failed in the symbols of $file"
    otool -arch all -v -s __TEXT __objc_methname "$file" >"$scratch/methods" || die "can't read the methods of $file"
    sed -n 's/^[0-9a-f]\{8,\}[[:space:]]*/selector:/p' "$scratch/methods" >>"$scratch/needs" ||
        die "can't read the methods of $file"

    while read -r category interface pattern; do
        status=0
        /usr/bin/grep -m1 -E -e "$pattern" "$scratch/needs" >"$scratch/hit" || status=$?
        # Only grep's 1 means that nothing matched.
        [ "$status" -le 1 ] || die "a search failed: $pattern"
        [ "$status" -eq 1 ] ||
            printf '  %s  %s  %s  (%s)\n' "$product" "$category" "$interface" "$(cat "$scratch/hit")" >>"$findings"
    done <"$scratch/rules"
    products="$products $product"
done

if [ -s "$findings" ]; then
    cat "$findings"
    echo "reasons: Apple asks a reason for these (NSPrivacyAccessedAPICategory...), and the package may use none"
    verdict=found
    exit 1
fi
echo "reasons: nothing of Apple's required-reason list in:$products"
verdict=clean
