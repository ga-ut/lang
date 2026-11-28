#!/bin/sh
set -eu

ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
COMPILER=${GAUT_OS_IMAGE:-"$ROOT/dist/gaut-os.img"}
MODE=gaut-child

if [ "${1:-}" = --shell ]; then
    shift
    MODE=store
elif [ "$#" -eq 0 ]; then
    set -- "$ROOT/os/examples/child1.gaut" "$ROOT/os/examples/child2.gaut"
fi
if [ "$MODE" = gaut-child ] && [ "$#" -gt 9 ]; then
    echo "A bounded Gaut session accepts at most 9 source inputs." >&2
    exit 2
fi

for SOURCE in "$@"; do
    if [ ! -f "$SOURCE" ] && [ ! -d "$SOURCE" ]; then
        echo "Gaut source not found: $SOURCE" >&2
        exit 2
    fi
done
if [ ! -f "$COMPILER" ]; then
    echo "Freestanding Gaut compiler not found: $COMPILER" >&2
    exit 2
fi
if ! command -v qemu-system-aarch64 >/dev/null 2>&1; then
    echo "qemu-system-aarch64 is required to run the isolated machine." >&2
    exit 2
fi

RUN_TEMP=$(/usr/bin/mktemp -d "${TMPDIR:-/tmp}/gaut-run.XXXXXX")
STREAM="$RUN_TEMP/serial.stream"
WRITER=
cleanup() {
    if [ -n "$WRITER" ]; then
        kill "$WRITER" 2>/dev/null || :
        wait "$WRITER" 2>/dev/null || :
    fi
    /bin/rm -rf "$RUN_TEMP"
}
trap cleanup EXIT
trap 'exit 1' HUP INT TERM

: > "$STREAM"
INDEX=1
for SOURCE in "$@"; do
    REQUEST="$RUN_TEMP/request.$INDEX"
    "$ROOT/gaut/request.sh" "$MODE" "$SOURCE" "$REQUEST"
    /bin/cat "$REQUEST" >> "$STREAM"
    INDEX=$((INDEX + 1))
done
if [ "$MODE" = store ]; then
    # Send input lines verbatim. The Gaut shell in the guest owns the commands.
    mkfifo "$RUN_TEMP/terminal"
    if [ -t 0 ]; then
        # QEMU sets serial stdout nonblocking. Reopen the input terminal so
        # its reader has independent file status flags when both share a tty.
        terminal=$(tty)
        exec 3< "$terminal"
    else
        exec 3<&0
    fi
    (
        # Finish an in-flight frame before the parent removes its directory.
        trap 'exit 0' TERM
        cat "$STREAM"
        line=
        while IFS= read -r line <&3 || [ -n "$line" ]; do
            if ! "$ROOT/gaut/request.sh" shell "$line" "$RUN_TEMP/line"; then
                : > "$RUN_TEMP/input-failed"
                break
            fi
            cat "$RUN_TEMP/line"
            line=
        done
        /bin/dd if=/dev/zero bs=16 count=1 2>/dev/null
    ) > "$RUN_TEMP/terminal" &
    WRITER=$!
    GAUT_OS_IMAGE="$COMPILER" "$ROOT/os/boot.sh" - < "$RUN_TEMP/terminal"
    test ! -e "$RUN_TEMP/input-failed"
    exit
fi
/bin/dd if=/dev/zero bs=16 count=1 >> "$STREAM" 2>/dev/null

echo "Gaut OS is compiling and running $# child request(s)."
GAUT_OS_IMAGE="$COMPILER" "$ROOT/os/boot.sh" "$STREAM"
echo "Gaut OS shut down cleanly."
