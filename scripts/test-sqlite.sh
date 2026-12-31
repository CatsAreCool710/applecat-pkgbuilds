#!/bin/bash
# Check the package dependencies and try each kind of archive without installing it.
set -euo pipefail
cd "$(dirname "$0")/.."

failed=0
for folder in applecat{,-cli,-both}{,-git,-bin,-dev-bin}; do
    info="$folder/.SRCINFO"
    count=1
    # Each folder makes several packages, so what one of them needs is there for building too.
    build=1
    if [[ "$folder" == *-bin ]]; then
        count=0
        build=0
    elif [[ "$folder" == applecat-both* ]]; then
        count=2
    fi
    if ! awk -v count="$count" -v build="$build" '
        $1 == "depends" && $3 == "sqlite" { requires++ }
        $1 == "makedepends" && $3 == "sqlite" { needs++ }
        END { exit !(requires+0 == count && needs+0 == build) }
    ' "$info"; then
        echo "$info has the wrong SQLite dependencies." >&2
        failed=1
    fi

    for contents in system bundled; do
        files=usr/lib/applecat/AppleCat.dll
        if [ "$contents" = bundled ]; then
            files+=$'\nusr/lib/applecat/runtimes/linux-x64/native/libe_sqlite3.so'
        fi
        got=fail
        if bash scripts/sqlite-check.sh "$folder" <<<"$files" >/dev/null 2>&1; then
            got=pass
        fi
        expected=fail
        if [[ "$folder" == *-bin && "$contents" == bundled || "$folder" != *-bin && "$contents" == system ]]; then
            expected=pass
        fi
        if [ "$got" != "$expected" ]; then
            echo "$folder with $contents SQLite got $got, expected $expected." >&2
            failed=1
        fi
    done
done
exit "$failed"
