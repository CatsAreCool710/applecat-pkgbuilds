#!/bin/bash
# Run the update against a local release list and inert archives.
set -euo pipefail
cd "$(dirname "$0")/.."
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
mkdir "$tmp/scripts" "$tmp/archives" "$tmp/bin"
cp scripts/update.sh "$tmp/scripts/"
for file in applecat*/PKGBUILD; do
    mkdir "$tmp/${file%/*}"
    cp "$file" "$tmp/$file"
done
cd "$tmp"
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
bash scripts/update.sh changed >/dev/null
test "$(wc -l <changed)" -eq 9
test "$(grep -cx api log)" -eq 2
test "$(grep -cx release log)" -eq 8
test "$(grep -cx attestation log)" -eq 8
test "$(find archives -name '*.tar.gz' | wc -l)" -eq 8
for file in archives/*.tar.gz; do
    digest=$(sha256sum "$file")
    # Once in the package of its own, and once in the two together.
    test "$(grep -l "${digest%% *}" applecat*-bin/PKGBUILD | wc -l)" -eq 2
done
