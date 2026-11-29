# Gaut performance and capacity baseline

Gaut keeps performance policy out of source syntax. Optimizer work must not add
types, keywords, aliases, hidden allocation, or a second lowering for a
canonical primitive. A backend change is accepted only when an ordinary Gaut
program demonstrates the need and the retained compiler still reaches the
Gaut-native fixed point.

## Loop-local register allocation

The AArch64 backend counts scalar reads and assignments in each function's
`while` conditions and bodies. An access contributes its lexical loop depth.
Up to four locals or parameters with positive weights keep their values in
`x25` through `x28` throughout the function. Ties follow declaration order.
On entry and return, each selected register exchanges values with its original
frame word. This preserves callers across nested calls and retains the frame's
contents across a skipped initializer. Other scalars use their usual slots.
Explicit loads, stores and platform calls still execute in source order.

On 2026-11-29 the same Apple M4 running macOS 26.5.2 executed arm64 Mach-O
programs built with baseline `8e02faa` and the loop allocator. Each executable
ran once to warm up, then 12 times per workload, alternating which build ran
first. Every invocation read the same input and wrote the expected eight bytes.
CPU is the median child user plus system time from `wait4`. Wall time includes
startup, input, output and exit.

| Workload | CPU before → after | CPU time saved | Wall before → after | Inner-loop scalar loads/stores | All inner-loop loads/stores |
| --- | ---: | ---: | ---: | ---: | ---: |
| xorshift64, 50 million updates | 935.018 → 625.287 ms | 33.1% | 1124.979 → 757.746 ms | 12 → 0 | 28 → 16 |
| FNV-1a 64, 64 KiB × 512 passes | 255.417 → 223.076 ms | 12.7% | 297.286 → 257.975 ms | 6 → 0 | 17 → 11 |

The inner-loop totals are static instructions from condition through back edge.
The integer loop has 64 instructions in both builds, including 16 evaluation-stack
accesses. The hash loop has 44, including ten evaluation-stack accesses and one
input-byte load. The integer seed was `0x7ad8db373fb1a20d` and the result was
`0x0596f8ed643d42a2`. The hash input had SHA-256
`65503d0b8552601f8eb9ff8ed6c99c69c8d180712ddbb1ecf00d64f1e59b01c4`
and produced `0xe64f545bf9cfaf25`. Both programs accept binary input on stdin
and write a little-endian word on stdout. [Integer source](../tests/benchmarks/integer.gaut) · [Hash source](../tests/benchmarks/hash.gaut)

`./dist/gaut run . test loop-registers` checks nested calls and loops, register
pressure, a skipped loop, scalar slot 255, a generated loop with no scalar-frame
accesses, and ordered reads and writes on the QEMU virt PL011. In a separate
handshake, the host waited for each empty-FIFO poll before supplying one byte.
Both images issued the same four data-register reads and eight writes, produced
`AazaBbyb`, and powered down. Only the number of repeated empty-status polls
varied with host timing. [Regression case](../tests/cases/loop-registers.case) · [UART source](../tests/fixtures/loop-registers/uart.gaut)

## Deterministic code-generation baseline

`tests/cases/codegen-baseline.case` builds four small programs with the selected Gaut OS
compiler. The host sends each emitted ELF file over serial to a standalone
Gaut program. It reports the padded length, the position of the last nonzero
byte, the instruction count after the 120-byte ELF headers, and the two
evaluation-stack counts. The shell compares the rows against `EXPECTED.tsv`.
The direct-expression test uses the same Gaut program to check that pushes
are below 43 and pops are below 46. [Gaut measurement source](../tests/support/codegen_metrics.gaut)

The current Linux profile includes the ordinary `platform`, `cell`, and
`verification` modules in every request. Reachable-only emission removes module
functions not called by the selected `main`, so the rows measure complete final
artifacts without charging unused adapter code.

| program | image bytes | used bytes | instructions | pushes | pops |
| --- | ---: | ---: | ---: | ---: | ---: |
| constant | 4096 | 188 | 17 | 1 | 1 |
| binary | 4096 | 228 | 27 | 2 | 2 |
| call | 4096 | 236 | 29 | 2 | 2 |
| memory | 4096 | 268 | 37 | 4 | 4 |

The persistent workspace gate added two ordinary hosted `platform` stubs to
every Linux-profile image. This deliberately moved each fixture by 88 used
bytes, 22 instructions, two pushes, and two pops. The storage driver itself is
present only in the QEMU adapter. The later unreachable-function gate removes
these and every other function that the selected `main` cannot reach.

