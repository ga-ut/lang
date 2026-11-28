#!/bin/sh
set -eu

ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
COMPILER=${GAUT_OS_IMAGE:-"$ROOT/dist/gaut-os.img"}

if ! command -v qemu-system-aarch64 >/dev/null 2>&1; then
    echo "qemu-system-aarch64 is required for staged-emission verification." >&2
    exit 2
fi

TEST_TEMP=$(/usr/bin/mktemp -d "${TMPDIR:-/tmp}/gaut-staged-emission.XXXXXX")
cleanup() {
    /bin/rm -rf "$TEST_TEMP"
}
trap cleanup EXIT INT TERM

CLEAN="$TEST_TEMP/clean"
LARGE_DEAD="$TEST_TEMP/large_dead"
REACHABLE_AT_LIMIT="$TEST_TEMP/reachable_at_limit.gaut"
LARGE_REACHABLE="$TEST_TEMP/large_reachable.gaut"
SUCCESS="$TEST_TEMP/success.gaut"

/bin/mkdir "$CLEAN" "$LARGE_DEAD"
/usr/bin/printf 'fn main() { return 0; }\n' > "$CLEAN/app.gaut"
/usr/bin/printf 'fn main() { return 0; }\n' > "$LARGE_DEAD/app.gaut"
/usr/bin/printf 'fn unused() {\n' > "$LARGE_DEAD/dead.gaut"
/usr/bin/printf 'fn main() {\n' > "$REACHABLE_AT_LIMIT"
/usr/bin/printf 'fn main() {\n' > "$LARGE_REACHABLE"
STATEMENT=0
while [ "$STATEMENT" -lt 5040 ]; do
    /usr/bin/printf 'drop add(add(1,1),1);' >> "$LARGE_DEAD/dead.gaut"
    /usr/bin/printf 'drop add(add(1,1),1);' >> "$LARGE_REACHABLE"
    if [ "$STATEMENT" -lt 5039 ]; then
        /usr/bin/printf 'drop add(add(1,1),1);' >> "$REACHABLE_AT_LIMIT"
    fi
    STATEMENT=$((STATEMENT + 1))
done
/usr/bin/printf 'return 0;\n}\n' >> "$LARGE_DEAD/dead.gaut"
/usr/bin/printf '  return 0;\n}\n' >> "$REACHABLE_AT_LIMIT"
/usr/bin/printf '  return 0;\n}\n' >> "$LARGE_REACHABLE"
/usr/bin/printf 'fn main() { return 0; }\n' > "$SUCCESS"

LARGE_DEAD_BYTES=$(( $(/usr/bin/wc -c < "$LARGE_DEAD/app.gaut") + $(/usr/bin/wc -c < "$LARGE_DEAD/dead.gaut") ))
if [ "$LARGE_DEAD_BYTES" -ne 105890 ]; then
    echo "The staged-emission source-byte fixture changed." >&2
    exit 1
fi
if [ "$(/usr/bin/grep -h '^fn ' "$LARGE_DEAD/"*.gaut | /usr/bin/wc -l | /usr/bin/tr -d ' ')" -ne 2 ]; then
    echo "The staged-emission function-count fixture changed." >&2
    exit 1
fi
if [ "$(/usr/bin/wc -c < "$REACHABLE_AT_LIMIT" | /usr/bin/tr -d ' ')" -ne 105845 ] \
    || [ "$(/usr/bin/wc -c < "$LARGE_REACHABLE" | /usr/bin/tr -d ' ')" -ne 105866 ]; then
    echo "The reachable instruction-work boundary fixture changed." >&2
    exit 1
fi

"$ROOT/os/build.sh" "$COMPILER" linux "$CLEAN" "$TEST_TEMP/clean.elf" >/dev/null
"$ROOT/os/build.sh" "$COMPILER" linux "$LARGE_DEAD" "$TEST_TEMP/large-dead.elf" >/dev/null

if [ "$(/usr/bin/wc -c < "$TEST_TEMP/large-dead.elf" | /usr/bin/tr -d ' ')" -ne 4096 ]; then
    echo "The retained staged-emission image boundary changed." >&2
    exit 1
fi

if ! /usr/bin/cmp -s "$TEST_TEMP/clean.elf" "$TEST_TEMP/large-dead.elf"; then
    echo "A large unreachable function changed the generated image." >&2
    exit 1
fi

STREAM="$TEST_TEMP/serial.stream"
: > "$STREAM"
for SOURCE in "$LARGE_DEAD" "$REACHABLE_AT_LIMIT" "$LARGE_REACHABLE" "$SUCCESS"; do
    REQUEST="$SOURCE.request"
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
gaut-os: test passed
gaut-os: ready
gaut-os: received 3
gaut: invalid source
gaut-os: ready
gaut-os: received 1
gaut-os: test passed
gaut-os: ready'

if [ "$ACTUAL" != "$EXPECTED" ]; then
    echo "Staged-emission capacity or recovery transcript differed." >&2
    /usr/bin/printf '%s\n' "$ACTUAL" >&2
    exit 1
fi

echo "Full validation and reachable-only emission respected the final image bound."
