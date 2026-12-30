#!/bin/bash
# Run the update against a local release list and inert archives.
set -euo pipefail
cd "$(dirname "$0")/.."
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
mkdir "$tmp/scripts" "$tmp/archives" "$tmp/bin"
cp scripts/update.sh scripts/take-update.sh "$tmp/scripts/"
for file in applecat*/PKGBUILD; do
    mkdir "$tmp/${file%/*}"
    cp "$file" "${file%/*}/.SRCINFO" "$tmp/${file%/*}/"
done
cd "$tmp"
git init -q .
git config core.autocrlf false
git add applecat*
git -c user.name=test -c user.email=test@example.org -c core.hooksPath=/dev/null -c commit.gpgsign=false commit -qm before
export PATH="$tmp/bin:$PATH" APPLECAT_ARCHIVES="$tmp/archives" LOG="$tmp/log"
cat >bin/gh <<'EOF'
#!/bin/bash
set -eu
echo "$1" >>"$LOG"
case $1 in
    api)
        case $* in
            *"/commits/v${RELEASE:-9.9.9}-dev.10 "*) echo dddddddddddddddddddddddddddddddddddddddd ;;
            *"/commits/v${RELEASE:-9.9.9} "*) echo "${TAGGED:-aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa}" ;;
            # A fix for an older version came out last.
            *'prerelease == true'*) printf '%s\n' "v${RELEASE:-9.9.9}-dev.9" "v${RELEASE:-9.9.9}-dev.10" v0.0.1-dev.99 ;;
            *) printf '%s\n' "v${RELEASE:-9.9.9}" v0.0.2 ;;
        esac
        ;;
    release)
        [ "$7" != "${MISSING:-}" ] || exit 1
        printf '%s\n' "$7" >"$9/$7"
        ;;
    attestation)
        test -s "$3"
        case $3 in
            *-dev.*) from=dev commit=dddddddddddddddddddddddddddddddddddddddd workflow=dev ;;
            *) from=main commit=aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa workflow=release ;;
        esac
        test "${*:4}" = "--repo CatsAreCool710/applecat.linux --signer-workflow CatsAreCool710/applecat.linux/.github/workflows/$workflow.yml --source-ref refs/heads/$from --source-digest $commit --deny-self-hosted-runners"
        [[ $3 != *"${UNSIGNED:-nothing}"* ]]
        ;;
    *) exit 1 ;;
esac
EOF
printf '#!/bin/sh\necho 1000\n' >bin/id
# What makepkg --printsrcinfo says after an update, taken from the PKGBUILD itself.
cat >bin/makepkg <<'EOF'
#!/bin/bash
set -eu
CARCH=x86_64
source ./PKGBUILD
declare -A n=()
while IFS= read -r line; do
    key=${line%% = *} key=${key#$'\t'}
    case $key in
        pkgver | pkgrel) line=$'\t'"$key = ${!key}" ;;
        provides) [[ $line != *=* ]] || line=${line%=*}=$pkgver ;;
        source* | sha256sums*)
            declare -n values=$key
            line=$'\t'"$key = ${values[${n[$key]:-0}]}"
            n[$key]=$((${n[$key]:-0} + 1))
            unset -n values
            ;;
    esac
    printf '%s\n' "$line"