Direct expression lowering changed the complete-image baseline as follows:

| program | used bytes removed | instructions removed | pushes removed | pops removed |
| --- | ---: | ---: | ---: | ---: |
| constant | 312 | 78 | 20 | 20 |
| binary | 360 | 90 | 23 | 23 |
| call | 312 | 78 | 20 | 20 |
| memory | 312 | 78 | 20 | 20 |

The emitter defers at most one constant, local load, or computed result. A
consumer can take that value directly from `x0`, moving it to `x1` for the top
binary operand. If another value must be retained, the older value uses the
existing evaluation stack. User calls flush the pending value before the
existing calling convention, and ordered memory and platform effects keep
their source order. No Gaut source syntax or value semantics changed.

These values are characterization results, not performance targets. A backend
optimization should normally reduce one or more values. Any intentional change
updates `tests/fixtures/codegen-baseline/EXPECTED.tsv` only after the generated
programs run correctly and the compiler passes fixed-point verification. Local
slot lifetime reuse and loop-local register allocation are now implemented.
Measured call-site inlining remains a candidate.

The lowercase hexadecimal-literal lexer gate did not change any of the four
generated-program rows above. It increased the retained freestanding compiler
from 73728 to 77824 padded bytes; the hosted compiler remained within its 69632
byte padding boundary. This is compiler parsing cost, not generated-program
runtime cost. Hardware addresses, masks, flags, ELF fields, and AArch64 words
now use hexadecimal notation while quantities and capacity limits remain
decimal.

The local-slot lifetime gate also left all four generated-program rows
unchanged. After calls resolve, the compiler topologically assigns one fixed
range per activation depth, using the largest function at that depth. Final
emission adds that fixed base to each function-relative local slot. Functions at
the same depth cannot reach one another and share that range; every caller and
reachable callee remain disjoint.
This first allocator is deliberately conservative: unrelated functions at
different depths do not yet share a range. A more exact reachability allocator
requires a separate failing program before adding that complexity.
The final AArch64 instructions contain ordinary fixed offsets, so execution adds
no allocator, release, branch, or call overhead. The retained freestanding
compiler remains 77824 padded bytes, while the hosted compiler moved from 69632
to 73728 padded bytes.

The flash-backed source-catalog gate also leaves every generated-program row
unchanged. It preserves the existing one-argument hosted platform stubs, so
ordinary Linux images gain no catalog instructions or stack traffic. Inside the
resident compiler, 327680 bytes previously reserved for ten simultaneous source
payloads became an 8192-byte catalog for up to 64 names. The existing output
region is reused as one 32768-byte record scratch area, so supervisor fixed
memory falls by 319488 bytes without dynamic allocation. Catalog boot scanning
and record checksumming are bounded platform-storage work; child execution gains
no lookup, allocation, or dispatch overhead. The retained freestanding compiler
grew from 77824 to 81920 padded bytes, while the hosted compiler remains within
73728 bytes.

Unreachable-function removal changed every small Linux fixture by the same
platform overhead: 724 used bytes, 181 instructions, 18 pushes, and 21 pops
were removed. All source is still parsed and resolved before removal. The
resolved call graph marks `main` and its transitive callees with a bounded queue;
reachable bodies are copied forward once in source order. Internal relative
branches move with their function, while entry and user-call branches are
patched to the compacted indices. Generated code adds no reachability table,
runtime branch, allocator, or dispatch. The compiler implementation itself adds
one 4096-byte padding page: the retained freestanding image moves from 81920 to
86016 bytes and the hosted compiler from 73728 to 77824 bytes.

`tests/cases/unreachable-functions.case` proves byte-identical Linux images with an
unused function inserted before both forward and backward cross-module calls.
The moved backward callee includes `while` and `if` control flow, both directions
execute under profile 3, and a 256-function reachable chain exercises the queue
boundary. Unresolved calls and call cycles inside unreachable functions still
reject before a following passing request.

Staged emission removes the remaining temporary output cost of unreachable
functions. One parser now performs two bounded passes over the same request.
Complete validation and call-graph construction record each function's
instruction size; those sizes determine reachable layout without reparsing.
The second parser pass writes final bytes. This retains one syntax path and one
lowering implementation while allowing final branch targets and fixed local
bases to be known before bytes are written.

`tests/cases/staged-emission.case` records the deterministic boundary without host
timing:

| fixture | source bytes | functions | statements | result/image bytes |
| --- | ---: | ---: | ---: | ---: |
| clean `main` | 24 | 1 | 0 | 4096 |
| large unreachable, two modules | 105890 | 2 | 5040 unreachable | 4096 |
| reachable at limit | 105845 | 1 | 5039 reachable | 4096 |
| reachable over limit | 105866 | 1 | 5040 reachable | rejected |

