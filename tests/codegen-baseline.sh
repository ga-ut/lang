#!/bin/sh
set -eu

ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
. "$ROOT/gaut/framing.sh"
COMPILER=${GAUT_OS_IMAGE:-"$ROOT/dist/gaut-os.img"}

FIXTURES="$ROOT/tests/fixtures/codegen-baseline"
EXPECTED="$FIXTURES/EXPECTED.tsv"
TEMP=$(mktemp -d "${TMPDIR:-/tmp}/gaut-codegen-baseline.XXXXXX")
trap 'rm -rf "$TEMP"' EXIT
trap 'exit 1' HUP INT TERM
"$ROOT/os/build.sh" "$COMPILER" gaut-os "$ROOT/tests/support/codegen_metrics.gaut" "$TEMP/metrics.img" >/dev/null

measure() {
    "$ROOT/os/build.sh" "$COMPILER" linux "$FIXTURES/$2.gaut" "$TEMP/program.elf" >/dev/null
    write_frame "$1" "$TEMP/program.elf" > "$TEMP/input"
    GAUT_WORKSPACE_FLASH= GAUT_OS_IMAGE="$TEMP/metrics.img" "$ROOT/os/boot.sh" "$TEMP/input"
}

if [ "${1:-}" = --check-stack-traffic ]; then
    measure 2 binary > "$TEMP/traffic"
    if ! IFS="$(printf '\t')" read -r REDUCED PUSHES POPS < "$TEMP/traffic" || [ "$REDUCED" != 1 ]; then
        echo "Direct expression lowering did not reduce binary evaluation-stack traffic." >&2
        echo "pushes=${PUSHES:-?} pops=${POPS:-?}; previous baseline was pushes=43 pops=46" >&2
        exit 1
    fi
    exit 0
fi

ACTUAL="$TEMP/actual.tsv"
{
    printf 'program\timage_bytes\tused_bytes\tinstructions\tevaluation_pushes\tevaluation_pops\n'
    for program in constant binary call memory; do
        printf '%s\t' "$program"
        measure 1 "$program"
    done
} > "$ACTUAL"

if ! /usr/bin/cmp -s "$EXPECTED" "$ACTUAL"; then
    echo "Gaut code-generation baseline changed." >&2
    /usr/bin/diff -u "$EXPECTED" "$ACTUAL" >&2 || true
    exit 1
fi

echo "Gaut code-generation size and evaluation-stack baseline passed."
