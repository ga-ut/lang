# Gaut roadmap

All five milestones for the local settings service have passed on the selected
single-core AArch64 QEMU machine. Two installed releases read the same approved
setting after upgrade and rollback. The preceding release also recovered a
new value committed by its successor.
[Deployment and operating limits](SETTINGS-RELEASE.md) · [Production milestones](#route-to-a-first-production-deployment)

## Product development on Gaut 0.6

The [0.6 language](GAUT-SPEC.md), [primitives](PRIMITIVES.gaut) and
[platform effects](EFFECTS.gaut) are frozen at v0.6.0. Build products with
ordinary Gaut source units and explicit platform adapters. Keep compiler
fixes compatible with this baseline. Record a concrete application or
kernel limitation and a reproducer before proposing a future revision.

Use shipped applications to evaluate compatibility, recovery, resource
use and performance on their actual targets before deciding on 1.0.

## Gaut 0.6 module constants

The host tools and compiler needed to name byte data and word values
without generated address functions or hand-packed diagnostic words.
[Module constants](GAUT-SPEC.md#62-module-constants) keep the single
runtime word and the existing primitive and effect sets. The same frontend
serves native, resident and Playground builds. The repository now keeps
inventories, application strings, import declarations, regression baselines
and the accelerator session in Gaut source. State offsets and virtio register
offsets have names in Gaut. Native and browser frontends use the same
state layout. Decimal conversion is ordinary Gaut in `span.gaut`, with
caller-owned buffers. The [incremental cache](HOST-TOOLS.md#incremental-builds)
now keeps other modules eligible for reuse when a declaring module changes
but its constants stay identical. Measure real value edits before considering
per-user dependency tracking.

## Gaut 0.6 validation and diagnostics

[Checked decimal input and aligned spans](HOST-TOOLS.md#checked-inputs-in-ordinary-gaut)
are ordinary functions. Cache replay now checks the placement of each
unit's tables. The native project reader identifies duplicate selected
names. Call diagnostics distinguish an absent source unit from a missing
function in a selected unit. Source selection stays explicit. The language,
primitive inventory, effect inventory and cache format are unchanged.

## Application trial with draft 0.5

The trial started at `858b8fd` and held the [language](GAUT-SPEC.md),
[primitives](PRIMITIVES.gaut), [effects](EFFECTS.gaut) and four build
profiles fixed to identify concrete limitations in applications.

The first trial is [Gaut Disk](../tools/disk/README.md) on Apple Silicon.
Directory traversal, file-name search, hard-link accounting and ranked
results fit this baseline. The Darwin adapter assembles packed 64-bit
fields from aligned 32-bit reads. The scanner holds its own directory
stack. Neither required a new primitive. The [first comparison](PERFORMANCE.md#gaut-disk-on-apple-silicon)
measures one scan per process. [Parallel scans](PERFORMANCE.md#parallel-gaut-disk)
now use existing platform effects to detect active CPUs, split a set of
sibling directories and merge partial results in traversal order. The
first version splits only once, so one large subtree can dominate.
Disk and a numeric sum share an [explicit range runner](../gaut/native/RANGES.md).
Each project binds its own work and merge functions. This keeps the
decision to split in application code and the process lifecycle in one
module. Both applications fit draft 0.5.

The [window trial](../gaut/examples/window/README.md) required an Apple
framework call. Darwin kernel requests alone cannot call an AppKit method.
The native compiler now accepts an optional [macOS import table](HOST-TOOLS.md#macos-function-imports)
and emits fixed-signature arm64 calls. A Gaut adapter opens one AppKit window
and dispatches events on the main thread. AppKit handles controls and text.
The next GUI test is presenting a Gaut pixel buffer in a view and mapping a
click back to an item. Native callbacks into Gaut remain outside this trial.

Next, measure repeated queries on one
unchanged tree and check freshness after file changes before making a
decision about indexing.

## Current verified boundary

- readable Gaut compiler directly emits AArch64 Linux ELF, QEMU raw images and macOS Mach-O
- one runtime `word` type and one lowering per canonical primitive
- hosted compiler rebuilds itself to a byte-identical fixed point
- freestanding compiler boots without Linux in a networkless AArch64 machine
- output platform is selected by an external build profile, never source syntax
- profile `2` keeps one resident compiler alive across profile `3` child calls
- compiler and child own separate 1 MiB runtime arenas
- two large-fixed-memory children compile, run, return, and leave the compiler
  ready in one boot
- the resident compiler receives exact unpadded requests through PL011 serial
- one bounded session accepts consecutive child requests without rebooting
- PL011/GIC wake events and `WFI` let the resident compiler wait for delayed
  input without consuming a host CPU core
- a complete invalid Gaut source emits the canonical diagnostic and restarts
  the resident compiler without rebooting the machine
- a valid request following that rejection compiles, runs, and returns to ready
- completion requests PSCI machine shutdown; the emulator must not survive the
  verified transcript
- one request may contain named source units; filesystem paths become dotted
  module names only in the host adapter
- qualified cross-module calls link without `module` or `import` syntax
- Module v0 is byte-identical across three self-hosted compiler generations
  and runs as a returnable Gaut OS child
- the maintained resident compiler selects its units and the shared range
  predicate through the [compiler project](../gaut/gaut.project)
- Gaut OS rebuilds those units through a byte-identical fixed point in QEMU
  without a Linux guest
- external command IDs store and run one named source without adding keywords
- a 64-entry bounded RAM catalog keeps source payloads in platform storage;
  deterministic replacement and compile-rejection recovery do not require
  resident payload slots
- profiles `1` and `2` supply `platform` as ordinary Gaut source instead of
  compiler-reserved `platform.run` or `platform.ready` effects
- the QEMU adapter implements its ready message with Gaut memory operations
  and wraps the single lower `call_image(address)` control transfer
- a profile `3` program can define its own `platform.run()` and resolve it as a
  normal module call
- `call_image` carries the child's returned `main()` word back to the resident
  Gaut caller
- external command `4` uses the ordinary source compiler and child execution
  path without adding `test` or `assert` syntax
- Gaut OS judges the returned `main()` word itself: zero passes and every
  nonzero word fails
- one boot distinguishes pass, fail, and pass again with deterministic result
  records while the host only transports and observes the stream
- command `5` retains one generated profile `2` compiler in a separate machine
  arena and transfers control to it without adding language syntax
- that compiler builds the following generation in the ordinary output buffer
  and compares both sizes and every byte with ordinary Gaut memory operations
- equal images pass, while a changed byte or changed size fails through the
  existing Gaut-native test result protocol
- `tests/cases/self-host-qemu.case` supplies the source records and observes the final
  verdict without using `cmp`, a hash, or host artifact extraction to decide it
- command `6` validates each selected flash record and passes its source span
  to the compiler in catalog or manifest order
- profile `3` workspace execution distinguishes an initial failing helper from
  its same-name replacement and reports both through Gaut-native verdicts
- the compiler and its platform modules can be stored once and
  rebuilt through two following 24-byte workspace fixed-point requests
- the retained inventory survives the generated compiler handoff, both
  following generations are byte-identical, and QEMU shuts down cleanly
- deterministic code-generation fixtures record used image bytes, emitted
  instruction words, and evaluation-stack traffic without host timing noise
- capacity fixtures exercise the accepted and rejected sides of request,
  module, function, local, fixed-memory, and output-image limits, then recover
  to a following passing Gaut-native test in the same boot
- profile `2` maps each 32768-byte source record to one 256 KiB sector in the
  second QEMU CFI flash bank and commits the validated slot header last
- a workspace stored in one boot is restored and executed from a 24-byte
  command `6` request after shutdown without retransmitting source bytes
- same-name replacement survives another reboot, while an invalid slot header
  is ignored and reaches the ordinary compiler rejection path
- the compiler workspace stored before shutdown reaches a Gaut-native
  two-generation fixed point after reboot
- the emitter tracks up to six pending operands, using registers for
  computed results and spilling to the evaluation stack across calls
  or when the expression needs more space
- nested noncommutative arithmetic, ordered memory operations, and user-call
  fallback preserve their Gaut-native results without new syntax or types
- the deterministic binary fixture fell from 298 to 208 instructions and from
  89 to 43 total evaluation-stack movements
- the current default compiler reaches a 147456-byte Gaut-native fixed
  point across two following freestanding generations
- decimal and lowercase `0x` hexadecimal literals produce the same unsigned
  `word` and byte-identical generated programs without a new type or operator
- empty, uppercase, malformed, and greater-than-64-bit hexadecimal forms are
  rejected, after which an ordinary decimal program still compiles and passes
- the decimal-only retained compiler built a bridge lexer, the bridge accepted
  the selectively converted system source, and both notations generated the
  same 77824-byte compiler image
- maintained hardware addresses, masks, flags, ELF fields, and AArch64
  instruction words use hexadecimal notation while quantities remain decimal
- functions emit relative local slots and the resolved acyclic call graph assigns
  one fixed slot range per activation depth without runtime allocation
- functions at the same activation depth reuse the largest range at that depth,
  while every caller and reachable callee retain disjoint local storage
- three sibling functions with 600 total locals pass using 200 physical slots;
  a 512-slot active chain preserves caller values, while 513 slots are rejected
- call cycles remain rejected, generated-program instruction and stack-traffic
  baselines do not move, and the compiler reaches its Gaut-native fixed point
- eleven sources cross the former ten-payload RAM boundary, survive reboot,
  and rebuild as one Gaut-native workspace
- the eleventh physical record supports deterministic same-name replacement;
  wrong-index and checksum-corrupted copies are excluded after reboot
- the catalog occupies 8192 bounded RAM bytes and records name, source size,
  physical location, format version, and checksum for up to 64 sources
- after full validation, a bounded call-graph queue retains `main` and all
  transitive callees while unreachable function bodies are compacted away
- dead functions inserted around forward and backward cross-module calls produce
  the same Linux bytes as clean source; moved `while` and `if` branches execute
  correctly under profile `3`
- a 256-function reachable chain passes, while unresolved calls and call cycles
  inside unreachable functions still reject through the ordinary recovery path
- the constant Linux fixture falls from 912 to 188 used bytes and from 198 to
  17 instructions without new syntax, runtime tables, dispatch, or allocation
- one unchanged parser now runs twice: complete analysis records sizes, those
  sizes lay out reachable code, and the final pass writes output bytes
- a 76502-byte two-module, three-function source with 5458 unreachable calls
  emits the same 4096-byte Linux image as a clean `main`
- the 76464-byte child fixture with 5457 reachable calls fits the 262144-byte
  output bound. A 5458th call rejects, followed by recovery
- unresolved calls and cycles in unreachable source still reject before layout;
  source validation, fixed-point identity, and runtime semantics did not change
- the freestanding and hosted compilers remain within their 86016-byte and
  77824-byte padding boundaries at the staged-emission gate
- profiles `1` and `2` supply an ordinary `cell` module with caller-owned fixed
  32-byte records; no grammar, primitive, effect, allocator, or hidden runtime
  was added
- one slot installs an image, resolves its packed slot/generation handle,
  advances its state version, removes it, and rejects the stale handle after
  same-slot reuse; the 56-bit generation field wraps to one instead of creating
  an unresolvable zero handle
- the QEMU `platform.run` boundary uses that lifecycle around every resident
  child, and pass/fail/pass execution proves the record is removed between runs
- the following two freestanding compiler generations are byte-identical at
  90112 bytes; the hosted compiler remains 77824 bytes

## Performance and capacity discipline

The current fixed limits are compiler-table and platform-memory capacities, not
Gaut grammar. Performance work begins from the reproducible records in
`docs/PERFORMANCE.md`. Direct expression lowering removed the first measured
stack traffic, local lifetime reuse removed the global accumulation of mutually
exclusive function slots, and unreachable-function removal deleted profile code
that `main` cannot call. The AArch64 backend now retains frequently used loop
locals in four callee-saved registers and can use those registers directly as
operands and destinations. It keeps intermediate results in six temporary
registers and spills live values at calls and on overflow. Integer and
hash timings, loop-body memory counts and the PL011 ordering regression are recorded in
[the performance baseline](PERFORMANCE.md#expression-operands-in-registers).
Measured inlining remains a candidate.

The AArch64 instruction-selection refactor reproduced all four compiler
artifacts from the `20398c7` source. Seven unchanged programs produced
byte-identical output on each of the four profiles compared with that
release. In networkless QEMU, the previous resident compiler built the
revised source and its successor built it again. Both 114688-byte images
matched the retained `gaut-os.img` in [the checksum manifest](../dist/SHA256SUMS).

The compiler now checks the width and alignment of accesses relative to a
named fixed block when its byte offset is known from the source expression.
The check found misaligned accesses in the settings reader and the host
power-loss test. Both now use properly aligned operations on the same wire
formats. The integer and hash workloads and the NVDLA cell retain the same
machine code. [Memory rules](GAUT-SPEC.md#8-canonical-memory-primitives) ·
[Regression case](../tests/cases/fixed-memory-bounds.case)

Local variables now carry known block offsets and word constants through
assignments and function calls. At a branch join, both paths must agree
on the extent and offset. At a loop header, the compiler discards facts
for variables the body can write. It checks the zero-iteration path again
at loop exit. These checks run during compilation. The generated integer,
hash and accelerator-cell programs have the same bytes as before.
[Alias regression](../tests/cases/fixed-memory-alias.case)

Projects can now use `span.contains(extent, offset, length)` before forming
an address from input. The request decoder checks the record header, module
name and source against the received frame size. The incremental compiler
checks ranges against its cache file size. The NVDLA supervisor checks a
27-byte packet against the sender's arena and excludes the exchange prefix.
The caller decides how to handle rejection. [Range predicate](../gaut/compiler/span.gaut) ·
[Input and recovery regression](../tests/cases/runtime-span.case)

The resident virt-net board now returns Ethernet frames between two local
virtual endpoints. EL1 owns the descriptor pages and checks the reported
length before touching the header. A truncated frame, an undersized client
window and a receive timeout all precede a successful 1514-byte reply in
one boot. [Board contract](OS.md#local-ethernet) · [Regression](../tests/cases/ethernet.case)

An empty `link.try_receive` now returns after a single queue check. The
counter cell runs before the next frame arrives, and the receiver collects
that reply with a second check. [Measured empty path](PERFORMANCE.md#empty-ethernet-queue)

Blocking receives now sleep on a device interrupt or a two-tick timer.
The supervisor preserves queued serial input. Three empty requests used
119 ms of median QEMU process CPU, down from 5654 ms. [Measurements](PERFORMANCE.md#blocking-ethernet-receive)

Cell installation now copies aligned RAM by complete words. In QEMU, 128
installations and retirements used 50.7% less median process CPU. A counter
owner and 32 serial requests used 5.5% less. The entire code slot including
padding is replaced and the data arena is cleared on each installation.
[Measurements](PERFORMANCE.md#cell-installation) · [Boundary checks](../tests/fixtures/cell-lifecycle/image_copy.gaut)

The supervisor now compares full consecutive command-10 frames in existing
privileged RAM. A 32-request counter workload used one sender build for
identical inputs, 16 for identical pairs and 32 for alternating sources.
Each request still installs and runs a fresh cell. The alternating workload
had a higher median CPU cost. [Measurements](PERFORMANCE.md#consecutive-sender-requests)
· [Lifetime and isolation](OS.md#consecutive-sender-requests)

The compiler checks fixed-block arguments against unconditional parameter
accesses in the current call graph. It composes constant offsets through
forward and cross-module calls. A changed caller or callee can invalidate a
previously valid call even when the other module is reused. Unknown addresses
and conditional accesses still need explicit care.
[Call tests](../tests/cases/fixed-memory-calls.case) ·
[Cost and limits](PERFORMANCE.md#checking-fixed-block-arguments)

The compiler checks known byte ranges passed to `host.read` and `host.write`
including a parameter forwarded to a transfer with a constant count.
Only an empty request fits at the end of a block. All counts use byte
alignment. Byte transfers retain their ordering and adapter return values.
[I/O regression](../tests/cases/fixed-memory-io.case) ·
[Build cost](PERFORMANCE.md#byte-counts-for-host-io)

Fixed-block analysis now runs once. Final emission retains call and layout
checks while omitting duplicate expression tracking, branch snapshots and
loop scans. Median CPU for a full native compiler build fell 4.67% and a
one-module edit fell 4.70%. [Build comparisons](PERFORMANCE.md#one-analysis-of-fixed-blocks)

The AArch64 emitter now uses immediate operands and keeps a literal shift
with its input until the next operation consumes it. A fixed block's base
needs one or two additions. The 8800-update test now fits the existing
256 KiB image limit on every profile. The integer and inner hash loops use
14 instructions each, down from 21 and 19.
[Selection and measurements](PERFORMANCE.md#aarch64-constant-operands) ·
[Execution and I/O tests](../tests/cases/constant-operands.case)

The compiler now checks a fixed buffer and a separately supplied byte
count at the same call. All four profiles reject `send(message, 9)` for
an eight-byte block when `send(base, count)` always calls
`host.write(1, base, count)`. It combines repeated requirements on the
same parameter pair through forwarding calls, including cached modules.
[Range and ordering tests](../tests/cases/fixed-memory-pairs.case) ·
[Cache and build costs](PERFORMANCE.md#separate-buffer-and-count-arguments)

The compiler now checks indexed reads and writes across function calls.
It substitutes arguments from one call into an address with an added or
subtracted byte index. All four profiles reject `at(message, 8)` on an
eight-byte block when `at(base, index)` returns `load8(add(base, index))`.
On macOS, Linux and Gaut OS a changed read width or index rechecks
the call, including when the intervening module came from the cache.
[Indexed access tests](../tests/cases/fixed-memory-index.case) ·
[Measurement](PERFORMANCE.md#indexed-block-accesses)

The compiler now checks constant strides in addresses and transfer
lengths. All four profiles reject a 64-bit read at index two in a
16-byte block with either `mul(index, 8)` or `shl(index, 3)`. A request
for three eight-byte elements also fails. Forwarding and cached calls
preserve arbitrary word strides, displacements and wrapping arithmetic.
[Scaled access tests](../tests/cases/fixed-memory-scale.case) ·
[Build cost and limits](PERFORMANCE.md#scaled-indices-and-byte-counts)

The AArch64 backend now uses offset addressing for reads and writes.
`load64(add(base, shl(index, 3)))` can use one indexed load. A store to
`add(base, 8)` can encode the displacement in the store. The address
fixture fell from 77 instructions to 68 and the Gaut OS compiler image
fell from 135168 bytes to 131072. All four profiles now fit 7680
read-modify-write operations across 17 modules within the same output
limit. The PL011 test consumes three bytes while evaluating the
value, base and index of one store.
[Address tests](../tests/cases/address-operands.case) ·
[Sizes and timing](PERFORMANCE.md#aarch64-memory-operands)

The AArch64 backend now branches directly on the result of an outer
`eq` or `lt` in an `if` or `while`. Both numeric results in the branch
fixture still use `CSET`. This step reduced the integer loop to 13
instructions and the inner hash loop to 12. All four profiles fit a
17-module project with 9440 conditions in the existing image limit.
[Branch tests](../tests/cases/direct-branches.case) ·
[Code size and timing](PERFORMANCE.md#aarch64-conditional-branches)

An assignment can now write its last result directly into the local's
register. The integer loop has nine instructions and the inner hash
loop has ten. All four profiles fit 38400 updates across 17 modules.
Changing one addition and its expected result in `m8` recompiled only
that module on macOS, Linux and Gaut OS. All three incremental builds
matched the corresponding clean builds byte for byte. The smaller code
has not established a runtime speedup. Warm native builds cost 2.70%
to 3.26% more CPU time in the two series.
[Destination tests](../tests/cases/local-destinations.case) ·
[Capacity and timing](PERFORMANCE.md#aarch64-local-destinations)

The emitter now prepares up to five multi-instruction literals before
the outer condition of a loop nest without calls or platform effects.
The integer loop has seven instructions and the inner hash loop has
eight. A PL011 polling loop retained all three device accesses. All
four profiles fit a 17-module project with 13760 wide XOR operations.
[Loop tests](../tests/cases/loop-constants.case) ·
[Capacity and timing](PERFORMANCE.md#aarch64-loop-literals)

All four profiles now reject `load8(end(block))` on an eight-byte block
when `end(p)` returns `add(p, 8)`. They accept the last byte through
`load8(sub(end(block), 1))`. The compiler checks returned offsets,
indices and byte counts through forward calls, module boundaries,
branch joins and cache replay. Changing the final helper rechecks the
cached caller. Device reads and writes keep their original order.
[Return tests](../tests/cases/fixed-memory-returns.case) ·
[Incremental tests](../tests/cases/incremental-build.case) ·
[Build cost](PERFORMANCE.md#fixed-block-returns)

The compiler now rejects accesses through a returned address when its
owner has finished. Forwarding a caller's block preserves its lifetime.
Ownership can survive a branch join, a runtime displacement or a transfer
with a runtime count. A change in the owner returned by a helper rechecks
cached callers. All four profiles reject the expired load. The three
native workloads retained byte-identical executables.
[Lifetime tests](../tests/cases/fixed-memory-lifetime.case) ·
[Cache format](HOST-TOOLS.md#incremental-builds) ·
[Measurements](PERFORMANCE.md#fixed-block-lifetimes)

All four profiles now reject `host.write(1, add(p, 9), n)` for an
eight-byte block `p` and an unknown count `n`. The empty range at
offset eight remains valid. A load supplying the count needs only
one access record for a symbolic buffer. In the 512-transfer example
this saved 16384 cache bytes without changing the executable.
[Transfer tests](../tests/cases/fixed-memory-start.case) ·
[Capacity and build cost](PERFORMANCE.md#transfer-starts-with-runtime-counts)

After the application trial, the next compiler candidate is retaining
a known block size when the offset comes from a load.
All four profiles still accept `host.write(1, add(p, load8(p)), 9)` on
an eight-byte block. No starting offset in the block can fit nine bytes.
Check only cases with a proven extent, keep runtime validation explicit
for smaller counts and measure the extra workspace and cache records.

The persistent workspace and direct-expression gates changed the baseline
deliberately. Later work must now reduce a measured capacity or cost without
weakening storage, fixed-point, ordered-effect, and recovery contracts. Staged
emission removed the measured temporary cost of unreachable code without
changing any generated-program baseline.

## Completed: measured staged workspace compilation

The compiler first validates all source, resolves its complete call graph, and
records function sizes. Those sizes assign final positions to reachable
functions without reparsing. One final pass through the same parser writes
those exact bytes. Unreachable functions remain fully checked but never consume
output workspace.

At the original staged-emission gate:

1. the old compiler rejects the valid 5040-statement unreachable fixture at its
   temporary output boundary;
2. the staged compiler accepts it and produces the clean 4096-byte image;
3. 5039 reachable statements pass, 5040 reject, and a following test passes;
4. invalid unreachable calls and cycles retain the ordinary rejection path;
5. every retained regression, both following fixed-point generations, hosted
   build, networkless boot, shutdown, and checksum verification pass.

The incremental-build milestone now retains per-module analysis and machine
code. The caller supplies storage and the compiler validates each reuse
decision against the current request and program layout.
See [incremental builds](HOST-TOOLS.md#incremental-builds).

## Completed: uniform cell lifecycle v0a

Every installed program begins with one cell contract; Gaut does not divide
common semantics into trusted and protected program classes. The first gate is
deliberately smaller than a process, filesystem, microservice framework, or
blockchain:

1. caller-supplied fixed records give cells identity without dynamic allocation;
2. a generation word invalidates stale references when that slot is reused;
3. each record owns one explicit state version;
4. install, resolve, advance, remove, and same-slot reuse pass in one bounded
   image;
5. actual resident child execution passes, fails, and passes again while the
   QEMU adapter installs and removes the same slot around `call_image`.

Observers, approvals, audit chains, AI providers, signatures, global schemas,
and consensus are not lifecycle metadata. Later cells express those behaviors
with the same ordinary request path when a concrete program requires them. The
lifecycle gate does not yet contain a deliberate cross-cell store.

## Completed: uniform cell enforcement v0b

1. a two-cell fixture derives distinct fixed arenas from their slots;
2. one cell deliberately attempts to write into the other's arena;
3. the adapter rejects that write without changing the target bytes;
4. a following cell still installs, runs, returns, and is removed;
5. the AArch64 MMU implementation remains a platform adapter and does not
   change Gaut grammar or create common-language program classes;
6. only after these behaviors pass may one bounded request and response record
   be justified by a two-cell acceptance program.

Additional acceptance covers privileged tables/vectors/context, read-only code,
non-executable data, checked output buffers, and cleared reused data. Existing
test transcripts and assertions remain unchanged. The storage and default boot
examples' UART helpers now use `host.write`, since direct device access
intentionally violates the new cell contract. Their output and maximum-memory
acceptance remain unchanged.

The compiler supervisor executes at EL1 and installed profile-3 programs
execute at EL0. The development console permits explicit machine shutdown.
The settings deployment enforces cell timeouts and contains application
exit. MMU-less enforcement remains a future platform gate.

## Completed: one bounded cell request and response

Two isolated profile-3 cells exchange one request word and one response word.
Only the installed owner runs its state transition. Its successful return
advances its version once. The sender receives the reply in its own arena.
The serial acceptance program replays a request, sends another payload at an
old version, and addresses a replaced generation. A later transition
confirms the owner retained the exact expected value.

## Completed in the reference machine

- Cell state has installation lifetime. The version 2 adapter exposes the
  incoming message and two private state words. An ordinary local declaration
  can use the entire remaining fixed region. Tests cover reuse, replacement,
  and mixed-version peers. Run the [counter example](../README.md#run-a-stateful-cell).
- Bounded malformed frames recover at a known boundary. Oversized declarations
  end the session with a diagnostic. The UART test delays input after ready,
  measures idle CPU use, delivers the next valid request and observes shutdown.
- A third isolated cell can approve a specific owner generation, version and
  proposed word. Denied, altered and repeated applications leave the owner
  available. A direct request also needs approval once the policy is installed.
- The resident [Gaut shell](../README.md#run-the-gaut-shell) runs stored programs
  and tests the workspace. Terminal and batch input use the same commands.

## Route to a first production deployment

The first deployment is a local settings service on the selected
AArch64 target. A client reads a setting, proposes a new value and receives a
result. An owner holds the value and an independent cell can approve a change.
The counter exercises communication and approval. The settings service
retains its value and latest receipt across a cold boot.
The following milestones describe the guarantees of the settings service.

| Milestone | Implementation and acceptance |
| --- | --- |
| 1. Approve one change — verified in QEMU | The third cell approves or denies through the ordinary request inbox. The acceptance test rejects stale generations, intervening version changes, altered values and replay, and confirms a following approved change still succeeds. [Three-cell acceptance test](../tests/cases/cell-approval.case) |
| 2. Preserve an acknowledged value — verified in QEMU | Five forced power cuts exercise the first write, reuse of an old sector, the commit boundary and a lost reply. Rebooting recovers the previous or new value as appropriate. Replaying the last ID returns its receipt without advancing state. [Crash recovery](../tests/cases/settings-power.case) · [Setting and retry checks](../tests/cases/settings-requests.case) |
| 3. Keep the service available — verified in QEMU | The selected settings deployment bounds each cell entry to one second and each started frame to two. Independent writers disconnect during a header and payload. A replacement reads the committed value, retries once and makes a new write in the same boot. Stalled owners and approvers are retired, and application exit leaves the machine available. [Service acceptance test](../tests/cases/service-availability.case) |
| 4. Build and diagnose an application — verified outside the checkout and in QEMU | A checksum-pinned native compiler builds the external client and owner. A bad call identifies its module, file, line and byte column. Repairing only that helper restores the original child image. The same settings test passes on the reference target and reads back 7 at version 2. [Diagnostic interface](HOST-TOOLS.md#build-and-diagnose-an-external-application) · [Acceptance test](../tests/cases/external-application.case) |
| 5. Package and operate one release — verified on the selected QEMU target | Clean checkouts reproduced the application and compiler. Installing `5749572`, upgrading to `2a46fbd` and restoring `5749572` preserved value 7 at version 2 on one flash. The previous release also read and replayed a new value written after upgrade. Forty cold boots met the latency, restart and memory limits. [Release pins, operator access, protocol and recovery](SETTINGS-RELEASE.md) |

Native development runs on Apple Silicon and AArch64 Linux. Each native
Gaut compiler opens source files, emits and runs programs, and rebuilds the
native compilers. Gaut OS accepts readable source directly on its serial
console. Its binary request protocol remains available.

The repository checks are Gaut programs. The native compiler runs the
root project and its `verify` command to reproduce all four retained artifacts
and exercise the reference machine. The earlier
macOS launcher and repository Shell scripts are preserved in Git history.
See the [native compiler and repository command contract](HOST-TOOLS.md).

Each independently built program has one `gaut.project`. Its common modules
and target-specific adapters form an ordered compiler request. The eight
previous platform lists point to their respective projects. The
[project regression](../tests/cases/project.case) compares all four targets
against independent flat lists and checks rejection of a missing selected file.

The module-input milestone is verified on Apple Silicon macOS, AArch64 Linux
and Gaut OS. One external eight-module project contains 133016 source bytes,
including 2000 reachable arithmetic statements. Changing a leaf changes the
printed result from 42 to 47. A bad forward call after the first 128 KiB identifies
its source location. Repair restores the previous image. The resident compiler
also rebuilds from a stored workspace larger than one serial frame.
[External project acceptance](../tests/cases/large-project.case) · [Guest fixed point](../tests/cases/persistent-self-host-workspace-qemu.case)

The incremental-build milestone covers the native compilers and Gaut OS.
Editing a leaf from `2` to `7` recompiles that module and reuses three.
Growing the same leaf moves a separate function and also recompiles the
caller whose branch displacement changed. The acceptance compares both
edits with independent clean builds, executes the native images, and
checks cache recovery and interface diagnostics. [Acceptance project and byte comparisons](../tests/cases/incremental-build.case)

The function-workspace milestone removes the 256-function and 128-pending-call
limits. A 1,101-function external application runs on all three systems.
An edit to the last module reuses the other three and produces the same bytes
as an independent full build on each system. [Function workspace regression](../tests/cases/function-workspace.case)

The NVDLA board milestone runs an INT8 convolution on NVIDIA's virtual
platform. Gaut submits two DMA transfers, compares four device output bytes
with the CPU reference and recovers from a stalled producer and a late
completion in one boot. [Board service and acceptance](NVDLA.md)

The resident OS also boots on this virtual board, compiles apps received
over UART, and gives isolated senders access to the accelerator through
their cell exchange. Both direct EL0 accesses to the device registers and
its DMA window fault. The board rebuilds its 22-unit compiler through two
byte-identical generations and runs an inference through the generated
compiler. [Resident board acceptance](NVDLA.md#reproduce-the-resident-os-boots)

The qualified deployment uses a private local UART and QEMU
CFI flash. A physical board or a network-facing service needs its own target
and acceptance measurements.

Add device input, rendering, storage and networking as cell-owned services
as the selected application needs them. An external-provider AI observer can
later exercise the same approval contract. New accelerator workloads and
physical boards need their own numerical and device acceptance tests.

Each gate adds only behavior required by its acceptance program. Staged or
retained compilation must not add source types, keywords, aliases, implicit
source allocation, a second parser, a host-owned cache decision, or a
platform-specific Gaut spelling. MMU, MPU, or software bounds are interchangeable
platform enforcement candidates for the same cell contract, not Gaut program
classes.
