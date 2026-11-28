#!/bin/sh
set -eu

ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
BOOTSTRAP=${GAUT_OS_IMAGE:-"$ROOT/dist/gaut-os.img"}

if ! command -v qemu-system-aarch64 >/dev/null 2>&1; then
    echo "qemu-system-aarch64 is required for direct-expression verification." >&2
    exit 2
fi

TEST_TEMP=$(/usr/bin/mktemp -d "${TMPDIR:-/tmp}/gaut-direct-expression.XXXXXX")
cleanup() {
    /bin/rm -rf "$TEST_TEMP"
}
trap cleanup EXIT INT TERM

CANDIDATE="$TEST_TEMP/compiler.img"
REQUEST="$TEST_TEMP/direct-expression.request"
STREAM="$TEST_TEMP/direct-expression.stream"

"$ROOT/os/build.sh" "$BOOTSTRAP" gaut-os "$ROOT/gaut/compiler" "$CANDIDATE" >/dev/null
GAUT_OS_IMAGE="$CANDIDATE" "$ROOT/tests/codegen-baseline.sh" --check-stack-traffic

"$ROOT/gaut/request.sh" test "$ROOT/tests/fixtures/direct-expression" "$REQUEST"
/bin/cp "$REQUEST" "$STREAM"
/bin/dd if=/dev/zero bs=16 count=1 >> "$STREAM" 2>/dev/null

ACTUAL=$(GAUT_OS_IMAGE="$CANDIDATE" "$ROOT/os/boot.sh" "$STREAM")
EXPECTED='gaut-os: ready
gaut-os: received 1
gaut-os: test passed
gaut-os: ready'

if [ "$ACTUAL" != "$EXPECTED" ]; then
    echo "The directly lowered expression program changed observable results." >&2
    /usr/bin/printf '%s\n' "$ACTUAL" >&2
    exit 1
fi

echo "Direct expression lowering reduced stack traffic and preserved results."
