#!/bin/bash
# Takes over the PKGBUILD and .SRCINFO files that an update left in a folder,
# and stages them:
#
#   scripts/take-update.sh FROM
#
# The job that may commit runs this and builds nothing itself. The files come
# from one that did, so only a new version and new checksums are let through,
# and only for packages that are here already.
set -euo pipefail
from=$(realpath "$1")
cd "$(dirname "$0")/.."

for pkgbuild in applecat*/PKGBUILD; do
    folder=${pkgbuild%/*}
    [ -e "$from/$folder" ] || continue
    for name in PKGBUILD .SRCINFO; do
        if [ -L "$from/$folder" ] || [ -L "$from/$folder/$name" ] || [ ! -f "$from/$folder/$name" ]; then
            echo "take-update: $folder/$name isn't a file." >&2
            exit 1
        fi
        cat "$from/$folder/$name" >"$folder/$name"
    done
    git add "$folder/PKGBUILD" "$folder/.SRCINFO"
    # A PKGBUILD is a program, so nothing else in it may change.
    others=$(git diff --cached -U0 -- "$pkgbuild" | sed 1,4d | grep '^[-+]' |
        grep -vE "^[-+](pkgver=[0-9]+[.][0-9]+[.][0-9]+(dev[0-9]+)?|pkgrel=[0-9]+|sha256sums_(x86_64|aarch64)=[(]'[0-9a-f]{64}'( '[0-9a-f]{64}')?[)])\$" || true)
    if [ -n "$others" ]; then
        printf 'take-update: more than the version and the checksums changed in %s:\n%s\n' "$pkgbuild" "$others" >&2
        exit 1
    fi
done
