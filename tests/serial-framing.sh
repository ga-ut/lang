#!/bin/sh
set -eu
ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
IMAGE=${GAUT_OS_IMAGE:-"$ROOT/dist/gaut-os.img"}
TEMP=$(mktemp -d "${TMPDIR:-/tmp}/gaut-framing.XXXXXX")
guest=
cleanup() {
    if [ -n "$guest" ]; then
        kill "$guest" 2>/dev/null || :
        wait "$guest" 2>/dev/null || :
    fi
    rm -rf "$TEMP"
}
trap cleanup EXIT
trap 'exit 1' HUP INT TERM
mkfifo "$TEMP/input"

boot() {
    qemu-system-aarch64 -machine virt,virtualization=off -cpu cortex-a53 -m 128M \
        -display none -monitor none -serial stdio -nic none -no-reboot \
        -kernel "$1" < "$TEMP/input" > "$TEMP/actual" &
    guest=$!
    exec 3>"$TEMP/input"
}

finish() {
    exec 3>&-
    polls=0
    while kill -0 "$guest" 2>/dev/null; do
        if [ "$polls" -ge 200 ]; then
            echo 'The guest did not shut down.' >&2
            exit 1
        fi
        sleep 0.05
        polls=$((polls + 1))
    done
    wait "$guest"
    guest=
    diff -u "$TEMP/expected" "$TEMP/actual"
}

cpu_seconds() {
    ps -p "$guest" -o time= | awk -F: '{ t=0; for(i=1;i<=NF;i++) t=t*60+$i; print t } END { if (!NR) exit 1 }'
}

"$ROOT/gaut/request.sh" test "$ROOT/tests/fixtures/native-test/success.gaut" "$TEMP/good"
"$ROOT/gaut/request.sh" store "$ROOT/tests/fixtures/native-test/success.gaut" "$TEMP/store"
"$ROOT/gaut/request.sh" workspace-test - "$TEMP/workspace"
dd if=/dev/zero of="$TEMP/end" bs=16 count=1 2>/dev/null

boot "$IMAGE"
polls=0
until grep -q '^gaut-os: ready$' "$TEMP/actual"; do
    [ "$polls" -lt 200 ] && kill -0 "$guest" || exit 1
    sleep 0.05
    polls=$((polls + 1))
done
sleep 0.2
before=$(cpu_seconds)
sleep 2
after=$(cpu_seconds)
awk -v a="$before" -v b="$after" 'BEGIN { exit !(b >= a && b-a <= 0.1) }' || {
    echo "Waiting QEMU used more than 0.1 CPU seconds in two seconds ($before -> $after)." >&2
    exit 1
}
# Non-terminating empty frame, then seven payload bytes, then normal frames.
printf '\003\000\000\000\000\000\000\000\000\000\000\000\000\000\000\000' >&3
printf '\003\000\000\000\000\000\000\000\007\000\000\000\000\000\000\0001234567' >&3
cat "$TEMP/store" "$TEMP/workspace" >&3
# A workspace command takes exactly eight payload bytes. A ninth must be rejected.
printf '\003\000\000\000\000\000\000\000\011\000\000\000\000\000\000\000\006\000\000\000\000\000\000\000X' >&3
cat "$TEMP/good" "$TEMP/end" >&3
cat > "$TEMP/expected" <<'TRANSCRIPT'
gaut-os: ready
gaut: invalid frame
gaut-os: ready
gaut: invalid frame
gaut-os: ready
gaut-os: stored success
gaut-os: ready
gaut-os: received 1
gaut-os: test passed
gaut-os: ready
gaut: invalid source
gaut-os: ready
gaut-os: received 1
gaut-os: test passed
gaut-os: ready
TRANSCRIPT
finish

printf 'gaut-os: ready\ngaut: invalid frame\n' > "$TEMP/expected"
for length in '\361\377\001\000\000\000\000\000' '\377\377\377\377\377\377\377\377'; do
    boot "$IMAGE"
    printf '\003\000\000\000\000\000\000\000%b' "$length" >&3
    finish
done

# A caller with less room than the header receives an error before any read or write.
cat > "$TEMP/short.gaut" <<'GAUT'
fn main() {
  memory bytes 24;
  store64(71, bytes);
  store64(73, add(bytes, 8));
  let count = host.read(0, bytes, 15);
  if bitand(eq(count, 0xffffffffffffffff), bitand(eq(load64(bytes), 71), eq(load64(add(bytes, 8)), 73))) {
    store8(91, add(bytes, 18));
    count = host.read(0, add(bytes, 1), 17);
    if bitand(eq(count, 17), bitand(eq(load8(bytes), 71), eq(load8(add(bytes, 18)), 91))) {
      if bitand(eq(load8(add(bytes, 1)), 3), eq(load8(add(bytes, 17)), 42)) {
        store32(0x0a6b6f, bytes);
        drop host.write(1, bytes, 3);
      }
    }
  }
  return 0;
}
GAUT
"$ROOT/os/build.sh" "$IMAGE" gaut-os "$TEMP/short.gaut" "$TEMP/short.img" >/dev/null
printf 'ok\n' > "$TEMP/expected"
boot "$TEMP/short.img"
printf '\003\000\000\000\000\000\000\000\001\000\000\000\000\000\000\000\052' >&3
finish
echo "Serial frame bounds, recovery, shutdown and delayed wake passed (idle CPU $before -> $after seconds)."
