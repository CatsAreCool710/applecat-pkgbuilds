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
    cp "$file" "$tmp/$file"
done
cd "$tmp"
for file in applecat*/PKGBUILD; do echo old >"${file%/*}/.SRCINFO"; done
git init -q .
git add applecat*
git -c user.name=test -c user.email=test@example.org -c core.hooksPath=/dev/null -c commit.gpgsign=false commit -qm before
export PATH="$tmp/bin:$PATH" APPLECAT_ARCHIVES="$tmp/archives" LOG="$tmp/log"
cat >bin/gh <<'EOF'
#!/bin/bash
set -eu
echo "$1" >>"$LOG"
case $1 in
    api) if [[ $* == *'prerelease == true'* ]]; then echo v9.9.9-dev.1; else echo v9.9.9; fi ;;
    release) printf '%s\n' "$7" >"$9/$7" ;;
    attestation) test -s "$3" ;;
    *) exit 1 ;;
esac
EOF
printf '#!/bin/sh\necho 1000\n' >bin/id
printf '#!/bin/sh\necho generated\n' >bin/makepkg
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
test "$(grep -cx api log)" -eq 2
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