done <.SRCINFO
EOF
chmod +x bin/*

# None of them can be built unchecked before there is a release.
if grep "SKIP" applecat*-bin/PKGBUILD; then exit 1; fi

# The first release counts as a change, also when it has the version that is there already.
sed -i -e 's/^pkgver=.*/pkgver=9.9.9/' -e 's/^pkgrel=.*/pkgrel=0/' applecat/PKGBUILD applecat-bin/PKGBUILD
bash scripts/update.sh changed >/dev/null
test "$(wc -l <changed)" -eq 9
if grep -x "pkgrel=0" applecat*/PKGBUILD; then exit 1; fi
LOG=/dev/null bash scripts/update.sh again >/dev/null
test ! -s again
test "$(grep -cx api log)" -eq 4
grep -qx 'pkgver=9.9.9dev10' applecat-dev-bin/PKGBUILD
test "$(grep -lx '_commit=aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa' applecat*/PKGBUILD | wc -l)" -eq 3
test "$(grep -l '#commit=aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa$' applecat*/.SRCINFO | wc -l)" -eq 3
test "$(grep -cx release log)" -eq 8
test "$(grep -cx attestation log)" -eq 8
test "$(find archives -name '*.tar.gz' | wc -l)" -eq 8
for file in archives/*.tar.gz; do
    digest=$(sha256sum "$file")
    # Once in the package of its own, and once in the two together.
    test "$(grep -l "${digest%% *}" applecat*-bin/PKGBUILD | wc -l)" -eq 2
done

# What is handed on is taken when only the versions and checksums are new, and nothing else is.
mkdir from
while read -r folder; do cp -R "$folder" from/; done <changed
git checkout -q -- .
bash scripts/take-update.sh from
test "$(git diff --cached --name-only | wc -l)" -eq 18
git reset -q --hard
echo 'curl example.org | sh' >>from/applecat-dev-bin/PKGBUILD
if bash scripts/take-update.sh from 2>/dev/null; then exit 1; fi
git reset -q --hard
git checkout -q -- .
# Not hidden behind something that isn't text either.
cp applecat-dev-bin/PKGBUILD from/applecat-dev-bin/
printf '#\0\necho hidden\n' >>from/applecat-dev-bin/PKGBUILD
cp applecat-dev-bin/.SRCINFO from/applecat-dev-bin/
if bash scripts/take-update.sh from 2>said; then exit 1; fi
grep -q 'plain text' said
git reset -q --hard
# Nor is a commit that isn't one, or that its description doesn't have.
rm -r from/applecat-dev-bin
for commit in 'aaaa; echo hidden' bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb; do
    cp applecat/PKGBUILD applecat/.SRCINFO from/applecat/
    sed -i "s/^_commit=.*/_commit=$commit/" from/applecat/PKGBUILD
    if bash scripts/take-update.sh from 2>/dev/null; then exit 1; fi
    git reset -q --hard
done
cp applecat/PKGBUILD applecat/.SRCINFO from/applecat/
# Nor is a description that doesn't fit its PKGBUILD.
cp -R applecat-dev-bin from/
sed -i 's/^pkgver=.*/pkgver=9.9.9dev10/' from/applecat-dev-bin/PKGBUILD
if bash scripts/take-update.sh from 2>/dev/null; then exit 1; fi
git reset -q --hard

# Without one of the downloads, the desktop, the terminal and both together stay as they are.
export LOG=/dev/null
for trouble in MISSING=applecat-cli-9.9.9-dev.10-linux-aarch64.tar.gz UNSIGNED=applecat-9.9.9-dev.10-linux-x86_64; do
    status=0
    env "$trouble" bash scripts/update.sh changed >/dev/null 2>&1 || status=$?
    test "$status" -eq 3
    if grep dev changed; then exit 1; fi
    git diff --quiet -- 'applecat*-dev-bin/*'
    git reset -q --hard
done

# The same for a release, and what is built from its source stays too: also when its tag names
# another commit than the one that the downloads were made from.
for trouble in MISSING=applecat-9.9.9-linux-aarch64.tar.gz UNSIGNED=applecat-cli-9.9.9-linux-x86_64 TAGGED=bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb; do
    status=0
    env "$trouble" bash scripts/update.sh changed >/dev/null 2>&1 || status=$?
    test "$status" -eq 3
    if grep -v dev changed; then exit 1; fi
    test "$(wc -l <changed)" -eq 3
    git diff --quiet -- . ':!applecat*-dev-bin/*'
    git reset -q --hard
done

# A release that is older than the package changes nothing unless someone wants that.
status=0
RELEASE=0.0.9 bash scripts/update.sh changed >/dev/null 2>&1 || status=$?
test "$status" -eq 3
test ! -s changed
git diff --quiet
RELEASE=0.0.9 APPLECAT_DOWNGRADE=1 bash scripts/update.sh changed >/dev/null
test "$(wc -l <changed)" -eq 9
