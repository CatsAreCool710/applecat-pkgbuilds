#!/bin/bash
# Read an archive's file list before installing it.
set -euo pipefail
bundled=no
while IFS= read -r file; do
    if [ "${file##*/}" = libe_sqlite3.so ]; then
        bundled=yes
    fi
done
if [[ "$1" == *-bin ]]; then
    if [ "$bundled" = no ]; then
        echo "$1 is missing its copy of SQLite." >&2
        exit 1
    fi
elif [ "$bundled" = yes ]; then
    echo "$1 includes libe_sqlite3.so but should use the system's SQLite." >&2
    exit 1
fi