The large unreachable image is byte-identical to the clean image. Invalid
unreachable calls and cycles still reject during analysis, and a rejected
reachable overflow still recovers to a following passing request. Generated
program instruction and evaluation-stack rows do not move. The retained
freestanding and hosted compilers remain within 86016-byte and 77824-byte
padding boundaries at this gate.

The cell-lifecycle v0a gate leaves all four generated-program rows unchanged.
The common module performs fixed-record lookup only when `platform.run` installs
or removes a child; child instructions gain no per-load bounds check, allocator,
dispatch, or background work. The QEMU adapter adds one 32-byte static record
and bounded lifecycle calls at child entry and return. This moves the retained
freestanding compiler from 86016 to 90112 padded bytes. The Linux compiler stays
at 77824 bytes because its reachable path does not use the QEMU run adapter.

## Capacity baseline

MMU enforcement adds work at cell installation and return: clearing one 1 MiB
data arena, copying a 256 KiB executable arena, rebuilding five 4 KiB tables,
and switching CPU state. Platform metadata, vectors and an exception stack
reserve 32 KiB at a fixed board address outside compiler memory. Ordinary
child loads/stores gain no inserted software comparisons. Output now crosses
one checked exception per `host.write` call. No wall-clock speedup is claimed;
entry latency and hardware translation costs differ from instruction counts.
The existing Linux instruction/stack baselines and capacity limits are retained.
The freestanding compiler grows from 90112 to 98304 padded bytes and the hosted
compiler from 77824 to 86016 bytes. Both compile the new hardware lowering;
ordinary Linux programs do not gain its execution machinery.

A cell exchange uses a 32-byte record in each participant's arena. A
successful exchange enters the sender twice and the owner once. The retained
OS compiler grows from 98304 to 102400 padded bytes at this gate. The hosted
compiler still occupies 86016 bytes.

In exchange ABI v2 the adapter reserves those 32 bytes plus 16 bytes of
installation-lifetime state per cell. The remaining ordinary fixed memory
accepts 917456 bytes and rejects 917457. The original child profile still
accepts 917504 bytes. Both retained compilers stay within the same padding
sizes after the lifetime and serial-framing changes.

Installing an approval cell adds one EL0 entry to a direct change. Its 256 KiB
code window and 1 MiB private arena use the same layout as the other cells.
The supervisor stores one 32-byte approval record. The retained OS compiler
with approval and the text shell occupies 106496 bytes. The static Linux
compiler occupies 90112 bytes.

The expanded compiler exceeded the old 64-entry forward-call table. The
analysis pass now keeps a source address, a 32-bit name length and 32 bits of
call metadata per pending site. Final layout supplies branch addresses. The
same 2048 bytes now hold 128 pending calls. `tests/cases/unreachable-functions.case`
executes 128 forward calls, rejects a 129th and runs a following valid request.

`tests/cases/capacity-baseline.case` verifies both sides of the current fixed bounds:

- a 131072-byte request is accepted and the next byte is rejected;
- 64 named source units are accepted and 65 are rejected by request framing;
- 256 functions are accepted and 257 are rejected by the Gaut compiler;
- a two-function active call chain can consume 256 locals in each function,
  while one more active slot is rejected;
- three mutually non-overlapping functions can declare 600 total locals and
  reuse a 200-slot range;
- 917504 fixed-memory bytes are accepted and 917505 are rejected; and
- 5039 retained nested-expression statements fit below the 262144-byte rounded
  image boundary, while the 5040th is rejected.

The last boundary is now a final-image limit. Complete validation still visits
unreachable source, but only reachable functions consume the 262144-byte output
workspace. The staged fixture crosses the former temporary boundary with 5040
unreachable statements while retaining a 4096-byte image.

Every guest-side rejection is followed by a valid Gaut test in the same boot.
This proves that a capacity failure does not create a second recovery path or
prevent clean shutdown.

These numbers describe the current compiler tables, request framing, output
buffer, and 1 MiB runtime arena. They are not Gaut grammar or value semantics.
Increasing them requires a platform memory-layout change and the same boundary,
isolation, fixed-point, and boot tests; it does not require new source syntax.

Host-side C output is not a conformance dependency. A later comparative suite
may record C compiler results for engineering decisions, but Gaut's retained
build and pass/fail path must continue to work without C, LLVM, an assembler,
or a linker.
