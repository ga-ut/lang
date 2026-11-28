# Gaut

Gaut is a small readable systems language that directly emits AArch64 machine
code, followed by an operating system written in the same language.

The maintained compiler is the eight readable source units in
[`gaut/compiler/`](gaut/compiler/). It has
one runtime value type (`word`), named functions and values, structured
conditions and loops, fixed memory, explicit platform effects, and no hidden
allocation or foreign runtime.

## Run the repository tools

On an Apple Silicon Mac, run these commands from the repository root. Git
provides the source inventory. Install `qemu-system-aarch64` for builds and
guest tests. The retained host tool is an AArch64 executable written in Gaut.

```sh
./dist/gaut-host run
./dist/gaut-host test serial-framing
./dist/gaut-host build dist/gaut-os.img macos tests/fixtures/native-test/success.gaut /tmp/gaut-example
/tmp/gaut-example
./dist/gaut-host verify
```

The verifier rebuilds the host tool, Linux compiler and resident OS compiler,
compares their bytes, and exercises every regression on the reference machine.
The [host tool guide](docs/HOST-TOOLS.md) describes the commands and host requirements.

## Source language share

`./dist/gaut-host source-share` counts bytes in regular `.gaut` and `.sh`
files reported by Git, including non-ignored new files. The table below uses
this checkout on 2026-11-29. GitHub’s Languages sidebar uses the languages
registered with Linguist. [Linguist language registry](https://github.com/github-linguist/linguist/blob/main/lib/linguist/languages.yml)

| Language | Files | Bytes | Share |
| --- | ---: | ---: | ---: |
| Gaut | 89 | 193724 | 68.8% |
| Shell | 32 | 87724 | 31.2% |

## Compiler

Unsigned `word` literals use ordinary decimal notation for quantities and a
lowercase `0x` hexadecimal notation for addresses, masks, flags, and instruction
bit patterns. Both spellings produce the same runtime value; hexadecimal
notation adds no type or operator.

```text
Gaut source -> Gaut compiler -> AArch64 program
```

The compiler writes static AArch64 Linux ELF, QEMU boot and child images, and
Apple Silicon Mach-O. The build request selects the output profile for the
same Gaut source. The compiler does not invoke
C, Rust, LLVM, an assembler, a linker, libc, or a dynamic loader.

Every function is parsed and validated. After calls and local storage resolve,
the compiler lays out and writes only `main` and its transitive callees. One
parser pass validates and records sizes; the same parser writes the resolved layout.
This removes both retained and temporary unreachable code without adding
imports, annotations, runtime reachability tables, or a second lowering path.

```sh
./dist/gaut-host request linux program.gaut program.request
./dist/gaut.elf < program.request > program.elf
```

`dist/gaut-host request` frames source bytes for the compiler. Profile `1` means the
current Linux ELF adapter and profile `2` means the current Gaut OS raw-image
adapter. Platform, ABI, board, and container names are not Gaut keywords.
Passing a directory frames every `.gaut` file below it as one named source
unit. A relative path such as `math/vector.gaut` becomes module `math.vector`;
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

The workspace commands carry no source bytes. Gaut OS scans up to 64 named
records from the QEMU `virt` second CFI flash bank into an 8192-byte metadata
catalog, reads one selected payload at a time, reconstructs the same unpadded
multi-unit command `1` request in memory, and uses the existing parser and
compiler path. Profile `3` executes and judges the workspace; profile `2`
performs the same native fixed-point check. Replacement keeps physical order
across shutdown without adding project, file-system, or import syntax.

## Run inside Gaut OS

`dist/gaut-os.img` is the compiler built as a freestanding program. The launcher
sends readable Gaut sources through the emulated PL011 serial device and boots
a networkless AArch64 machine. Inside that machine one resident Gaut compiler
reads, compiles, and executes each program without Linux or rebooting between
them. With no arguments the launcher sends the two acceptance programs; one to
nine source files or source roots may be supplied explicitly:

```sh
./dist/gaut-host run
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

`dist/gaut-host boot` accepts one complete serial stream. Setting
`GAUT_WORKSPACE_FLASH` attaches or creates one 64 MiB backing file as the second
QEMU CFI flash bank while preserving direct `-kernel` boot:

```sh
GAUT_WORKSPACE_FLASH="$PWD/workspace.flash" ./dist/gaut-host boot requests.stream
```

The file is host transport. Gaut validates slot headers, lengths, exact bytes,
and checksums and decides whether the restored workspace is usable.

## Run a stateful cell

With `qemu-system-aarch64` installed, run this from the repository root.
The owner keeps a 64-bit counter. Each client sends one increment and prints
the owner's reply. The first two totals are `0x0000000000000001` and
`0x0000000000000002`. Both requests run in one guest boot.

```sh
(
  set -eu
  session=$(mktemp -d)
  trap 'rm -rf "$session"' EXIT
  ./dist/gaut-host request cell-owner-v2 os/examples/counter/owner.gaut "$session/owner"
  ./dist/gaut-host request cell-request-v2 os/examples/counter/increment.gaut "$session/client"
  cat "$session/owner" "$session/client" "$session/client" > "$session/input"
  dd if=/dev/zero bs=16 count=1 >> "$session/input" 2>/dev/null
  ./dist/gaut-host boot "$session/input"
)
```

The OS clears the counter when it installs a new owner. See the
[owner](os/examples/counter/owner.gaut), [client](os/examples/counter/increment.gaut)
and [cell ABI](docs/OS.md#bounded-cell-requests).

Install [the limit policy](os/examples/counter/limit.gaut) with the
`cell-approver` request to require approval for every increment in that boot.
The policy runs in a third isolated cell and permits increments up to ten.
Clients can also propose a value and apply the approved proposal later.
[Approval protocol](docs/OS.md#three-cell-approval)

## Run the Gaut shell

```sh
./dist/gaut-host run --shell os/examples/work.gaut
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
standard input for a batch session. The host starts QEMU, loads the selected
files and frames each terminal line. The [shell interpreter](gaut/compiler/shell.gaut)
does command lookup and uses the resident compiler to execute Gaut programs.

## Verify the reference release

Run `./dist/gaut-host verify` to check the manifest and rebuild the retained
OS image, Linux ELF and macOS host tool. The same command runs the four-profile
fixture and the complete QEMU acceptance suite. The [production milestones](docs/ROADMAP.md#route-to-a-first-production-deployment)
describe the work from this reference build to an installable application.

`dist/gaut-host test self-host-qemu` sends the compiler request twice in one serial stream.
The first generated compiler is retained in a third machine arena and builds
the second. Gaut compares both images and emits the final verdict; the script
does not use `cmp`, a hash, or artifact extraction to decide success.

`dist/gaut-host test self-host-workspace-qemu` stores the eleven compiler, platform, cell, and
verification units once. Two following 24-byte workspace requests rebuild the
compiler from the resident inventory, and Gaut OS judges the following
generations byte-identical without receiving the source bytes again.

`dist/gaut-host test persistent-workspace-qemu` stores, restores, replaces, and corrupts
source slots across separate QEMU boots.
`dist/gaut-host test persistent-self-host-workspace-qemu` stores the compiler sources in
one boot and reaches the Gaut-native fixed point after reboot without
retransmitting them.
`dist/gaut-host test flash-source-catalog` crosses the previous ten-source boundary,
replaces the eleventh record, and checks wrong-index and checksum rejection
across reboot.

`dist/gaut-host test codegen-baseline` builds four programs and compares the measured
rows with the checked-in table. Gaut reads the generated ELF bytes, counts
instructions and evaluation-stack operations, and checks the stack limits
for `dist/gaut-host test direct-expression-lowering`. [Measurement source](tests/support/codegen_metrics.gaut)

`dist/gaut-host test capacity-baseline` checks the accepted and rejected sides of the current request, module, function,
local, fixed-memory, and output-image bounds. These are implementation and
platform capacities rather than new Gaut syntax; see `docs/PERFORMANCE.md`.
`dist/gaut-host test direct-expression-lowering` builds the current compiler source with
the retained compiler, verifies reduced stack traffic, and lets Gaut OS judge
nested arithmetic, memory, and call results from the generated code.
`dist/gaut-host test hex-literals` verifies decimal/hexadecimal byte equivalence, the full
64-bit range, malformed and overflow rejection, and a following decimal
recovery build.
`dist/gaut-host test local-slot-reuse` verifies that non-overlapping functions reuse fixed
local storage, caller values survive reachable callees, a 513-slot active call
chain and call cycles are rejected, and the resident compiler recovers.
`dist/gaut-host test unreachable-functions` verifies byte-identical clean/dead images,
forward and backward cross-module calls, moved structured control flow, the
256-function reachability boundary, and full validation of unreachable source.
`dist/gaut-host test staged-emission` verifies that a 105890-byte, two-module source with
two functions and a 5040-statement unreachable body produces the same 4096-byte
image as a clean `main`, while the ordinary 5039/5040 reachable output boundary and
compile-rejection recovery remain unchanged.
`dist/gaut-host test cell-lifecycle` verifies fixed-slot install, state versioning, remove,
same-slot generation reuse, stale-handle rejection, and success/failure/success
resident child reuse. `dist/gaut-host test cell-enforcement` verifies cross-cell access
rejection, protected code/tables/vectors/context/devices, non-executable data,
checked output buffers, target-state preservation, fresh installation, and
following execution in both physical slots.

`dist/gaut-host test cell-exchange` runs the counter, checks state lifetime and exchanges
requests between version 1 and version 2 cells in either direction.
`dist/gaut-host test cell-approval` checks three-party decisions, stale and altered
proposals and single application. `dist/gaut-host test gaut-shell` exercises interactive
commands through the same launcher used for batch input.
`dist/gaut-host test serial-framing` checks malformed-frame recovery, bounded reads into
byte buffers, delayed input, idle CPU use and termination on oversized frames.
`dist/gaut-host test build-rejection` verifies that the host build adapter accepts only the
documented page-framed artifact and never saves Gaut's rejection diagnostic as
an output file.

## Current files

- `gaut/compiler/`: readable self-hosted compiler source units
- `gaut/adapters/`: profile-selected Gaut platform modules
- `tools/host/`: Gaut source for the repository command-line tool
- `tests/cases/`: regression inputs and expected transcripts
- `dist/gaut-host`: retained Apple Silicon host executable
- `gaut/examples/`: language regression programs
- `dist/gaut.elf`: retained hosted AArch64 compiler for fixed-point rebuilds
- `dist/gaut-os.img`: retained freestanding compiler image
- `docs/GAUT-SPEC.md`: language semantics and grammar
- `docs/PRIMITIVES.tsv`: canonical value and memory primitives
- `docs/EFFECTS.tsv`: canonical platform effects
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
adapter. The emitter now retains one pending expression value in an existing
register and uses the previous evaluation stack only when that bounded contract
is insufficient. The compiler now assigns fixed local ranges from its acyclic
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
