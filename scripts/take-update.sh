#!/bin/bash
# Takes over the PKGBUILD and .SRCINFO files that an update left in a folder,
# and stages them:
#
#   scripts/take-update.sh FROM
#
# The job that may commit runs this and builds nothing itself. The files come
# from one that did, so only a new version, commit and new checksums are let
# through, and only for packages that are here already. The .SRCINFO has to say the
# same as its PKGBUILD, which isn't run for that.
set -euo pipefail
from=$(realpath "$1")
cd "$(dirname "$0")/.."

# What the .SRCINFO of a folder is with the version and the checksums of its
# PKGBUILD in it, going by the one that was here before.
expected() {
    local folder=$1 old new rel was commit line value
    local -A seen=()
    old=$(git show "HEAD:$folder/PKGBUILD" | sed -n 's/^pkgver=//p')
    new=$(sed -n 's/^pkgver=//p' "$folder/PKGBUILD")
    rel=$(sed -n 's/^pkgrel=//p' "$folder/PKGBUILD")
    was=$(git show "HEAD:$folder/PKGBUILD" | sed -n 's/^_commit=//p')
    commit=$(sed -n 's/^_commit=//p' "$folder/PKGBUILD")
    while IFS= read -r line; do
        case $line in
            $'\tpkgver = '*) line=$'\tpkgver = '$new ;;
            $'\tpkgrel = '*) line=$'\tpkgrel = '$rel ;;
            $'\tprovides = '*"=$old") line=${line%="$old"}=$new ;;
            $'\tsource'*"#commit=$was") line=${line%"$was"}$commit ;;
            $'\tsource'*) line=${line//"${old/dev/-dev.}"/"${new/dev/-dev.}"} ;;
            $'\tsha256sums_'*)
                value=${line%% = *}
                value=${value#$'\t'}
                seen[$value]=$((${seen[$value]:-0} + 1))
                line=$'\t'$value' = '$(sed -n "s/^$value=(\(.*\))\$/\1/p" "$folder/PKGBUILD" | tr -d "'" | cut -d' ' -f"${seen[$value]}")
                ;;
        esac
        printf '%s\n' "$line"
    done < <(git show "HEAD:$folder/.SRCINFO")
}

for pkgbuild in applecat*/PKGBUILD; do
    folder=${pkgbuild%/*}
    [ -e "$from/$folder" ] || continue
    for name in PKGBUILD .SRCINFO; do
        if [ -L "$from/$folder" ] || [ -L "$from/$folder/$name" ] || [ ! -f "$from/$folder/$name" ]; then
            echo "take-update: $folder/$name isn't a file." >&2
            exit 1
        fi
        # Plain text is all there is in them. Bash leaves out a NUL, for example, which hides
        # the lines after it from the check below.
        if [ "$(LC_ALL=C tr -d '\t\n -~' <"$from/$folder/$name" | wc -c)" -ne 0 ]; then
            echo "take-update: $folder/$name has something else than plain text in it." >&2
            exit 1
        fi
        cat "$from/$folder/$name" >"$folder/$name"
    done
    git add "$folder/PKGBUILD" "$folder/.SRCINFO"
    # A PKGBUILD is a program, so nothing else in it may change.
    others=$(git diff --cached --text -U0 -- "$pkgbuild" | sed 1,4d | grep -a '^[-+]' |
        grep -avE "^[-+](_commit=[0-9a-f]{40}|pkgver=[0-9]+[.][0-9]+[.][0-9]+(dev[0-9]+)?|pkgrel=[0-9]+|sha256sums_(x86_64|aarch64)=[(]'[0-9a-f]{64}'( '[0-9a-f]{64}')?[)])\$" || true)
    if [ -n "$others" ]; then
        printf 'take-update: more than the version, the commit and the checksums changed in %s:\n%s\n' "$pkgbuild" "$others" >&2
        exit 1
    fi
    if ! expected "$folder" | diff - "$folder/.SRCINFO" >&2; then
        echo "take-update: $folder/.SRCINFO doesn't say the same as its PKGBUILD." >&2
        exit 1
    fi
done
