#!/bin/bash
# Reads a finished app from the outside and says whether anything of Shadowfax is in it.
#
#   absent.sh [--all] [--may-hold <Part>]... <App.app | App.xcarchive>
#
# Exit 0: nothing of Shadowfax. 1: something, listed. 2: the app could not be read, which is never "absent".
#
# --may-hold names a product of the package that this store build is meant to hold: what is of that part alone is
# not counted against it. Name every part the app links, the ones it stands on too: Reports stands on the core,
# which is `Shadowfax`. A finding is of the parts whose names are in it, and of the core where it has none. A name
# is a whole word that begins with Shadowfax: one that no --may-hold gave counts. With no --may-hold, everything
# counts.
#
# It looks for the name every product and module of the package begins with, and for the one sentence of the
# package's that no other app has a reason to say. It reads every file in the app: the file's name, and, of a binary,
# the libraries it links, its symbols (Swift type names among them) and its strings, and of anything else its bytes.
# It needs Xcode's command line tools and nothing else, and it changes nothing in the app.
# shortcut: a packed file in the app (a zip) is read as it is, not unpacked. No build puts the package in one.
set -euo pipefail
export LC_ALL=C
# The system's own tools. A grep, a strings or an nm of somebody's own can read a file differently, or give up on it.
export PATH=/usr/bin:/bin:/usr/sbin:/sbin

name='Shadowfax'
# The empty menu's second line, up to its apostrophe.
words='This build opens the menu, and the app hasn'
shown=5

die() {
    echo "absent: $*" >&2
    exit 2
}

# search <grep's arguments>. Only grep's 1 means that nothing matched: after any other failure the app was not
# searched. Every search and count goes through here.
search() {
    /usr/bin/grep "$@" || [ $? -eq 1 ] || die "a search failed: grep $*"
}

usage="usage: absent.sh [--all] [--may-hold <Part>]... <App.app | App.xcarchive>"
# The parts the app may hold, each between spaces.
held=' '
while :; do
    case ${1:-} in
    --all) shown=1000000 ;;
    --may-hold)
        [[ ${2:-} =~ ^Shadowfax[A-Za-z]*$ ]] || die "--may-hold takes the name of a product of the package: ${2:-}"
        held="$held$2 "
        shift
        ;;
    *) break ;;
    esac
    shift
