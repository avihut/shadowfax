#!/bin/bash
# Reads a finished app from the outside and says whether anything of Shadowfax is in it.
#
#   absent.sh [--all] <App.app | App.xcarchive>
#
# Exit 0: nothing of Shadowfax. 1: something, listed. 2: the app could not be read, which is never "absent".
#
# It looks for the name every product and module of the package begins with, and for the one sentence of the
# package's that no other app has a reason to say. It reads every file in the app: the file's name, and, of a binary,
# the libraries it links, its symbols (Swift type names among them) and its strings, and of anything else its bytes.
# It needs Xcode's command line tools and nothing else, and it changes nothing in the app.
# shortcut: a packed file in the app (a zip) is read as it is, not unpacked. No build puts the package in one.
set -euo pipefail
export LC_ALL=C

name='Shadowfax'
# The empty menu's second line, up to its apostrophe.
words='This build opens the menu, and the app hasn'
shown=5

die() {
    echo "absent: $*" >&2
    exit 2
}

[ "${1:-}" != --all ] || { shown=1000000; shift; }
[ $# -eq 1 ] || die "usage: absent.sh [--all] <App.app | App.xcarchive>"
target=${1%/}
[ -d "$target" ] || die "no app at $1"

scratch=$(mktemp -d -t shadowfax-absent)
# Only the verdict at the end may say 0 or 1. Whatever else stops the script ends it with 2: macOS's bash would end
# it with 0 after some errors.
verdict=
finish() {
    status=$?
    rm -rf "$scratch"
    [ -n "$verdict" ] || status=2
    exit "$status"
}
trap finish EXIT

shopt -s nullglob
case $target in
*.app) apps=("$target") ;;
*.xcarchive) apps=("$target"/Products/Applications/*.app) ;;
*) die "not an .app or an .xcarchive: $1" ;;
esac
[ ${#apps[@]} -gt 0 ] || die "the archive holds no app: $1"

findings=$scratch/findings
: >"$findings"
# found <what> <where> [file of lines]: one finding, or one for each line of the file.
found() {
    if [ $# -eq 2 ]; then
        printf '  %s  %s\n' "$1" "$2" >>"$findings"
        return
    fi
    local count
    count=$(grep -c '' "$3" || true)
    [ "$count" -gt 0 ] || return 0
    awk -v what="$1" -v where="$2" -v shown="$shown" 'NR <= shown { print "  " what "  " where ": " $0 }' "$3" >>"$findings"
    [ "$count" -le "$shown" ] || printf '  %s  %s: and %s more (--all lists every one)\n' "$1" "$2" \
        $((count - shown)) >>"$findings"
}

binaries=0 others=0 libraries=0 symbols=0 strings=0
for app in "${apps[@]}"; do
    main=$(plutil -extract CFBundleExecutable raw -o - "$app/Info.plist" 2>/dev/null) ||
        die "not an app, its Info.plist names no executable: $app"
    [ -f "$app/$main" ] || die "not an app, the executable its Info.plist names is missing: $app/$main"
    find "$app" -mindepth 1 -print0 >"$scratch/files" || die "can't list all of $app"

    while IFS= read -r -d '' path; do
        file=${path#"$app"/}
        case ${file##*/} in *"$name"*) found file "$file" ;; esac
        [ -f "$path" ] && [ ! -L "$path" ] || continue
        [ -r "$path" ] || die "can't read $path"

        case $(od -An -tx1 -N4 "$path" | tr -d ' \n') in
        feedface | feedfacf | cefaedfe | cffaedfe | cafebabe | cafebabf)
            binaries=$((binaries + 1))
            otool -arch all -l "$path" >"$scratch/load" || die "can't read $path"
            ! grep -qE 'cryptid +[1-9]' "$scratch/load" ||
                die "$file is encrypted, as the store hands an app out: check the archive you upload"
            otool -arch all -L "$path" >"$scratch/linked" || die "can't read what $path links"
            sed -n 's/^'$'\t''\(.*\) (compatibility.*/\1/p' "$scratch/linked" | sort -u >"$scratch/libs"
            nm -arch all -j "$path" 2>"$scratch/errors" >"$scratch/nm" || die "can't read the symbols of $path"
            # `-` reads every byte of the file. `-a` reads its sections only.
            strings - "$path" >"$scratch/text" || die "can't read the strings of $path"
            sort -u "$scratch/nm" >"$scratch/symbols"
            sort -u "$scratch/text" >"$scratch/strings"
            libraries=$((libraries + $(grep -c '' "$scratch/libs" || true)))
            symbols=$((symbols + $(grep -c '' "$scratch/symbols" || true)))
            strings=$((strings + $(grep -c '' "$scratch/strings" || true)))

            grep -F "$name" "$scratch/libs" >"$scratch/hits" || true
            found links "$file" "$scratch/hits"
            { grep -F "$name" "$scratch/symbols" || true; } >"$scratch/named"
            # Spelled out where the toolchain can, or as they are.
            xcrun swift-demangle <"$scratch/named" >"$scratch/hits" 2>/dev/null || cp "$scratch/named" "$scratch/hits"
            found symbol "$file" "$scratch/hits"
            # The symbol table is made of strings too: what is left here is in the code and its data.
            { grep -F -e "$name" -e "$words" "$scratch/strings" || true; } | comm -23 - "$scratch/named" >"$scratch/hits"
            found string "$file" "$scratch/hits"
            ;;
        *)
            others=$((others + 1))
            data=$path
            # A compiled property list or string table holds some of its words in UTF-16: read it as XML.
            if [ "$(head -c 6 "$path")" = bplist ]; then
                data=$scratch/plist
                plutil -convert xml1 -o "$data" "$path" || die "can't read $path"
            fi
            { grep -aoE "[[:print:]]{0,40}($name|$words)[[:print:]]{0,40}" "$data" || true; } | sort -u >"$scratch/hits"
            found inside "$file" "$scratch/hits"
            ;;
        esac
    done <"$scratch/files"
done

# A binary that links nothing and holds no strings was not read.
[ "$binaries" -gt 0 ] && [ "$libraries" -gt 0 ] && [ "$strings" -gt 0 ] || die "found no binary to read in $1"
echo "absent: read $1"
echo "absent: binaries $binaries (libraries $libraries, symbols $symbols, strings $strings), other files $others"
if [ -s "$findings" ]; then
    cat "$findings"
    echo "absent: Shadowfax IS in this app"
    verdict=found
    exit 1
fi
echo "absent: nothing of Shadowfax is in this app"
verdict=clean
