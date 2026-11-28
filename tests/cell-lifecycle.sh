#!/bin/sh
set -eu

ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
COMPILER=${GAUT_OS_IMAGE:-"$ROOT/dist/gaut-os.img"}

if ! command -v qemu-system-aarch64 >/dev/null 2>&1; then
    echo "qemu-system-aarch64 is required for cell-lifecycle verification." >&2
    exit 2
fi

TEST_TEMP=$(/usr/bin/mktemp -d "${TMPDIR:-/tmp}/gaut-cell-lifecycle.XXXXXX")
cleanup() {
    /bin/rm -rf "$TEST_TEMP"
}
trap cleanup EXIT INT TERM

IMAGE="$TEST_TEMP/cell-lifecycle.img"
"$ROOT/os/build.sh" \
    "$COMPILER" \
    gaut-os \
    "$ROOT/tests/fixtures/cell-lifecycle" \
    "$IMAGE" >/dev/null

ACTUAL=$(qemu-system-aarch64 \
    -machine virt,virtualization=off \
    -cpu cortex-a53 \
    -m 128M \
    -display none \
    -monitor none \
    -serial stdio \
    -nic none \
    -no-reboot \
    -kernel "$IMAGE" \
    </dev/null)

if [ "$ACTUAL" != 'cell lifecycle ok' ]; then
    echo "Fixed-slot cell lifecycle returned an unexpected result." >&2
    /usr/bin/printf '%s\n' "$ACTUAL" >&2
    exit 1
fi

STREAM="$TEST_TEMP/serial.stream"
: > "$STREAM"
for SOURCE in \
    "$ROOT/tests/fixtures/native-test/success.gaut" \
    "$ROOT/tests/fixtures/native-test/failure.gaut" \
    "$ROOT/tests/fixtures/native-test/success.gaut"; do
    REQUEST="$TEST_TEMP/$(/usr/bin/basename "$SOURCE").request.$(/usr/bin/wc -c < "$STREAM" | /usr/bin/tr -d ' ')"
    "$ROOT/gaut/request.sh" test "$SOURCE" "$REQUEST"
    /bin/cat "$REQUEST" >> "$STREAM"
done
/bin/dd if=/dev/zero bs=16 count=1 >> "$STREAM" 2>/dev/null

ACTUAL=$(GAUT_OS_IMAGE="$COMPILER" "$ROOT/os/boot.sh" "$STREAM")
EXPECTED='gaut-os: ready
gaut-os: received 1
gaut-os: test passed
gaut-os: ready
gaut-os: received 2
gaut-os: test failed
gaut-os: ready
gaut-os: received 3
gaut-os: test passed
gaut-os: ready'

if [ "$ACTUAL" != "$EXPECTED" ]; then
    echo "Resident child execution did not preserve the cell lifecycle." >&2
    /usr/bin/printf '%s\n' "$ACTUAL" >&2
    exit 1
fi

echo "Fixed-slot cell install, run, remove, reuse, generation wrap, and stale-handle rejection passed."
