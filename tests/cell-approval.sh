#!/bin/sh
set -eu
ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
TEMP=$(mktemp -d "${TMPDIR:-/tmp}/gaut-approval-test.XXXXXX")
trap 'rm -rf "$TEMP"' EXIT
mkdir "$TEMP/client"
cp "$ROOT/tests/fixtures/cell-exchange/sender.gaut" "$TEMP/client/app.gaut"
: > "$TEMP/stream"
printf 'gaut-os: ready\n' > "$TEMP/expected"
owner="$ROOT/os/examples/counter/owner.gaut"
policy="$ROOT/os/examples/counter/limit.gaut"

frame() {
    "$ROOT/gaut/request.sh" "$1" "$2" "$TEMP/frame"
    cat "$TEMP/frame" >> "$TEMP/stream"
    printf '%s\ngaut-os: ready\n' "${3:-gaut-os: test passed}" >> "$TEMP/expected"
}

# The Gaut client checks its actual receipt in the guest.
send() {
    cat > "$TEMP/client/scenario.gaut" <<GAUT
fn target(current) { return $2; }
fn version(current) { return $3; }
fn payload() { return $4; }
fn status() { return $5; }
fn reply_version() { return $6; }
fn reply_value() { return $7; }
GAUT
    frame "$1" "$TEMP/client"
}

frame cell-owner-v2 "$owner"
send cell-propose current current 7 2 0 0
send cell-apply current current 7 2 0 0
frame cell-approver "$policy"
send cell-propose current current 7 3 1 7
send cell-apply current 1 7 1 2 7
send cell-apply current 1 7 2 0 0
send cell-propose current current 11 2 0 0
send cell-request-v2 current current 11 2 0 0
send cell-propose current current 5 3 2 5
send cell-apply current 2 4 2 0 0
send cell-apply current 2 5 1 3 12
# The old wire format also goes through the installed policy.
cat > "$TEMP/legacy.gaut" <<'GAUT'
fn main() {
  memory message 32;
  let failed = 0;
  if eq(load64(message), 0) { store64(11, add(message, 24)); }
  else { failed = bitxor(load64(message), 2); }
  return failed;
}
GAUT
frame cell-request "$TEMP/legacy.gaut"
send cell-propose current current 6 3 3 6
send cell-request-v2 current current 2 1 4 14
send cell-apply current 3 6 2 0 0
send cell-apply current current 6 2 0 0
frame cell-owner-v2 "$owner"
send cell-propose current 1 9 3 1 9
frame cell-owner-v2 "$owner"
# The old and new owners both start at version 1.
send cell-apply 0x201 1 9 2 0 0
send cell-apply current 1 9 2 0 0
send cell-propose current 1 8 3 1 8
frame cell-approver "$policy"
send cell-apply current 1 8 2 0 0
send cell-propose current 1 0 3 1 0
frame cell-approver "$ROOT/gaut/examples/invalid.gaut" 'gaut: invalid source'
send cell-apply current 1 0 1 2 0
# The policy has its own private state. A denial leaves it and the owner live.
cat > "$TEMP/stateful.gaut" <<'GAUT'
fn main() {
  let count = add(load64(exchange.state()), 1);
  store64(count, exchange.state());
  return bitand(count, 1);
}
GAUT
frame cell-approver "$TEMP/stateful.gaut"
send cell-request-v2 current current 6 1 3 6
send cell-request-v2 current current 6 2 0 0
send cell-request-v2 current current 6 1 4 12
# An invalid decision retires the approver. Requests stay gated until replacement.
printf 'fn main() { return 2; }\n' > "$TEMP/invalid_decision.gaut"
frame cell-approver "$TEMP/invalid_decision.gaut"
send cell-request-v2 current current 1 2 0 0
send cell-request-v2 current current 1 2 0 0
frame cell-approver "$policy"
send cell-request-v2 current current 1 1 5 13
# The approval conveys a decision. Edits to the policy's copy cannot replace the proposal.
printf 'fn main() { drop exchange.request(0, 99, 77); return 1; }\n' > "$TEMP/edit.gaut"
frame cell-approver "$TEMP/edit.gaut"
send cell-propose current 5 2 3 5 2
send cell-apply current 5 77 2 0 0
send cell-apply current 5 2 1 6 15
dd if=/dev/zero bs=16 count=1 >> "$TEMP/stream" 2>/dev/null
"$ROOT/os/boot.sh" "$TEMP/stream" > "$TEMP/actual"
diff -u "$TEMP/expected" "$TEMP/actual"
echo 'Three-cell approval, denial, replacement, value binding and single application passed.'
