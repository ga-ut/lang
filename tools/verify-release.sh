#!/bin/sh
set -eu
ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
GAUT_OS_IMAGE="$ROOT/dist/gaut-os.img"
export GAUT_OS_IMAGE
unset GAUT_WORKSPACE_FLASH
TEMP=$(mktemp -d "${TMPDIR:-/tmp}/gaut-release.XXXXXX")
trap 'rm -rf "$TEMP"' EXIT
trap 'exit 1' HUP INT TERM

(cd "$ROOT/dist" && shasum -a 256 -c SHA256SUMS)
"$ROOT/os/build.sh" "$GAUT_OS_IMAGE" gaut-os "$ROOT/gaut/compiler" "$TEMP/compiler.img"
cmp "$TEMP/compiler.img" "$GAUT_OS_IMAGE"
"$ROOT/os/build.sh" "$GAUT_OS_IMAGE" linux "$ROOT/gaut/compiler" "$TEMP/compiler.elf"
cmp "$TEMP/compiler.elf" "$ROOT/dist/gaut.elf"

# Exercise the same source on all three profiles.
source_file="$ROOT/tests/fixtures/native-test/success.gaut"
"$ROOT/os/build.sh" "$GAUT_OS_IMAGE" linux "$source_file" "$TEMP/sample.elf"
"$ROOT/os/build.sh" "$GAUT_OS_IMAGE" gaut-os "$source_file" "$TEMP/sample.img"
: > "$TEMP/empty"
GAUT_OS_IMAGE="$TEMP/sample.img" "$ROOT/os/boot.sh" "$TEMP/empty" > "$TEMP/output"
test ! -s "$TEMP/output"
"$ROOT/gaut/request.sh" test "$source_file" "$TEMP/stream"
dd if=/dev/zero bs=16 count=1 >> "$TEMP/stream" 2>/dev/null
"$ROOT/os/boot.sh" "$TEMP/stream" > "$TEMP/output"
printf 'gaut-os: ready\ngaut-os: received 1\ngaut-os: test passed\ngaut-os: ready\n' > "$TEMP/expected"
diff -u "$TEMP/expected" "$TEMP/output"

"$ROOT/os/run.sh" > "$TEMP/output"
cat > "$TEMP/expected" <<'TRANSCRIPT'
Gaut OS is compiling and running 2 child request(s).
gaut-os: ready
gaut-os: received 1
gaut-os: child 1
gaut-os: ready
gaut-os: received 2
gaut-os: child 2
gaut-os: ready
Gaut OS shut down cleanly.
TRANSCRIPT
diff -u "$TEMP/expected" "$TEMP/output"

passed=0
for script in "$ROOT"/tests/*.sh; do
    "$script"
    passed=$((passed + 1))
done
echo "Release verification passed for $passed test scripts, both retained artifacts and all three profiles."
