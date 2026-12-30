#!/bin/bash
# `mise run secrets`: fails on signing material or a secret in any file git sees, tracked or not yet ignored. The
# ignored Config/Local.xcconfig and the build folders are never read.
# gitleaks reads the files twice. As a folder, for the default rules that belong to a kind of file. And as a stream,
# which has no path, so that no list of skipped paths applies. In neither can a comment in a file switch a finding
# off. A compressed file (a picture, a PDF, an archive) is at most read as bytes: a secret inside one is not found.
set -euo pipefail

options=(--no-banner --no-color --redact --verbose --ignore-gitleaks-allow --config .gitleaks.toml)
# gitleaks skips a whole stream that starts like a binary file, so every stream starts with spaces.
padded() {
    { printf '%512s' ''; for file in "$@"; do cat -- "$file" && echo; done; } | gitleaks stdin "${options[@]}"
}

files=()
bad=0
while IFS= read -r -d '' file; do
    [ -f "$file" ] || continue
    files+=("$file")
    if printf '%s\n' "$file" | grep -qiE '\.(p8|p12|pfx|pem|key|cer|mobileprovision|provisionprofile)$'; then
        echo "secrets: signing material: $file" >&2
        bad=1
    fi
done < <(git ls-files -z --cached --others --exclude-standard)

scratch=$(mktemp -d -t shadowfax-secrets)
trap 'rm -rf "$scratch"' EXIT
printf '%s\0' "${files[@]}" | rsync -0 -a --files-from=- . "$scratch"
gitleaks dir "${options[@]}" "$scratch" || bad=1

# One stream of everything together. Only after a finding is each file streamed by itself, to name it.
if ! padded "${files[@]}" >/dev/null 2>&1; then
    for file in "${files[@]}"; do
        padded "$file" 2>/dev/null || echo "secrets: in $file" >&2
    done
    bad=1
fi

[ "$bad" -eq 0 ] || { echo "secrets: move it to Config/Local.xcconfig, or keep it out of the repo" >&2; exit 1; }
