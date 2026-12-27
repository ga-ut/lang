# Gaut

Gaut is a small readable systems language that directly emits AArch64 machine
code, followed by an operating system written in the same language.

The maintained compiler is the readable source units in
[`gaut/compiler/`](gaut/compiler/). It has
one runtime value type (`word`), named functions and values, structured
conditions and loops, fixed memory, explicit platform effects, and no hidden
allocation or foreign runtime.

## Gaut 0.6

[Download v0.6.0](https://github.com/ga-ut/lang/releases/tag/v0.6.0) ·
[Korean guide](https://ga-ut.github.io/lang/) ·
[Playground](https://ga-ut.github.io/lang/#playground) ·
[Language specification](docs/GAUT-SPEC.md)

The 0.6 language is frozen for product development. The release archive
contains the sources, examples, verification suite and four retained
artifacts. From the extracted directory, check them with
`(cd dist && shasum -a 256 -c SHA256SUMS)` or
`(cd dist && sha256sum -c SHA256SUMS)`.

The Playground compiles a single file in the browser. To build the guide
and its embedded WebAssembly tools locally on Apple Silicon, run
`./dist/gaut run tools/learn /tmp/index.html` from the repository root.
Use `./dist/gaut-linux` on AArch64 Linux.

## Build and run a Gaut program

Use `dist/gaut` on Apple Silicon or `dist/gaut-linux` on AArch64 Linux.
The compiler opens the source file, generates the executable, and can run it
as a child of the current process. The program receives the arguments after
its source filename and its exit status is returned to the caller.

```text
./dist/gaut run gaut/examples/return42.gaut
./dist/gaut build gaut/examples/return42.gaut /tmp/answer
/tmp/answer
```

Both executions return 42. A binary copied to another directory can compile
a standalone source file there. The Linux compiler is a static ELF. The Mac
compiler is a native Mach-O using Apple's system loader. Gaut writes its own
ad-hoc SHA-256 code signature. A single source file or a project directory and the
appropriate compiler are sufficient for native builds and runs.

The file-copy example has one `gaut.project`. It names the shared sources
once and maps `platform` to the adapter for the requested target. Both hosts
can run the same directory. The program copies up to 64 KiB.

```text
./dist/gaut run gaut/examples/copy README.md /tmp/gaut-readme.md
./dist/gaut-linux run gaut/examples/copy README.md /tmp/gaut-readme.md
```

[Copy project](gaut/examples/copy/gaut.project) · [File-copy program](gaut/examples/copy/copy.gaut)

## Open a macOS window

On an Apple Silicon Mac running macOS 12 or later, run the following
command from a graphical login session. Click the button to close the window.

```sh
./dist/gaut run gaut/examples/window
```

The [window example](gaut/examples/window/README.md) calls AppKit from
Gaut. Its [macOS import table](docs/HOST-TOOLS.md#macos-function-imports)
describes the native calls. The compiler writes the arm64 call adapters,
dynamic bindings and executable signature directly. This example uses
Apple's system frameworks and requires no Swift source or external linker.

## Inspect a directory on Apple Silicon

[Gaut Disk](tools/disk/README.md) reports disk usage, ranks large files and
searches file names. It reads directory metadata and supports JSON output.

```text
./dist/gaut run tools/disk du gaut 10
./dist/gaut run tools/disk find gaut .gaut 5 --json
./dist/gaut run tools/disk --stats summary tests
```

Disk and a [sum example](gaut/examples/range-sum/sum.gaut) share the
[parallel range runner](gaut/native/RANGES.md). Each project supplies
the work for one range and the rule for merging its result.

## Run the repository checks

The repository automation is an ordinary Gaut program. From the checkout root,
`.` selects the [repository project](gaut.project).

```text
./dist/gaut run . verify
./dist/gaut-linux run . verify
```

The reference-machine checks additionally use `qemu-system-aarch64`. Gaut
checks the release hashes, reproduces all four retained artifacts, builds the
same input across four profiles and runs the complete regression inventory.
[Native compiler and repository commands](docs/HOST-TOOLS.md)

## Source language share

`./dist/gaut run . source-share` counts regular Gaut
and Shell files under the maintained source roots. An optional directory
selects a different tree. Pass `--git` for Git's tracked and non-ignored
inventory. The dated [verification record](os/VERIFIED) includes the local
counts. GitHub's Languages sidebar can display Gaut once GitHub ships a
Linguist definition for it.
[Linguist statistics and overrides](https://github.com/github-linguist/linguist/blob/main/docs/overrides.md#detectable)

## Compiler

Define numeric values and static UTF-8 bytes with [module constants](docs/GAUT-SPEC.md#62-module-constants).
`greeting` is a read-only address. `greeting.size` counts bytes before the final zero.

```gaut
const stdout = 1;
const greeting = "Hello, Gaut!\n";

fn main() {
  drop host.write(stdout, greeting, greeting.size);
  return 0;
}
```

For a shared module, put the declarations in `strings.gaut`, list
`text = strings.gaut` under `[modules]` and use `text.greeting` and
`text.greeting.size`. [Complete example](tests/fixtures/constants)

Unsigned `word` literals use ordinary decimal notation for quantities and a
lowercase `0x` hexadecimal notation for addresses, masks, flags, and instruction
bit patterns. Both spellings produce the same runtime value; hexadecimal
notation adds no type or operator.

```text
Gaut source -> Gaut compiler -> AArch64 program
```

The compiler writes static AArch64 Linux ELF, QEMU boot and child images, and
Apple Silicon Mach-O. The build request selects the output profile for the
same Gaut source. Gaut emits the executable format and machine instructions directly. The
freestanding compiler runs on the reference board and the Linux compilers
are static ELF programs.

A clean build parses and validates every function. After calls and local storage resolve,
the compiler lays out and writes only `main` and its transitive callees. One
parser pass validates and records sizes; the same parser writes the resolved layout.
This removes both retained and temporary unreachable code without adding
imports, annotations, runtime reachability tables, or a second lowering path.

```text
./dist/gaut build gaut/examples/return42.gaut /tmp/answer-linux linux
```

The optional repository program's `request` command frames source bytes for
existing binary clients, including the retained `dist/gaut.elf` stdin compiler. Profile `1` means the
current Linux ELF adapter and profile `2` means the current Gaut OS raw-image
adapter. Platform, ABI, board, and container names are not Gaut keywords.
Child run and test requests use the selected modules when the input directory
has a `gaut.project`. A loose directory supplies one unit per `.gaut` file.
A relative path such as `math/vector.gaut` becomes module `math.vector`;
source still contains no `module` or `import` declaration.

Profiles `1` and `2` also supply ordinary `platform`, `cell`, and `verification`
source units from `gaut/adapters/`. `platform.run()`, the fixed-slot cell
lifecycle, `platform.ready()`, and the byte-comparison helpers are therefore
Gaut functions, not compiler-reserved effects. `call_image(address)` transfers
control to a retained compiler; `enter_image(address, tables)` enters a child
under the platform's MMU permissions and returns its word or a fault result.

Gaut OS also accepts external `store`, `run`, `test`, `fixed-point`,
`workspace-test`, and `workspace-fixed-point` commands. Stored-source metadata
remains in a bounded supervisor catalog while payloads remain in platform
storage and load only when selected. A test request
compiles an ordinary Gaut program and lets Gaut OS judge its
returned `main()` word: zero passes and every nonzero word fails. These commands
are host protocol data, not Gaut keywords. No `assert` syntax or test runtime is
added. A fixed-point request retains one generated compiler, transfers control
to it, and lets that compiler compare the size and every byte of its following
generation before reporting through the same Gaut-native verdict.

Gaut OS compiles selected modules directly from validated CFI flash records.
The short workspace commands reuse all stored sources. To run an external
project of more than 128 KiB, the launcher sends its modules individually
and then selects their names in manifest order.

```text
./dist/gaut run . boot --requests /tmp/application.flash workspace /path/to/application
```

Each stored module can hold 32680 source bytes, with up to 64 modules per
workspace. Native builds accept 128 KiB per module. [Build limits and usage](docs/HOST-TOOLS.md)

Use `gaut build PROJECT OUTPUT --incremental` on macOS or Linux, or
`rebuild` on the Gaut OS console. Each build reports which modules were
compiled and which reused their machine code. [Incremental builds](docs/HOST-TOOLS.md#incremental-builds)


## Run inside Gaut OS

`dist/gaut-os.img` is the freestanding compiler. Boot the image directly on
the reference machine and type into its serial console.

```text
qemu-system-aarch64 -machine virt,virtualization=off -cpu cortex-a53 -m 128M -display none -monitor none -serial stdio -nic none -no-reboot -kernel dist/gaut-os.img
```

At `gaut-os: ready`, enter the following lines. A single dot finishes the
source. `run demo` executes it and `test` compiles the stored workspace and
judges its return value. Use `exit` to shut down the machine.

```text
store demo
fn main() { return 0; }
.
run demo
test
exit
```

For a bounded batch run of the two high-memory acceptance programs, invoke
the repository automation with `run`.

```text
./dist/gaut run . run
```

Expected output:

```text
gaut-os: ready
gaut-os: received 1
gaut-os: child 1
gaut-os: ready
gaut-os: received 2
gaut-os: child 2
gaut-os: ready
```

QEMU is a replaceable host-side hardware emulator. The launcher creates only a
temporary unpadded serial request stream and deletes it on exit. The compiler
and child use separate 1 MiB runtime arenas, and a third arena can retain one
compiler generation. The compiler survives each child return. After a
sixteen-byte zero terminator, Gaut requests PSCI machine shutdown and QEMU exits
by itself; manual interruption is not part of the run contract.

`dist/gaut run . boot` accepts one complete serial stream.
Set the process environment variable `GAUT_WORKSPACE_FLASH` to a file path
to attach or create a 64 MiB backing file as the second QEMU CFI flash bank.

```text
./dist/gaut run . boot requests.stream
```

The file is host transport. Gaut validates slot headers, lengths, exact bytes,
and checksums and decides whether the restored workspace is usable.

The NVIDIA QBox board also boots the resident Gaut OS compiler. An isolated
Gaut app can submit a 4×4 INT8 input and a 3×3 filter to NVDLA and read the
four output bytes from its own exchange record. [Build and boot the NVDLA image](docs/NVDLA.md#reproduce-the-resident-os-boots) · [Example app](os/examples/nvdla-cell/app.gaut)

The optional `virt-net` board runs the resident compiler with two Ethernet
ports on a private QEMU hub. Run `./dist/gaut run . test ethernet` to build
two generations of the board image, compare them and exercise the link.
Cells send and receive raw frames through the supervisor.
[Ethernet interface and memory layout](docs/OS.md#local-ethernet)

## Run a stateful cell

The counter regression installs the owner and sends requests from the client
in one guest boot. Execute the maintained Gaut case from the repository root.

```text
./dist/gaut run . test cell-exchange
```

The OS clears the counter when it installs a new owner. See the
[owner](os/examples/counter/owner.gaut), [client](os/examples/counter/increment.gaut)
and [cell ABI](docs/OS.md#bounded-cell-requests).

Install [the limit policy](os/examples/counter/limit.gaut) with the
`cell-approver` request to require approval for every increment in that boot.
The policy runs in a third isolated cell and permits increments up to ten.
Clients can also propose a value and apply the approved proposal later.
[Approval protocol](docs/OS.md#three-cell-approval)

## Recover a setting after reboot

From the checkout root, select a new flash file and install the example owner
with the existing approval policy. This client sends request ID 1 and value 7.
On AArch64 Linux use `./dist/gaut-linux` for the same commands.

```text
./dist/gaut run . boot --service /tmp/gaut-settings.flash settings-owner os/examples/settings/owner.gaut cell-approver os/examples/counter/limit.gaut settings-write os/examples/settings/set_seven.gaut
./dist/gaut run . boot --service /tmp/gaut-settings.flash settings-write os/examples/settings/set_seven.gaut settings-read os/examples/settings/read.gaut
```

Each command cold-boots and shuts down Gaut OS. The second replays the write
before reinstalling either cell. Its read prints
`version=0x0000000000000002 value=0x0000000000000007`.
A fresh write uses the next ID and requires the owner and approver. Run the
power-cut regression with `./dist/gaut run . test settings-power`.
[Client and owner examples](os/examples/settings) · [Storage and retry contract](docs/OS.md#durable-settings-contract)

The multi-module settings client and owner also build outside this checkout.
The native compiler reports a bad call at the helper's file, module, line and
column. Run `./dist/gaut run . test external-application` to exercise the broken
build, repair the helper and read the approved value on the reference machine.
[Build and diagnose the external application](docs/HOST-TOOLS.md#build-and-diagnose-an-external-application)

The native `gaut-settings` operator installs a verified release and keeps its
flash across upgrades and rollbacks. On the selected QEMU target both the
upgrade and the restored release read value 7 at version 2 on their first boot.
[Installation, release hashes and recovery](docs/SETTINGS-RELEASE.md)

For a long-lived service, `./dist/gaut run . boot --service /tmp/gaut-settings.flash`
reads binary frames from standard input. Each cell entry gets one second.
If a writer disconnects after starting a frame, the guest discards it within
two board-clock seconds and emits a new ready marker. The replacement client
can then read the setting or retry its last write. Run the regression with
`./dist/gaut run . test service-availability`.
[Service transport and execution bounds](docs/OS.md#settings-service-availability-contract)

## Run the Gaut shell

```text
./dist/gaut run . run --shell os/examples/work.gaut
```

At the ready marker, enter these lines. `run work` compiles and runs the
stored Gaut program. `test` builds the stored workspace and checks its return
word inside the guest.

```text
run work
test
exit
```

`help` lists the commands. The same launcher reads command lines from
standard input for a batch session. The host starts QEMU, preloads the selected
files and sends terminal lines directly to the UART. The [shell interpreter](gaut/compiler/shell.gaut)
does command lookup and uses the resident compiler to execute Gaut programs.

## Verify the reference release

Run `./dist/gaut run . verify` to check the manifest and rebuild the retained
OS image, framed-input Linux ELF, and both native compilers. The same command runs the four-profile
fixture and the complete QEMU acceptance suite. The [production milestones](docs/ROADMAP.md#route-to-a-first-production-deployment)
describe the work from this reference build to an installable application.

`dist/gaut run . test self-host-qemu` sends the compiler request twice in one serial stream.
The first generated compiler is retained in a third machine arena and builds
the second. Gaut compares both images in the guest and emits the final verdict.

`dist/gaut run . test self-host-workspace-qemu` stores the compiler, platform, cell, and
verification units once. Two following 24-byte workspace requests rebuild the
compiler from the resident inventory, and Gaut OS judges the following
generations byte-identical without receiving the source bytes again.

`dist/gaut run . test persistent-workspace-qemu` stores, restores, replaces, and corrupts
source slots across separate QEMU boots.
`dist/gaut run . test persistent-self-host-workspace-qemu` stores the compiler sources in
one boot and reaches the Gaut-native fixed point after reboot without
retransmitting them.
`dist/gaut run . test flash-source-catalog` crosses the previous ten-source boundary,
replaces the eleventh record, and checks wrong-index and checksum rejection
across reboot.

`dist/gaut run . test codegen-baseline` builds four programs and compares the measured
rows with the checked-in table. Gaut reads the generated ELF bytes, counts
instructions and evaluation-stack operations, and checks the stack limits
for `dist/gaut run . test direct-expression-lowering`. [Measurement source](tests/support/codegen_metrics.gaut)

`dist/gaut run . test capacity-baseline` checks 256 and 257 functions alongside the request, module,
local, fixed-memory, and output-image bounds. These are implementation and
platform capacities rather than new Gaut syntax; see `docs/PERFORMANCE.md`.
`dist/gaut run . test direct-expression-lowering` builds the current compiler source with
the retained compiler, verifies reduced stack traffic, and lets Gaut OS judge
nested arithmetic, memory, and call results from the generated code.
`dist/gaut run . test expression-registers` checks intermediate values across
calls and branches, register overflow, overlapping loads and stores, and PL011
serial I/O. [Benchmark results and method](docs/PERFORMANCE.md#expression-operands-in-registers)
`dist/gaut run . test hex-literals` verifies decimal/hexadecimal byte equivalence, the full
64-bit range, malformed and overflow rejection, and a following decimal
recovery build.
`dist/gaut run . test local-slot-reuse` verifies that non-overlapping functions reuse fixed
local storage, caller values survive reachable callees, a 513-slot active call
chain and call cycles are rejected, and the resident compiler recovers.
`dist/gaut run . test unreachable-functions` verifies byte-identical clean/dead images,
forward and backward cross-module calls, moved structured control flow, the
256-function call chain, and full validation of unreachable source.
`dist/gaut run . test function-workspace` builds an external app with 1,101
reachable functions. Its 257th function calls its 300th. The case edits one
module, compares the full and incremental images, and checks the values 42 and 47.
`dist/gaut run . test staged-emission` verifies that a 76502-byte, two-module
source with 5458 unreachable calls produces the same 4096-byte image as a clean
`main`. With the calls reachable, the child profile accepts 5457, rejects 5458
and runs a following valid request.
`dist/gaut run . test cell-lifecycle` verifies fixed-slot install, state versioning, remove,
same-slot generation reuse, stale-handle rejection, and success/failure/success
resident child reuse. `dist/gaut run . test cell-enforcement` verifies cross-cell access
rejection, protected code/tables/vectors/context/devices, non-executable data,
checked output buffers, target-state preservation, fresh installation, and
following execution in both physical slots.

`dist/gaut run . test cell-exchange` runs the counter, checks state lifetime and exchanges
requests between version 1 and version 2 cells in either direction.
`dist/gaut run . test cell-approval` checks three-party decisions, stale and altered
proposals and single application. `dist/gaut run . test gaut-shell` exercises interactive
commands through the same launcher used for batch input.
`dist/gaut run . test serial-framing` checks malformed-frame recovery, bounded reads into
byte buffers, delayed input, idle CPU use and termination on oversized frames.
`dist/gaut run . test build-rejection` verifies that the host build adapter accepts only the
documented page-framed artifact and never saves Gaut's rejection diagnostic as
an output file.

## Current files

- `gaut/compiler/`: readable self-hosted compiler source units
- `gaut/adapters/`: profile-selected Gaut platform modules
- `tools/host/`: Gaut source for the repository command-line tool
- `tests/cases/`: regression inputs and expected transcripts
- `dist/gaut` and `dist/gaut-linux`: native source-file compilers for Apple Silicon and AArch64 Linux
- `gaut/examples/`: language regression programs
- `dist/gaut.elf`: retained hosted AArch64 compiler for fixed-point rebuilds
- `dist/gaut-os.img`: retained freestanding compiler image
- `docs/GAUT-SPEC.md`: language semantics and grammar
- `docs/PRIMITIVES.gaut`: canonical value and memory primitives
- `docs/EFFECTS.gaut`: canonical platform effects
- `docs/OS.md`: current machine and runtime boundary
- `docs/ROADMAP.md`: next implementation gates
- `os/VERIFIED`: current fixed-point and machine verification

Completed bootstrap implementations, transitional compilers, and phase plans
remain available through Git history but are not part of the current tree.

## Development rule

A compiler change is complete only when the retained Gaut OS compiler builds
the readable compiler through two following byte-identical generations in
QEMU and Gaut itself judges their sizes and bytes equal. This fixed-point path
contains no Linux guest. A freestanding change additionally requires a clean
networkless QEMU boot.
Source implementation, fixed point, boot proof, commit, and remote push remain
separate gates.

Adding another platform means adding an external profile and its backend
adapter. It must not add target syntax, reserve a platform name, or create a
second parser.

The launcher still supplies a deliberately bounded session, but the resident
compiler can now wait for delayed serial input through `WFI` without consuming
a host CPU core. A rejected Gaut source emits the canonical compiler diagnostic
and returns to `ready` without rebooting. Named sources, replacement order, and
the compiler workspace survive clean shutdown through the profile-supplied CFI
adapter. The emitter can keep six expression operands in registers and
spills live values at calls and on overflow. A load or store can use an
[immediate or indexed address](docs/PERFORMANCE.md#aarch64-memory-operands)
while preserving the order of explicit device accesses.
The compiler assigns fixed local ranges from its acyclic
call graph, so non-overlapping functions reuse storage without runtime work. The
bounded catalog now keeps source payloads out of resident RAM and supports the
full 64-unit request inventory. Full validation now precedes reachable-only
layout and emission, so unreachable source consumes parser work but no output
workspace. The first uniform-cell lifecycle now gives an installed image a
fixed slot, generation handle, and state version without syntax or dynamic
allocation. AArch64 MMU permissions now enforce the cell arena boundary and
recover from child access faults. A sender can exchange a word with an owner,
and an installed third cell approves each change before it reaches the owner.
See `docs/ROADMAP.md` for the exact boundary.
