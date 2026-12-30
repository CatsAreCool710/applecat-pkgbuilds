#!/bin/sh
# Everything the lint CI checks that this system has the tools for:
#
# - secrets anywhere in the history (gitleaks)
# - the scripts, hooks, and PKGBUILDs (shellcheck)
# - the workflows (actionlint)
# - each .SRCINFO matches its PKGBUILD (makepkg --printsrcinfo)
# - the PKGBUILDs (namcap)
# - the packages that come together are the same as those that come alone
#
# A tool that is not installed is skipped with a note, unless
# LINT_REQUIRE=1 (as in CI). The pre-push hook runs this.
set -eu
cd "$(dirname "$0")/.."

bash scripts/test-namcap.sh
bash scripts/test-both.sh
bash scripts/test-sqlite.sh
bash scripts/test-update.sh

missing=0
skip() {
    echo "check: $1 is not installed, so this does not check $2 (CI does)." >&2
    missing=1
}
failed=0
fail() {
    echo "check: $1" >&2
    failed=1
}

if command -v gitleaks >/dev/null 2>&1; then
    gitleaks git . --no-banner --redact --log-level warn || failed=1
else
    skip gitleaks "the history for secrets"
fi

if command -v shellcheck >/dev/null 2>&1; then
    shellcheck scripts/*.sh .githooks/* || failed=1
    # A PKGBUILD's variables are read by makepkg (SC2034), it is given
    # srcdir and pkgdir (SC2154), and a failed cd stops the build (SC2164).
    shellcheck --shell=bash --exclude=SC2034,SC2154,SC2164 ./*/PKGBUILD || failed=1
else
    skip shellcheck "the scripts and PKGBUILDs"
fi

if command -v actionlint >/dev/null 2>&1; then
    actionlint || failed=1
else
    skip actionlint "the workflows"
fi

if command -v makepkg >/dev/null 2>&1; then
    for pkgbuild in ./*/PKGBUILD; do
        folder=$(dirname "$pkgbuild")
        if ! (cd "$folder" && makepkg --printsrcinfo) | cmp -s - "$folder/.SRCINFO"; then
            fail "$folder/.SRCINFO does not match its PKGBUILD: cd $folder && makepkg --printsrcinfo > .SRCINFO"
        fi
    done
else
    skip makepkg "whether each .SRCINFO matches its PKGBUILD"
fi

if command -v namcap >/dev/null 2>&1; then
    for pkgbuild in ./*/PKGBUILD; do
        bash scripts/namcap-check.sh "$pkgbuild" || fail "namcap rejected $pkgbuild."
    done
else
    skip namcap "the PKGBUILDs"
fi

if [ "$missing" = 1 ] && [ "${LINT_REQUIRE:-0}" = 1 ]; then
    fail "LINT_REQUIRE=1 and a tool is missing."
fi
exit "$failed"
