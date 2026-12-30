#!/bin/bash
# `mise run ids`: fails when a project.yml or a committed xcconfig gives a signing setting a value of its own.
# It judges the value that belongs to the key. XcodeGen reads the YAML, so a quoted key, a {…} map, an anchor or a
# comment changes nothing. It prints the file and the key, never the value.
set -euo pipefail

keys='^(DEVELOPMENT_TEAM|DevelopmentTeam|developmentTeam|BUNDLE_ID_PREFIX|bundleIdPrefix|PRODUCT_BUNDLE_IDENTIFIER|PROVISIONING_PROFILE|CODE_SIGN_IDENTITY)'
settings=$(mktemp -t shadowfax-ids)
trap 'rm -f "$settings"' EXIT

# Every setting of every file as: file, key, value.
git ls-files --cached --others --exclude-standard -- '*project.yml' '*.xcconfig' | while IFS= read -r file; do
    case $file in
    *.yml)
        # Not --quiet: it silences the dump itself. `jq -e` fails when there was nothing to read.
        xcodegen dump --no-env --type json --spec "$file" |
            jq -re --arg file "$file" '.. | objects | to_entries[] | [$file, .key, (.value // "" | tostring)] | @tsv' ||
            { echo "ids: can't read $file" >&2; exit 1; }
        ;;
    *)
        # KEY[condition] = value // comment
        awk -v file="$file" '
            { sub(/\/\/.*/, "") }
            match($0, /^[ \t]*[A-Za-z_][A-Za-z0-9_]*(\[[^]]*\])*[ \t]*=/) {
                key = substr($0, 1, RLENGTH - 1); value = substr($0, RLENGTH + 1)
                gsub(/^[ \t]+|\[.*|[ \t]+$/, "", key); gsub(/^[ \t]+|[ \t;]+$/, "", value)
                print file "\t" key "\t" value
            }' "$file"
        ;;
    esac
done > "$settings"

bad=$(awk -F '\t' -v keys="$keys" '
    $2 !~ keys { next }
    { value = $3; gsub(/^"|"$/, "", value) }
    value == "" || value == "$(inherited)" { next }
    $2 ~ /^(BUNDLE_ID_PREFIX|bundleIdPrefix)/ && value == "com.example" { next }
    $2 ~ /^PRODUCT_BUNDLE_IDENTIFIER/ && value ~ /^\$\(BUNDLE_ID_PREFIX\)[A-Za-z0-9.-]*$/ { next }
    $2 ~ /^CODE_SIGN_IDENTITY/ && value ~ /^(-|Apple (Development|Distribution)|iPhone (Developer|Distribution))$/ { next }
    { print $1 ": " $2 }' "$settings")

[ -z "$bad" ] || { printf 'ids: an id belongs in the ignored Config/Local.xcconfig, not in:\n%s\n' "$bad" >&2; exit 1; }
