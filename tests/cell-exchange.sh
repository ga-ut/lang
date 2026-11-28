#!/bin/sh
set -eu
ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
FIXTURES="$ROOT/tests/fixtures/cell-exchange"
COUNTER="$ROOT/os/examples/counter"
TEMP=$(mktemp -d "${TMPDIR:-/tmp}/gaut-cell-exchange.XXXXXX")
trap 'rm -rf "$TEMP"' EXIT
mkdir "$TEMP/sender"
cp "$FIXTURES/sender.gaut" "$TEMP/sender/app.gaut"
: > "$TEMP/stream"
printf 'gaut-os: ready\n' > "$TEMP/expected"

append_request() {
    "$ROOT/gaut/request.sh" "$1" "$2" "$TEMP/frame"
    cat "$TEMP/frame" >> "$TEMP/stream"
    printf 'gaut-os: test %s\ngaut-os: ready\n' "${3:-passed}" >> "$TEMP/expected"
}

send() {
    cat > "$TEMP/sender/scenario.gaut" <<GAUT
fn target(current) { return $1; }
fn version(current) { return $2; }
fn payload() { return $3; }
fn status() { return $4; }
fn reply_version() { return $5; }
fn reply_value() { return $6; }
GAUT
    append_request cell-request-v2 "$TEMP/sender" "${7:-passed}"
}

send current current 7 2 0 0
append_request cell-owner-v2 "$COUNTER/owner.gaut"
send current current 7 1 2 7
# Replay the accepted request, then send a different payload at the stale version.
send current 1 7 2 0 0
send current 1 31 2 0 0
send current current 5 1 3 12
append_request cell-owner-v2 "$COUNTER/owner.gaut"
# Same slot and matching initial version, but the target generation has expired.
send 0x101 1 19 2 0 0
send current current 5 1 2 5
# Rejected replacement source leaves the installed owner and its version intact.
"$ROOT/gaut/request.sh" cell-owner-v2 "$ROOT/gaut/examples/invalid.gaut" "$TEMP/frame"
cat "$TEMP/frame" >> "$TEMP/stream"
printf 'gaut: invalid source\ngaut-os: ready\n' >> "$TEMP/expected"
send current current 4 1 3 9
# A failed reply check leaves the accepted owner change committed.
send current current 1 1 4 99 failed
send current current 2 1 5 12
# A handler can change private state before returning failure. Retire that owner.
printf 'fn main() { let called = exchange.state(); let first = eq(load64(called), 0); store64(1, called); return first; }\n' > "$TEMP/failing.gaut"
append_request cell-owner-v2 "$TEMP/failing.gaut"
send current current 1 2 0 0
send current current 1 2 0 0
append_request cell-owner-v2 "$COUNTER/owner.gaut"
send current current 0xffffffffffffffff 1 2 0xffffffffffffffff
# Run both ABI directions. The earlier frames and client sources are still valid.
cat > "$TEMP/legacy.gaut" <<'GAUT'
fn main() {
  memory message 32;
  let failed = 0;
  if eq(load64(message), 0) {
    store64(2, add(message, 24));
  } else {
    failed = bitxor(load64(add(message, 24)), 1);
  }
  return failed;
}
GAUT
append_request cell-request "$TEMP/legacy.gaut"
printf 'fn main() { memory message 32; store64(57, add(message, 24)); return 0; }\n' > "$TEMP/legacy.gaut"
append_request cell-owner "$TEMP/legacy.gaut"
send current current 1 1 2 57

# Ordinary memory can occupy the entire remaining region, independent of source order.
cat > "$TEMP/sender/a.gaut" <<'GAUT'
fn probe() {
  memory scratch 917456;
  store64(7, scratch);
  store64(0, add(scratch, 8));
  store64(0, add(scratch, 32));
  store64(5, add(scratch, 917448));
  return sub(add(load64(scratch), load64(add(scratch, 917448))), 12);
}
GAUT
sed 's/return failed;/return bitor(failed, a.probe());/' "$FIXTURES/sender.gaut" > "$TEMP/sender/app.gaut"
send current current 1 1 3 57
sed 's/memory scratch 917456;/memory scratch 917457;/' "$TEMP/sender/a.gaut" > "$TEMP/larger"
mv "$TEMP/larger" "$TEMP/sender/a.gaut"
"$ROOT/gaut/request.sh" cell-request-v2 "$TEMP/sender" "$TEMP/frame"
cat "$TEMP/frame" >> "$TEMP/stream"
printf 'gaut: invalid source\ngaut-os: ready\n' >> "$TEMP/expected"
rm "$TEMP/sender/a.gaut"
cp "$FIXTURES/sender.gaut" "$TEMP/sender/app.gaut"
send current current 1 1 4 57
# Run the public counter example twice against one fresh owner.
append_request cell-owner-v2 "$COUNTER/owner.gaut"
"$ROOT/gaut/request.sh" cell-request-v2 "$COUNTER/increment.gaut" "$TEMP/increment"
cat "$TEMP/increment" "$TEMP/increment" >> "$TEMP/stream"
for total in 0x0000000000000001 0x0000000000000002; do
    printf '%s\ngaut-os: test passed\ngaut-os: ready\n' "$total" >> "$TEMP/expected"
done
dd if=/dev/zero bs=16 count=1 >> "$TEMP/stream" 2>/dev/null
"$ROOT/os/boot.sh" "$TEMP/stream" > "$TEMP/actual"
diff -u "$TEMP/expected" "$TEMP/actual"
echo 'Two-cell request, response, replay, stale version and replaced owner passed.'
