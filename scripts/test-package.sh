#!/bin/bash
# Builds, checks and installs packages, as the update workflow does before
# it commits a change, in a clean Arch Linux system made for it:
#
#   scripts/test-package.sh FOLDER...
#
# For each folder: makepkg builds the package (installing what it needs),
# namcap checks the PKGBUILD and the package and must report no errors,
# pacman installs it, every program and native library it installs must
# find all its libraries (ldd) and the terminal ones must start (--version), and then
# pacman removes it again, so the next package can conflict with it. For a
# -bin package, the aarch64 downloads are fetched and checked against their
# pinned checksums too; they are not run here.
#
# Run as root, it runs makepkg as BUILD_USER (default: builder), who needs
# sudo for pacman. Needs namcap and desktop-file-utils. Changes the system it runs on: use a
# container.
set -euo pipefail
cd "$(dirname "$0")/.."

as_builder() {
    if [ "$(id -u)" = 0 ]; then
        sudo -u "${BUILD_USER:-builder}" "$@"
    else
        "$@"
    fi
}
as_root() {
    if [ "$(id -u)" = 0 ]; then
        "$@"
    else
        sudo "$@"
    fi
}

work=$(mktemp -d)
chmod 755 "$work"
trap 'rm -rf "$work"' EXIT
sed -e 's/^CARCH=.*/CARCH="aarch64"/' -e 's/^CHOST=.*/CHOST="aarch64-unknown-linux-gnu"/' \
    /etc/makepkg.conf >"$work/aarch64.conf"

for folder in "$@"; do
    folder=${folder%/}
    echo "::group::$folder"
    mapfile -t names < <(sed -n 's/^\tpkgname = //p; s/^pkgname = //p' "$folder/.SRCINFO")

    # Fresh each time: nothing from a build before.
    rm -rf "${folder:?}/src" "${folder:?}/pkg"
    rm -f "$folder"/*.pkg.tar.*
    builder=(makepkg)
    if [[ "$folder" == *-bin && -n "${APPLECAT_ARCHIVES:-}" ]]; then
        builder=(env "SRCDEST=$APPLECAT_ARCHIVES" makepkg)
    fi
    (cd "$folder" && as_builder "${builder[@]}" --syncdeps --noconfirm --cleanbuild)

    bash scripts/namcap-check.sh "$folder/PKGBUILD"
    mapfile -t made < <(cd "$folder" && as_builder makepkg --packagelist)
    packages=()
    for package in "${made[@]}"; do
        [ -f "$package" ] || continue
        packages+=("$package")
        bash scripts/namcap-check.sh "$package"
        # That one has only the command that starts the others.
        [[ "${package##*/}" == applecat-common-* ]] || bsdtar -tf "$package" | bash scripts/sqlite-check.sh "$folder"
    done
    if [ "${#packages[@]}" != "${#names[@]}" ]; then
        echo "test-package: $folder made ${#packages[@]} packages rather than ${#names[@]}." >&2
        exit 1
    fi

    revision=download
    if [ -d "$folder/src/applecat.linux/.git" ]; then
        revision="applecat.linux $(as_builder git -C "$folder/src/applecat.linux" rev-parse --verify HEAD)"
    fi
    programs=""
    as_root pacman -U --noconfirm "${packages[@]}"
    files=$(pacman -Qlq "${names[@]}")
    missing=0
    while read -r file; do
        [ -f "$file" ] || continue
        [ "$(head -c 4 "$file" | tr -d '\0')" = $'\x7fELF' ] || continue
        # .NET finds its own libraries beside each other.
        if LD_LIBRARY_PATH=$(dirname "$file") ldd "$file" 2>/dev/null | grep 'not found'; then
            echo "test-package: $file is missing libraries." >&2
            missing=1
        fi
    done < <(grep '^/usr/\(bin\|lib\)/.' <<<"$files")
    [ "$missing" = 0 ] || exit 1
    for program in applecat applecat-cli; do
        if grep -qx "/usr/bin/$program" <<<"$files"; then
            as_builder "$program" --version
            programs="$programs $program"
        fi
    done
    if grep -q '/applications/' <<<"$files"; then
        desktop-file-validate /usr/share/applications/io.github.applecat.AppleCat.desktop
        grep -qx 'x-scheme-handler/irc=io.github.applecat.AppleCat.desktop;' /usr/share/applications/mimeinfo.cache
        grep -qx 'application/x-applecat-package:\*.applecat' /usr/share/mime/globs
    fi
    as_root pacman -Rns --noconfirm "${names[@]}"

    if grep -q '^source_aarch64=' "$folder/PKGBUILD"; then
        # Only fetches and compares. --force, since applecat-common is the same file for both and is there already.
        (cd "$folder" && as_builder "${builder[@]}" --verifysource --force --config "$work/aarch64.conf")
    fi
    for package in "${packages[@]}"; do
        digest=$(sha256sum "$package")
        summary="$(basename "$package") ($revision), SHA-256 ${digest%% *}. Libraries checked on $(uname -m). Ran:${programs:- none}."
        echo "$summary"
        if [ -n "${GITHUB_STEP_SUMMARY:-}" ]; then
            printf '%s\n' "- $summary" >>"$GITHUB_STEP_SUMMARY"
        fi
    done
    echo "::endgroup::"
done
