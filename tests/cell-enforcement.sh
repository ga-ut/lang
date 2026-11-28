#!/bin/sh
set -eu
ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
TEST_TEMP=$(/usr/bin/mktemp -d "${TMPDIR:-/tmp}/gaut-enforcement.XXXXXX")
trap '/usr/bin/find "$TEST_TEMP" -depth -delete' EXIT INT TERM
for ATTACK in write-other read-other write-code output-other output-wrap write-tables write-vectors write-context write-device execute-data execute-supervisor cross-boundary read-byte write-byte; do
    /bin/cp "$ROOT/tests/fixtures/cell-enforcement/$ATTACK.gaut" "$TEST_TEMP/app.gaut"
    "$ROOT/gaut/request.sh" test "$TEST_TEMP/app.gaut" "$TEST_TEMP/attack"
    "$ROOT/gaut/request.sh" test "$ROOT/tests/fixtures/cell-enforcement/own.gaut" "$TEST_TEMP/own"
    /bin/cat "$TEST_TEMP/attack" "$TEST_TEMP/own" > "$TEST_TEMP/stream"
    /bin/dd if=/dev/zero bs=16 count=1 >> "$TEST_TEMP/stream" 2>/dev/null
    ACTUAL=$("$ROOT/os/boot.sh" "$TEST_TEMP/stream")
    EXPECTED='gaut-os: ready
gaut-os: received 1
gaut-os: test failed
gaut-os: ready
gaut-os: received 2
gaut-os: test passed
gaut-os: ready'
    if [ "$ACTUAL" != "$EXPECTED" ]; then
        echo "Cell protection or following execution failed: $ATTACK" >&2
        printf '%s\n' "$ACTUAL" >&2
        exit 1
    fi
done
mkdir "$TEST_TEMP/supervisor"
for UNIT in "$ROOT"/gaut/compiler/*.gaut; do
    /usr/bin/sed '/^fn main()/,$d' "$UNIT" > "$TEST_TEMP/supervisor/$(basename "$UNIT")"
done
cp "$ROOT/tests/fixtures/cell-enforcement/supervisor.gaut" "$TEST_TEMP/supervisor/app.gaut"
"$ROOT/os/build.sh" "${GAUT_OS_IMAGE:-$ROOT/dist/gaut-os.img}" gaut-os "$TEST_TEMP/supervisor" "$TEST_TEMP/supervisor.img" >/dev/null
cp "$ROOT/tests/fixtures/cell-enforcement/write-other.gaut" "$TEST_TEMP/app.gaut"
"$ROOT/gaut/request.sh" gaut-child "$TEST_TEMP/app.gaut" "$TEST_TEMP/attack"
"$ROOT/gaut/request.sh" gaut-child "$ROOT/tests/fixtures/cell-enforcement/own.gaut" "$TEST_TEMP/own"
cat "$TEST_TEMP/attack" "$TEST_TEMP/own" > "$TEST_TEMP/stream"
ACTUAL=$(GAUT_OS_IMAGE="$TEST_TEMP/supervisor.img" "$ROOT/os/boot.sh" "$TEST_TEMP/stream")
if [ "$ACTUAL" != 'cell ownership ok' ]; then
    echo "Target cell preservation or second-slot execution failed: $ACTUAL" >&2
    exit 1
fi
"$ROOT/gaut/request.sh" gaut-child "$ROOT/tests/fixtures/cell-enforcement/exit.gaut" "$TEST_TEMP/exit"
cat "$TEST_TEMP/exit" "$TEST_TEMP/own" > "$TEST_TEMP/stream"
ACTUAL=$("$ROOT/os/boot.sh" "$TEST_TEMP/stream")
if [ "$ACTUAL" != 'gaut-os: ready
gaut-os: received 1' ]; then
    echo "Explicit child shutdown changed: $ACTUAL" >&2
    exit 1
fi
echo 'Cell access protection, following execution and explicit shutdown passed.'
