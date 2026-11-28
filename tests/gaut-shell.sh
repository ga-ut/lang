#!/bin/sh
set -eu
ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
TEMP=$(mktemp -d "${TMPDIR:-/tmp}/gaut-shell-test.XXXXXX")
trap 'rm -rf "$TEMP"' EXIT

# Names are bounded in bytes. Use the full 64 bytes and check a 65th.
name=abcdefghijklmnopqrstuvwxyzabcdefghijklmnopqrstuvwxyzabcdefghijkl
cp "$ROOT/os/examples/work.gaut" "$TEMP/$name.gaut"
printf '\nhelp\r\nunknown\nrun missing\nrun %sx\nrun %s\ntest\nexit\n' "$name" "$name" |
    "$ROOT/os/run.sh" --shell "$TEMP/$name.gaut" > "$TEMP/output"
cat > "$TEMP/expected" <<TRANSCRIPT
gaut-os: ready
gaut-os: stored $name
gaut-os: ready
gaut-os: ready
run NAME | test | help | exit
gaut-os: ready
gaut-shell: unknown command
gaut-os: ready
gaut-shell: unknown source
gaut-os: ready
gaut-shell: unknown command
gaut-os: ready
gaut-os: child 1
gaut-os: ready
gaut-os: received 1
gaut-os: child 1
gaut-os: test passed
gaut-os: ready
TRANSCRIPT
diff -u "$TEMP/expected" "$TEMP/output"

# A final command without a newline runs before the transport closes the session.
printf 'test\nhelp' | "$ROOT/os/run.sh" --shell > "$TEMP/output"
cat > "$TEMP/expected" <<'TRANSCRIPT'
gaut-os: ready
gaut: invalid source
gaut-os: ready
run NAME | test | help | exit
gaut-os: ready
TRANSCRIPT
diff -u "$TEMP/expected" "$TEMP/output"

# Exit can arrive while the terminal transport is already framing another line.
printf 'exit\nhelp\n' | "$ROOT/os/run.sh" --shell > "$TEMP/output" 2> "$TEMP/errors"
printf 'gaut-os: ready\n' > "$TEMP/expected"
diff -u "$TEMP/expected" "$TEMP/output"
test ! -s "$TEMP/errors"
echo 'Gaut shell help, lookup, execution, native test, error recovery and EOF passed.'
