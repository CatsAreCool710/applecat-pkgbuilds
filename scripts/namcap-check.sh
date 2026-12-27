#!/bin/bash
# Keep both output streams, including diagnostics on a successful exit.
set -euo pipefail
status=0
output=$(namcap "$1" 2>&1) || status=$?
if [ -n "$output" ]; then printf '%s\n' "$output" >&2; fi
if [ "$status" -ne 0 ]; then
    echo "namcap failed for $1 (exit $status)." >&2
    exit "$status"
fi
if [[ "$output" == *' E: '* ]]; then
    echo "namcap reported errors in $1." >&2
    exit 1
fi