done
[ $# -eq 1 ] || die "$usage"
target=${1%/}
[ -d "$target" ] || die "no app at $1"

scratch=$(mktemp -d -t shadowfax-absent) || die "can't make a folder to work in"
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
allowed=0

# unheld <file of lines>: writes the lines that are of a part the app may not hold to $scratch/unheld.
# shortcut: a name Swift shortened in a place the demangler can't read counts as of the part it was shortened from.
# A part that is linked has other names in full. The real thing reads the binary's own type records.
unheld() {
    if [ "$held" = ' ' ]; then
        cp "$1" "$scratch/unheld" || die "can't copy $1"
        return
    fi
    # A Swift symbol hides a part's name behind another's: read it as it was written.
    xcrun swift-demangle <"$1" >"$scratch/plain" || die "can't read the Swift names in $1"
    # Line by line beside the lines as they are, which are what gets listed.
    awk -v held="$held" '
        NR == FNR { line[FNR] = $0; next }
        {
            rest = $0
            parts = 0
            other = 0
            while (match(rest, /Shadowfax[A-Za-z]*/)) {
                start = RSTART
                size = RLENGTH
                # Inside a Swift name the length is written before the name, and what follows that many letters is
                # not part of it: 9ShadowfaxE is Shadowfax. The longest such number that fits is the one.
                if (match(substr(rest, 1, start - 1), /[0-9]+$/)) {
                    digits = substr(rest, RSTART, RLENGTH)
                    for (i = 1; i <= length(digits); i++) {
                        told = substr(digits, i) + 0
                        if (told >= 9 && told <= size) {
                            size = told
                            break
                        }
                    }
                }
                parts++
                if (!index(held, " " substr(rest, start, size) " ")) other = 1
                rest = substr(rest, start + size)
            }
            if (!parts && !index(held, " Shadowfax ")) other = 1
            if (other) print line[FNR]
        }' "$1" "$scratch/plain" >"$scratch/unheld" || die "can't sort the parts in $1"
}

# found <what> <where> <file of lines>: one finding for each line of the file that counts.
found() {
    local all count
    all=$(search -c '' "$3")
    [ "$all" -gt 0 ] || return 0
    unheld "$3"
    count=$(search -c '' "$scratch/unheld")
    allowed=$((allowed + all - count))
    [ "$count" -gt 0 ] || return 0
    awk -v what="$1" -v where="$2" -v shown="$shown" 'NR <= shown { print "  " what "  " where ": " $0 }' \
        "$scratch/unheld" >>"$findings"
    [ "$count" -le "$shown" ] || printf '  %s  %s: and %s more (--all lists every one)\n' "$1" "$2" \
        $((count - shown)) >>"$findings"
}

# named <path in the app>: a file or folder whose name is the package's, and counts.
named() {
    printf '%s\n' "$1" >"$scratch/name"
    unheld "$scratch/name"
    if [ -s "$scratch/unheld" ]; then
        printf '  file  %s\n' "$1" >>"$findings"
    else
        allowed=$((allowed + 1))
    fi
}

binaries=0 others=0 libraries=0 symbols=0 strings=0
for app in "${apps[@]}"; do
    main=$(plutil -extract CFBundleExecutable raw -o - "$app/Info.plist" 2>/dev/null) ||
        die "not an app, its Info.plist names no executable: $app"
    [ -f "$app/$main" ] || die "not an app, the executable its Info.plist names is missing: $app/$main"
    find "$app" -mindepth 1 -print0 >"$scratch/files" || die "can't list all of $app"

    while IFS= read -r -d '' path; do
        file=${path#"$app"/}
        case ${file##*/} in *"$name"*) named "$file" ;; esac
        [ -f "$path" ] && [ ! -L "$path" ] || continue
        [ -r "$path" ] || die "can't read $path"

        # The file's first bytes say what it is.
        start=$(od -An -tx1 -N6 "$path" | tr -d ' \n') || die "can't read $path"
        case $start in
        feedface* | feedfacf* | cefaedfe* | cffaedfe* | cafebabe* | cafebabf*)
            binaries=$((binaries + 1))
            otool -arch all -l "$path" >"$scratch/load" || die "can't read $path"
            search -E 'cryptid +[1-9]' "$scratch/load" >"$scratch/hits"
            [ ! -s "$scratch/hits" ] || die "$file is encrypted, as the store hands an app out: check the archive you upload"
            otool -arch all -L "$path" >"$scratch/linked" || die "can't read what $path links"
            sed -n 's/^'$'\t''\(.*\) (compatibility.*/\1/p' "$scratch/linked" | sort -u >"$scratch/libs"
            nm -arch all -j "$path" 2>"$scratch/errors" >"$scratch/nm" || die "can't read the symbols of $path"
            # `-` reads every byte of the file. `-a` reads its sections only.
            strings - "$path" >"$scratch/text" || die "can't read the strings of $path"
            sort -u "$scratch/nm" >"$scratch/symbols"
            sort -u "$scratch/text" >"$scratch/strings"
            # One count at a time: a count that failed inside a sum would not stop the script.
            count=$(search -c '' "$scratch/libs")
            libraries=$((libraries + count))
            count=$(search -c '' "$scratch/symbols")
            symbols=$((symbols + count))
            count=$(search -c '' "$scratch/strings")
            strings=$((strings + count))

            search -F "$name" "$scratch/libs" >"$scratch/hits"
            found links "$file" "$scratch/hits"
            search -F "$name" "$scratch/symbols" >"$scratch/named"
            found symbol "$file" "$scratch/named"
            # The symbol table is made of strings too: what is left here is in the code and its data.
            search -F -e "$name" -e "$words" "$scratch/strings" | comm -23 - "$scratch/named" >"$scratch/hits"
            found string "$file" "$scratch/hits"
            ;;
        *)
            others=$((others + 1))
            data=$path
            # A compiled property list or string table holds some of its words in UTF-16: read it as XML.
            if [ "$start" = 62706c697374 ]; then # "bplist"
                data=$scratch/plist
                plutil -convert xml1 -o "$data" "$path" || die "can't read $path"
            fi
            # What is shown goes on to the end of its last word: a name cut in two would be read as no part's.
            search -aoE "[[:print:]]{0,40}($name|$words)[[:print:]]{0,40}[A-Za-z0-9_]*" "$data" |
                sort -u >"$scratch/hits"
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
if [ "$held" = ' ' ]; then
    echo "absent: nothing of Shadowfax is in this app"
else
    echo "absent: nothing of Shadowfax is in this app beyond:${held% } ($allowed findings are of those)"
fi
verdict=clean
