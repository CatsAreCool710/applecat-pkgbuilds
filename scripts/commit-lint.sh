#!/bin/sh
# Checks the first lines of commit messages: a plain sentence that says what changes for
# someone, such as "Keep the place in a list when it changes".
#
#   scripts/commit-lint.sh --file FILE   one message: the commit-msg hook
#   scripts/commit-lint.sh RANGE         every commit in a range
set -eu

pattern='^[A-Z/].*[^. ]$'
prefix='^[A-Za-z]+(\([^)]*\))?!?: '
longest=72

check() {
    case "$1" in
        "Merge "* | "Revert "* | "fixup! "* | "squash! "* | "amend! "*) return 0 ;;
        # Written by Dependabot, with whole names in it.
        "Bump "* | "build(deps"* | "ci(deps"*) return 0 ;;
    esac
    printf '%s\n' "$1" | grep -Eq "$pattern" && ! printf '%s\n' "$1" | grep -Eq "$prefix" && [ "${#1}" -le "$longest" ]
}

if [ "${1:-}" = --file ]; then
    subject=$(grep -v '^#' "$2" | grep -m 1 . || true)
    check "$subject" || bad="  $subject"
else
    # On its own line, so that a range git doesn't know is an error, not a pass.
    commits=$(git log --no-merges --format='%h %s' "$1")
    bad=$(printf '%s\n' "$commits" | while read -r commit subject; do
        [ -z "$commit" ] || check "$subject" || echo "  $commit $subject"
    done)
fi

if [ -n "${bad:-}" ]; then
    cat >&2 <<END
Not a plain sentence without a full stop, or longer than $longest characters:
$bad
Say what changes for someone, with a capital letter and no "feat:" or "fix:". For example:
  Search the history by date
  Keep the draft when a chat closes
After an empty line, say why, and how it was tried.
END
    exit 1
fi
