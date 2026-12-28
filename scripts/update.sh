#!/bin/bash
# Moves the packages that follow GitHub releases to the newest ones:
#
#   *-bin       the newest stable release's Linux downloads
#   *-dev-bin   the newest dev pre-release's Linux downloads
#   applecat, applecat-cli, applecat-both
#               the newest stable release's tag, built from source
#
# For a download, it checks GitHub's build attestation (the download was
# made by the project's own CI from its own repository, on GitHub's
# runners, from the branch the channel is published from) before pinning
# its checksum, for both x86_64 and aarch64. It sets pkgver, resets pkgrel
# to 1 and writes .SRCINFO again. A package whose pkgrel is 0 waits for
# its first release, and its checksums are zeros, which nothing has. The
# -git packages need nothing: their version comes from the commit they build.
#
#   scripts/update.sh [CHANGED]
#
# CHANGED, if given, is a file it writes the changed folders to, one per
# line. It exits with 3 when it left a package as it was because a
# release's downloads are missing or not attested, and with 1 on any
# other failure. Needs gh (logged in, or GH_TOKEN), jq and makepkg. Run as root, it
# runs makepkg as BUILD_USER (default: builder).
set -euo pipefail
cd "$(dirname "$0")/.."

repository=${APPLECAT_REPOSITORY:-CatsAreCool710/applecat.linux}
changed=${1:-/dev/null}
: >"$changed"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

# folder  channel  kind  downloads
packages='
applecat               stable  source  -
applecat-bin           stable  bin     applecat
applecat-dev-bin       dev     bin     applecat
applecat-cli           stable  source  -
applecat-cli-bin       stable  bin     applecat-cli
applecat-cli-dev-bin   dev     bin     applecat-cli
applecat-both          stable  source  -
applecat-both-bin      stable  bin     applecat,applecat-cli
applecat-both-dev-bin  dev     bin     applecat,applecat-cli
'

as_builder() {
    if [ "$(id -u)" = 0 ]; then
        sudo -u "${BUILD_USER:-builder}" "$@"
    else
        "$@"
    fi
}

# The newest release's tag in a channel, or nothing if there is none:
# for stable, a release tagged vX.Y.Z; for dev, a pre-release tagged
# vX.Y.Z-dev.N. Drafts are left out. A failed request stops the script.
newest() {
    local channel=$1 pattern prerelease
    if [ "$channel" = stable ]; then
        pattern='^v[0-9]+[.][0-9]+[.][0-9]+$'
        prerelease=false
    else
        pattern='^v[0-9]+[.][0-9]+[.][0-9]+-dev[.][0-9]+$'
        prerelease=true
    fi
    gh api "repos/$repository/releases?per_page=50" --jq "
        [.[] | select(.prerelease == $prerelease and (.draft | not)
                      and (.tag_name | test(\"$pattern\")))]
        | sort_by(.created_at) | last | .tag_name // empty"
}

# A release's version as an Arch pkgver: 0.1.0 stays, 0.1.0-dev.181 is
# 0.1.0dev181, which vercmp sorts before 0.1.0.
pkgver_of() {
    local version=${1#v}
    printf '%s\n' "${version/-dev./dev}"
}

# Downloads one file of a release and checks its build attestation;
# prints its path.
fetch() {
    local tag=$1 channel=$2 asset=$3 branch=main
    [ "$channel" = dev ] && branch=dev
    if [ ! -f "$work/$asset" ]; then
        if ! gh release download "$tag" --repo "$repository" --pattern "$asset" --dir "$work" >&2; then
            echo "update: $tag has no $asset." >&2
            return 1
        fi
        if ! gh attestation verify "$work/$asset" --repo "$repository" \
            --source-ref "refs/heads/$branch" --deny-self-hosted-runners >&2; then
            echo "update: $asset from $tag has no build attestation that checks out." >&2
            rm -f "${work:?}/$asset"
            return 1
        fi
        # Only verified files reach this run's makepkg download directory.
        if [ -n "${APPLECAT_ARCHIVES:-}" ]; then
            as_builder tee "$APPLECAT_ARCHIVES/$asset" <"$work/$asset" >/dev/null || exit 1
        fi
    fi
    printf '%s\n' "$work/$asset"
}

# Resolve each release once so split packages always follow the same tag.
declare -A tags=()
status=0
# Its own descriptor, so nothing in the loop reads the list as input.
while read -r -u 3 folder channel kind downloads; do
    [ -n "$folder" ] || continue
    pkgbuild=$folder/PKGBUILD
    if [[ ! -v tags[$channel] ]]; then
        tags[$channel]=$(newest "$channel") || exit 1
    fi
    tag=${tags[$channel]}
    if [ -z "$tag" ]; then
        echo "$folder: there is no $channel release yet."
        continue
    fi
    version=${tag#v}
    new=$(pkgver_of "$tag")
    old=$(sed -n 's/^pkgver=//p' "$pkgbuild")
    if [ "$new" = "$old" ] && ! grep -qx "pkgrel=0" "$pkgbuild"; then
        echo "$folder: $new is current."
        continue
    fi

    if [ "$kind" = bin ]; then
        declare -A sums=()
        ok=1
        for arch in x86_64 aarch64; do
            sums[$arch]=""
            for name in ${downloads//,/ }; do
                if file=$(fetch "$tag" "$channel" "$name-$version-linux-$arch.tar.gz"); then
                    sums[$arch]+=" '$(sha256sum "$file" | cut -d' ' -f1)'"
                else
                    ok=0
                fi
            done
        done
        if [ "$ok" = 0 ]; then
            echo "$folder: left at $old, since $tag's downloads are not all there and attested." >&2
            status=3
            unset sums
            continue
        fi
        for arch in x86_64 aarch64; do
            sed -i "s/^sha256sums_$arch=.*/sha256sums_$arch=(${sums[$arch]# })/" "$pkgbuild"
        done
        unset sums
    fi

    sed -i -e "s/^pkgver=.*/pkgver=$new/" -e 's/^pkgrel=.*/pkgrel=1/' "$pkgbuild"
    (cd "$folder" && as_builder makepkg --printsrcinfo) >"$work/srcinfo"
    mv "$work/srcinfo" "$folder/.SRCINFO"
    echo "$folder: $old -> $new"
    echo "$folder" >>"$changed"
done 3<<<"$packages"

exit "$status"
