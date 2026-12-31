#!/bin/bash
# The folders applecat-both* make the same packages as the folders of each program. This
# compares them: the same version, needs, conflicts, downloads and steps.
set -euo pipefail
cd "$(dirname "$0")/.."

# What a PKGBUILD says about one of its packages.
# shellcheck disable=SC1090,SC1091,SC2034,SC2154
describe() (
    set +u
    CARCH=x86_64 srcdir=/src pkgdir=/pkg
    source "$1/PKGBUILD"
    if declare -F "package_$2" >/dev/null; then
        # Only what it sets counts here, not what it installs.
        eval "$(declare -f "package_$2" | sed '/^ *cd /,$d'; echo '}')"
        install=$(sed -n "/^package_$2()/,/^}/p" "$1/PKGBUILD" | sed -n '/^ *cd /,$p')
        "package_$2"
    else
        install=$(sed -n '/^package()/,/^}/p' "$1/PKGBUILD" | sed -n '/^ *cd /,$p')
    fi
    printf '%s\n' "$pkgver" "$pkgrel" "$pkgdesc" "$url" "${arch[*]}" "${license[*]}" "${options[*]}" \
        "${depends[*]}" "${optdepends[*]}" "${provides[*]}" "${conflicts[*]}" "$install"
    declare -f prepare check pkgver _settings || true
    # The program's own downloads, each with its checksum.
    program=${2%-dev-bin} program=${program%-bin}
    for system in x86_64 aarch64; do
        declare -n files="source_$system" sums="sha256sums_$system"
        for i in "${!files[@]}"; do
            [[ ${files[i]} != *"/$program-$_version-linux-"* ]] || printf '%s %s\n' "${files[i]}" "${sums[i]}"
        done
        unset -n files sums
    done
    [ -z "${source[*]}" ] || printf '%s\n' "${source[@]}"
)

failed=0
for kind in "" -git -bin -dev-bin; do
    for program in applecat applecat-cli; do
        if ! diff <(describe "$program$kind" "$program$kind") <(describe "applecat-both$kind" "$program$kind"); then
            echo "applecat-both$kind makes another $program$kind than the folder $program$kind does." >&2
            failed=1
        fi
    done
    # The command is the same in all of them.
    for program in applecat applecat-cli; do
        if ! diff <(describe "$program$kind" applecat-common) <(describe "applecat-both$kind" applecat-common); then
            echo "applecat-both$kind makes another applecat-common than the folder $program$kind does." >&2
            failed=1
        fi
    done
done
exit "$failed"
