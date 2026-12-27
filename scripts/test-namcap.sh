#!/bin/bash
# Exercise the same entry point as package installation without installing anything.
set -euo pipefail
cd "$(dirname "$0")/.."
# The child Bash process invokes the exported fixture.
# shellcheck disable=SC2329
namcap() {
    case "$1" in
        good) echo 'recipe W: a warning' ;;
        error) echo 'recipe E: broken' ;;
        stderr) echo 'archive E: broken' >&2 ;;
        failed) echo 'checker stopped' >&2; return 7 ;;
        silent) return 7 ;;
        clean) return 0 ;;
        *) return 99 ;;
    esac
}
export -f namcap
failed=0
for sample in good clean error failed silent stderr; do
    actual=fail
    if bash scripts/namcap-check.sh "$sample" >/dev/null 2>&1; then actual=pass; fi
    case "$sample" in
        good|clean) expected=pass ;;
        *) expected=fail ;;
    esac
    if [ "$actual" != "$expected" ]; then
        echo "namcap $sample got $actual, expected $expected" >&2
        failed=1
    fi
done
exit "$failed"
