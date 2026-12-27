# Gaut OS contract

## Current machine

- architecture: AArch64
- reference board: QEMU `virt`
- entry privilege: EL1 from QEMU direct-kernel boot
- RAM: 128 MiB beginning at `0x40000000`
- console: PL011 UART at `0x09000000`
- build input: command lines, multiline source, and checked binary requests over PL011
- network device: absent on the default board, two local ports on [virt-net](#local-ethernet)
- persistent workspace: optional 64 MiB backing file on the second CFI flash
  bank beginning at `0x04000000`
- general disk and filesystem: absent

QEMU is a replaceable hardware model, not part of Gaut semantics.

On NVIDIA's QBox virtual platform the Cortex-A57 boots the resident compiler
and runs isolated Gaut applications. The board's EL1 driver owns the NVDLA
registers and DMA buffers. An app can submit one INT8 convolution and receive
four output bytes through its cell exchange. A separate compact firmware
image serves the same layer directly over UART. [Board images and acceptance](NVDLA.md)

## Current compile-and-run flow

`dist/gaut-os.img` is the readable Gaut compiler built with external profile
`2`. The repository batch runner sends consecutive profile `3` child requests through PL011
serial input and terminates the bounded session with sixteen zero bytes. Each
request contains its profile ID, remaining payload length, command ID, and
command payload. An immediate build payload contains the source-unit count and
unpadded records of module-name length, source length, name bytes, and source
bytes. The retained sixteen-byte serial header therefore still tells the
low-power receiver exactly how many additional bytes to read.

The resident compiler:

1. clears its bounded RAM catalog and scans valid persistent records into it;
2. emits `gaut-os: ready`;
3. receives one complete serial request into its fixed source region;
4. reports the received request number;
5. parses Gaut and emits a raw AArch64 child image into its output region;
6. calls the Gaut module function `platform.run(address)`, whose QEMU adapter
   installs and resolves one fixed cell record around the lower
   `enter_image(address, tables)` operation, then removes it after return or fault;
7. restores its own runtime and repeats from the ready marker; and
8. on the zero terminator, requests
   machine shutdown through PSCI `SYSTEM_OFF`.

For a complete but invalid Gaut source request, `fail` writes the same canonical
21-byte diagnostic used by the hosted compiler and calls `host.exit(2)`. The
profile `2` adapter abandons the current call stack, branches to its preserved
entry anchor, rebuilds the compiler runtime registers, and emits `ready` again.
No second parser or diagnostic path exists for resident compilation.

The child acceptance programs are `os/examples/child1.gaut` and
`os/examples/child2.gaut`. A complete boot must emit exactly:

```text
gaut-os: ready
gaut-os: received 1
gaut-os: child 1
gaut-os: ready
gaut-os: received 2
gaut-os: child 2
gaut-os: ready
```

The guest path contains no Linux, libc, dynamic loader, Python, C, Rust, LLVM,
assembler, linker, or foreign runtime.

The repository build command sends a profile `1` or `2` compiler request to the resident Gaut
compiler and retains the artifact framed between its two ready markers. This
lets Gaut OS rebuild the split compiler through a byte-identical fixed point
using QEMU without booting a Linux guest.
The adapter accepts only a nonempty, at-most-262144-byte payload aligned to the
compiler's 4096-byte artifact frame. A Gaut diagnostic between ready markers is
therefore a failed build and never replaces the requested output file; the host
does not reinterpret the diagnostic or decide source validity.

A command `4` request compiles the same ordinary profile `3` Gaut source and
observes the word returned through `platform.run`. Gaut OS itself writes
`gaut-os: test passed` for zero and `gaut-os: test failed` for every nonzero
word. `test` and `assert` are not Gaut keywords, no test runtime is linked into
the child, and the host does not decide the result.

A command `5` request has the same source-unit payload as command `1` and is
valid only for profile `2`. The current supervisor retains the generated
compiler instead of writing it to serial, copies it into the generation arena,
and transfers control to it. The host supplies the same checked request once
more. The generated compiler builds the following generation into its ordinary
output buffer, calls `verification.images_differ`, and reports zero or nonzero
through the command `4` result protocol. The host neither extracts the two
images nor compares or hashes them to decide success.

A 24-byte command `6` selects every occupied source record in physical order.
The longer form selects named records in manifest order, checks their source
fingerprints, and supplies their original diagnostic paths. Both forms use the
same parser and forward-call resolver. Profile `3` executes and judges the
workspace. Profile `2` retains the compiler and compares its following
generation. Two 24-byte requests can reuse the same flash records across the
generated compiler handoff. [Selection wire format](GAUT-SPEC.md)

The QEMU process must exit by itself with status zero after the ready marker.
Manual interruption, a surviving emulator process, or measurable idle CPU use
after completion fails this contract.

## Resident memory contract

- the profile `2` supervisor owns `0x47f00000` through `0x47ffffff`;
- a profile `3` child owns `0x47e00000` through `0x47efffff`;
- a retained profile `2` generation owns `0x47d00000` through `0x47dfffff`;
- the supervisor output is copied into the selected code arena before execution;
- `enter_image` preserves the supervisor stack, local base, evaluation stack,
  return stack, and request cursor across the child call, and returns the
  child's `main()` word through the Gaut `platform.run` module function; and
- one child finishes before the next image replaces the output buffer.

The fixed-point handoff copies at most 262144 image bytes to `0x47d00000`.
The retained byte size and one stage word live immediately after that maximum
image region at `0x47d40000` and `0x47d40008`. The generated compiler executes
from the generation arena, reuses the fixed profile `2` supervisor arena, and
builds its following generation at `0x47f30000`. After comparing both sizes and
every byte it remains the resident supervisor. The stage word stays set for the
bounded boot, so another fixed-point request compares against the active
retained generation instead of overwriting its code.

The QEMU `platform` module owns the generation base and maximum image size as
ordinary zero-argument Gaut functions. `fixed_point` calls each once before any
copy or comparison loop, stores the returned words in locals, and derives the
metadata addresses from them. This keeps the machine layout behind the platform
boundary without global storage, new syntax, or per-byte function calls.

Profile-3 children execute at EL0 under MMU permissions. The same virtual data
arena maps to the selected slot's physical arena, and copied code is readable
and executable but not writable. Other cells, supervisor memory, translation
tables, vectors and devices are inaccessible to EL0. Data pages cannot execute.
The EL1 exception continuation uses a separate protected stack, never the top
of the child's arena. A fault returns the all-ones word, removes the cell record,
and leaves the serial supervisor ready for the following request.

A child can pass a quoted constant directly to `host.write`. When a child
has static bytes, the word at image offset 52 has high half `0x434e` and
low half equal to the packed byte count minus one. The payload starts at
offset 56. The platform supplies its exact virtual range alongside the data
arena for the active slot. One output buffer must stay within one range.
The compiler emits no header for children without a byte payload.

## Uniform cell lifecycle v0a

The common `cell` module uses caller-supplied fixed 32-byte records. A record
contains occupied state, a generation, a state version, and an image address.
Its handle packs an eight-bit slot with the generation, so removing and
reinstalling the same slot produces a different handle and rejects the previous
one. Installation starts state version `1`; explicit advancement increments it;
removal clears owned state while retaining the generation for the next reuse.

The QEMU adapter holds three such records. Ordinary `platform.run` uses slot 0. It installs the compiled image, resolves the handle, invokes the existing
`enter_image` effect, and removes the record after return or fault. The table
lookup and lifecycle occur only at install/run/return boundaries, not inside
the child program. Lifecycle v0a used no new effect; enforcement v0b adds one
irreducible CPU-entry effect while preserving the grammar and primitives.

The QEMU adapter maps one of the three physical slots for each entry.

| Region | Virtual address | Sender (slot 0) | Owner (slot 1) | Approver (slot 2) |
| --- | --- | --- | --- | --- |
| Code, 256 KiB | `0x47c00000` | `0x47c00000` | `0x47900000` | `0x47500000` |
| Data/runtime, 1 MiB | `0x47e00000` | `0x47e00000` | `0x47a00000` | `0x47600000` |

The platform supplies tables at `0x47800000`, vectors at `0x47805000`, output
buffer bounds at `0x47806000`, and a protected exception stack ending at
`0x47808000`. Three 32-byte supervisor cell records begin there. The following
32 bytes hold the approval requirement and one outstanding decision. These
records start zeroed at cold boot and survive compiler rejection and re-entry.
All are privileged-only. Normal serial execution selects slot 0;
`platform.run_slot` verifies the same path for slot 1. Compiler-generation
handoff continues through `call_image` with the original supervisor contract.
Installation clears the full 1 MiB data arena and replaces all 256 KiB of
code, including the tail zeroed by the compiler. Thus a shorter replacement
cannot read the previous image. This does not initialize function-local
regions on each function invocation.

Cell installation and compiler handoff copy ordinary RAM. When both addresses
are eight-byte aligned, `platform.copy_image` transfers complete words and
then the remaining bytes. Unaligned copies use byte accesses throughout.
The handoff copies only the compiled size. Device accesses keep the widths
and order written in their drivers.

Profile-3 `host.write` uses a CPU exception instead of direct device access.
The adapter checks the complete buffer against platform-supplied data bounds
before reading any byte; subtraction avoids address/length overflow. The
source spelling, returned byte count, and serial output stay unchanged.

## Bounded cell requests

In one resident boot, send a `cell-owner-v2` frame to compile and install the
owner in slot 1. Each `cell-request-v2` frame installs a sender in slot 0,
runs one synchronous exchange, then removes the sender. Each cell sees the
same virtual addresses in its private arena. The adapter copies message words
between these arenas while the cells are stopped.

| Version 2 region | Cell virtual address | Lifetime |
| --- | --- | --- |
| 32-byte message | `0x47e10000` | The adapter supplies input on entry. The active cell sets request or reply fields before returning. |
| 16-byte state | `0x47e10020` | Zeroed at installation, retained across entries of this generation, invalid on removal. |
| Ordinary fixed memory | From `0x47e10030` | Each declaration belongs to one function invocation. Up to 917456 bytes fit. |

Use `exchange.state()` to access the two state words. Use `exchange.status()`,
`target()`, `version()` and `value()` (all in the `exchange` module) to read the
message. The sender calls `exchange.request(owner, expected, payload)`. The
owner calls `exchange.reply(value)`. A validated replacement starts a fresh
generation at version 1 with cleared state. A rejected replacement source
leaves the installed owner available.

| Byte offset | Sender prepares | Owner handles | Sender receives |
| --- | --- | --- | --- |
| 0 | 0 | 0 | 1 accepted, 2 rejected |
| 8 | Advertised owner handle, writable as target | Validated handle | Requested handle |
| 16 | Advertised version, writable as expected version | Validated version | Advanced version, or 0 on rejection |
| 24 | One request word written by sender | Request word, overwritten with reply | One reply word, or 0 on rejection |

The sender's first `main()` prepares the request and returns zero to deliver it.
The adapter checks the target generation and expected version before entering
the owner. An absent owner advertises handle and version zero. A missing or
stale target, stale version, or exhausted version rejects delivery. Each
successful owner return consumes exactly one version, so a replay of the
accepted record cannot apply twice within that generation.

The owner changes its own state and returns zero to accept. A nonzero return
or access fault retires the owner, because its private state may already have
changed. The adapter re-enters the sender with the response. That return word
determines the serial test verdict. A failed receive leaves an accepted owner
change committed. A failed prepare skips delivery. In the development console
`host.exit` shuts down the guest. In the service deployment it fails the entry.

Commands 9 and 10 select this layout and accept ordinary profile-3 source
records. The client adapter occupies one of the 64 source-unit slots. Earlier frames (`cell-owner` / 7 and `cell-request` / 8) keep their
original layout, where the first fixed declaration locates the message. Both
formats exchange the same four words, so either side can upgrade first.
`tests/cases/cell-exchange.case` runs both combinations and the public counter example.

For command 10, the supervisor first asks the board-supplied
`devices.request(sender)` to handle its target. A zero return continues the
ordinary owner route above. On the NVDLA board the accelerator target takes a
cell-relative input span and returns a packed four-byte value or a status.
The OS calls the handler after the sender has returned to EL1 and before
re-entering it with the reply. Custom resident manifests using this
platform can select the default adapter with
`devices = .../gaut/adapters/gaut-os/devices.gaut` or supply their own
module. [NVDLA application interface](NVDLA.md#resident-application-interface)

### Consecutive sender requests

The Gaut OS supervisor can reuse its padded compiler output between two
successive command-10 dispatches. It compares the complete original frame
before normalizing the command word. Profile, lengths, command, module
order, names and every source byte must match. A request still goes through
frame decoding, fresh installation, both entry steps on successful prepare,
device or owner handling and retirement. Each exchange produces its own
reply. No sender memory, handle or reply is reused.

The supervisor stores the last successfully compiled frame in the first
131072 bytes of the idle incremental input bank at `0x46000000`. The output
remains at `0x47f30000`. A local byte count starts at zero on each compiler
entry, including diagnostic recovery. Another dispatched command invalidates
the match before any build or storage operation. Command 19 reloads the
input bank from flash and writes candidates from the separate second bank.
The sender path never modifies the candidate bank or writes flash. Profiles
without cache RAM compile each sender normally.
[Build counts and recovery](../tests/cases/sender-reuse.case)

## Local Ethernet

The [virt-net project](../os/boards/virt-net/gaut.project) selects a resident
Gaut OS compiler with two modern virtio-mmio network devices. Both live on
one single-CPU AArch64 `virt` machine. A QEMU hub connects the ports only
to each other. QEMU reports that the hub has no host network connection.

```text
./dist/gaut build os/boards/virt-net /tmp/virt-net.img gaut-os
./dist/gaut run . test ethernet
```

The regression builds the project with the retained guest compiler, boots
that output to build it again, compares the two files and boots the second
generation twice, once with delayed replies. A trusted console can submit command 10
cells using `exchange`, [`protocol`](../os/boards/virt-net/abi.gaut) and
[`link`](../os/boards/virt-net/client.gaut). Each call prepares one request.
Return zero from the first entry. Inspect the reply on the second entry.

| Request | Successful result |
| --- | --- |
| `link.send(port, frame, length)` | Transmit the supplied bytes. Raw TX accepts 1–1514 bytes, including short test frames. |
| `link.receive(port, frame, capacity)` | Copy one complete frame into the caller's window. Capacity is 1–1514 bytes. |
| `link.reflect(port)` | Swap the two six-byte addresses of a received frame and return it on the same port. |
| `link.try_receive(port, frame, capacity)` | Check the receive queue once and copy a ready frame using the same bounds. |

The version 1 target is `0x54454e`. The value word holds a byte offset
from the exchange record in bits 0–31, the count in 32–47, the operation
in 48–55 and port 0 or 1 in 56–63. Reflection uses zero offset and count.
The supervisor checks the whole window against the sender's 917504 bytes
and excludes the 48-byte prefix. A submitted window belongs to the cell
exchange across these two entries. On receive the supervisor initializes
exactly the returned bytes before re-entry. Errors preserve the window.
The cell must keep the window clear of other live storage. The [test
cell](../tests/fixtures/ethernet/frames.gaut) uses an unaligned window with
guards on both sides.

`exchange.status()` is 1 for success, 2 for an invalid request, 3 for a
dropped frame, 4 for an idle receive timeout, 5 for a device failure or
6 for an empty nonblocking receive.
`exchange.value()` is the Ethernet byte count on success and zero on error.
A receive waits up to two PL031 ticks. An empty port leaves its buffer posted
and preserves pending data on the other port. A failed transmit or an invalid
completion requires a device reset before the supervisor reuses DMA storage.

After device setup, `try_receive` checks the used index once. When the queue
is empty it returns control to the caller with the RX descriptor still posted.
The operator can run another cell before checking again. Two identical
polls install fresh senders and inspect the device twice. The Ethernet
regression receives 60 bytes on the first poll and reports empty on the
second. [Measured request cost](PERFORMANCE.md#consecutive-sender-requests)

| Port | MMIO base | RX page | TX page | MAC |
| --- | --- | --- | --- | --- |
| 0 | `0x0a003e00` | `0x47810000` | `0x47811000` | `52:54:00:00:00:01` |
| 1 | `0x0a003c00` | `0x47812000` | `0x47813000` | `52:54:00:00:00:02` |

The [board module](../os/boards/virt-net/board.gaut) keeps the ready word
at `0x47808200` and supplies four EL1-only pages. Each page contains one
descriptor at offset 0, an available ring at 16, a used ring at 24 and
packet storage at 64. The [driver](../os/drivers/virtio-net/driver.gaut)
checks the returned index, descriptor ID and length before reading a frame.
It accepts 26–1526 device bytes including the 12-byte virtio header.
Reflection lends the completed RX buffer to TX and reposts it only after
TX completes. The supervisor polls TX completion with a deadline and
operates with translation and data caches off during device I/O.
Ordering on a physical DMA bus requires its own
board validation. [Virtio 1.2, section 5.1](https://docs.oasis-open.org/virtio/virtio/v1.2/virtio-v1.2.html)

### Interrupt-driven receive

When a blocking receive finds a pending descriptor, the [board interrupt
handler](../os/boards/virt-net/interrupt.gaut) enables the selected port's
rising-edge interrupt (GICv2 ID 79 or 78) and arms PL031 (ID 34) for two
ticks. It temporarily masks the UART interrupt (ID 33) at the distributor.
Bytes already waiting in PL011 stay in its FIFO.

EL1 leaves IRQ exceptions masked. It clears the previous pending edge,
acknowledges the device and checks both the used ring and the timer before
calling `cpu.wait();`. An interrupt arriving between the check and sleep
remains pending. Every wake goes through the same checks. Completion,
timeout and device error all disable the selected interrupt, clear its
pending state, disarm the alarm and restore the UART interrupt.
[Wait effect](GAUT-SPEC.md#10-platform-boundary) · [CPU measurements](PERFORMANCE.md#blocking-ethernet-receive)

## Three-cell approval

Installing `cell-approver` (command 11) in slot 2 makes approval mandatory
for direct exchanges for the rest of the boot, including legacy senders and
replaced owners. The approver receives a copy of the validated owner handle,
version and proposed word in its private inbox. Its `main()` returns 1 to
approve or 0 to deny. A denial preserves both installed cells and the owner's
version. A different return word or a fault retires the approver and revokes
any outstanding decision. Requests then reject until a new approver is installed.

| Client request | Success receipt | Effect on the owner |
| --- | --- | --- |
| Direct (8 or 10) | Status 1, advanced version, owner's reply | Review and apply in one exchange when approval is required. |
| `cell-propose` (12) | Status 3, current version, proposed word | Record one approval. A valid new proposal supersedes the previous decision. |
| `cell-apply` (13) | Status 1, advanced version, owner's reply | Apply the exact approved owner generation, version and value once. |

Rejection returns status 2 and zeroes the version and reply. An altered apply
leaves the matching approval available. Every applied change and every
successful owner or approver replacement clears it. A rejected replacement
source leaves the installed service and decision available. The supervisor
uses the original proposal even if the approver edits its own copy. Authority
to install these cells belongs to the operator of the reference serial port.

## Gaut shell

The serial console accepts plain ASCII commands. Enter `store NAME`, then
the source lines and a line containing a single dot. CR, LF and CRLF end
lines. Backspace or DEL removes the last byte of the current line. A stored
source fits the existing 32680-byte payload and 64-byte module name bounds.
The operator can enter `run NAME`, `test`, `help` and `exit` directly.
`build` compiles the stored workspace to a freestanding image and sends
`gaut-os: image\n`, its eight-byte little-endian length, and the exact image
bytes. `rebuild` performs an incremental build and prints each module's
compile or reuse decision before the same image header. `selfhost` selects
the workspace fixed-point operation for a stored compiler. Use it twice to
judge successive generations. Binary commands 15 and 19 export full and
incremental images respectively. A profile selects the output target and an
optional ordered selection names the source records.

The resident compiler uses two 4 MiB supervisor buffers beginning at
`0x46000000` and `0x46400000`. The next 4 MiB, starting at `0x46800000`,
hold the current build's function records, pending calls, call edges and
traversal queue. The supervisor resets this area for each build. Child
page tables grant access to the child's own code and data only.
The reference adapter stores its latest
successful build cache in sectors 80–96 of the second CFI bank, beginning
at `0x05400000`. The adapter verifies the written payload and writes its
commit word last. The source catalog and durable settings occupy independent
sectors. A missing commit, a damaged cache or an older format causes a cold
build from the stored sources. A flash backing file retains this cache
across boots. The resident compiler uses the same
[GAUTIN14 records](HOST-TOOLS.md#incremental-builds) as the native compiler.
It checks cached callers against the current callees' block lifetimes
before publishing an image. Rejection preserves the last successful cache.

The optional repository terminal command preloads its source arguments and
sends text lines directly to the UART. At EOF it finishes a partial line and
sends the session terminator. An unfinished source upload is discarded.
Binary clients can still send a command line as profile-3 command 14, with
the exact line bytes after the command word. A trailing CR is accepted.
Names use the catalog's existing 1–64 byte rules. A blank command, an unknown
command or a missing name returns to ready. `run` reuses the named-source
operation and `test` uses the native workspace test. `exit` requests guest
shutdown. The command interpreter, lookup, compilation and verdict run in Gaut.

## Named source storage contract

The supervisor owns an 8192-byte RAM catalog with capacity for 64 fixed
112-byte entries. An occupied entry retains a name of at most 64 bytes, source
length, physical record index, format version, and checksum. A store uses
one reusable 32768-byte scratch record. Its trailing word identifies the destination slot. The adapter writes that record to the
matching name's existing sector or the first empty catalog slot.

For a named run or workspace build, the board adapter checks the sector header
and payload checksum and exposes a stable, read-only source span to the
compiler. The synchronous supervisor completes both parser passes and forward
call resolution before receiving another store. The compiler keeps one 48-byte
descriptor per selected module and reads its bytes directly from flash. An
inline build uses the same descriptors pointing into its serial frame.

Compile rejection restarts the resident entry and reconstructs the catalog by
scanning flash, so a valid stored source remains runnable after an invalid one
is rejected. Each catalog location owns one 256 KiB flash sector. The first
4096 bytes contain a versioned header with the physical index, exact
32768-byte payload size, and FNV-1a checksum; the remaining payload begins at
offset 4096. Gaut erases the sector, writes the eight payload blocks, and
commits the header block last. A missing, partial, wrongly indexed,
out-of-bounds, or checksum-mismatched record is absent from the next catalog.
Physical sector order determines the order of a whole-catalog build.

The repository boot command creates or attaches the exact 64 MiB backing file selected by
`GAUT_WORKSPACE_FLASH` and maps it as QEMU `pflash1`. The host does not parse,
repair, select, or judge source records. There is no allocator, general disk
format, filesystem, automatic dependency search, or second compiler path.

## Low-power wait contract

Profile `2` configures the PL011 receive and receive-timeout interrupts through
the QEMU `virt` GICv2 interface. `host.read` checks for a byte, clears a stale
interrupt, checks again, and executes `WFI` only while the receive FIFO remains
empty. Serial arrival wakes the CPU and the same canonical read continues.

A delayed-input acceptance run must remain at `gaut-os: ready` with no
measurable QEMU CPU use, then accept a request, run its child, return to ready,
and shut down through the existing zero terminator.

## Development console frame errors

The receiver checks capacity before storing the header and compares the
unsigned payload length with remaining bytes before computing the total.
The all-zero header requests shutdown. Any other complete frame shorter than
a command emits `gaut: invalid frame`, then `gaut-os: ready` at the next
known boundary. A workspace command with trailing bytes uses the ordinary
source diagnostic and recovers. A declaration exceeding the receiver capacity
emits the frame diagnostic and ends the session through PSCI. A truncated
in-range frame waits for its missing bytes because PL011 carries no EOF.
`tests/cases/serial-framing.case` checks the exact transcripts, idle wait and wake-up.

## Settings service availability contract

The operator selects the service deployment on the single-core AArch64 QEMU
`virt` board with `boot --service FLASH`. The supervisor serves binary
requests in order. A complete frame can queue while a cell is running.
After a writer disconnects mid-frame, its replacement waits for the next
`gaut-os: ready` before sending. Possession of the serial port grants operator
access, including installation and the sixteen-byte shutdown request.
[Installed releases, operator access and rollback](SETTINGS-RELEASE.md)

Once the first byte arrives, the guest gives the entire header and payload
two board-clock seconds to arrive. It discards a partial frame, reports
`gaut: invalid frame` and returns to ready. Idle time before the first byte is
unlimited. An oversized declaration drains to its end or to the same deadline,
using a bounded discard buffer. The port owner serializes writers and
discards the disconnected writer's unsent tail. The wire format carries no
client identifier.

Each entry into a service cell has a one-second execution budget. The board
interrupts an entry that overruns its budget and returns a failure to the
supervisor. An application's `host.exit` also ends that entry with a failure.
A failed sender can be replaced at the next request. A failed owner or
approver follows the existing retirement and reinstallation rules. Each
accepted settings write retains the commit and retry semantics below.
Compilation, flash I/O and host scheduling have separate costs from cell time.

The launcher selects this board policy with the privileged configuration
word at `0x47808104` and selects QEMU's virtual clock for the PL031 RTC.
The platform copies the normalized service flag into the privileged cell
table at offset `0x6010`, just after the checked output-buffer bounds.
Its alarm drives GICv2 interrupt 34. While a cell runs, UART interrupt 33
is masked and a dedicated lower-EL IRQ vector unwinds its protected entry.
The checked output loop observes the same alarm during a supervisor call.
Frame reception keeps IRQs masked at EL1 and uses `WFI` to wait for either
input or the alarm. Each frame and each cell entry disarms its own alarm
before the next operation.
[QEMU PL031](https://github.com/qemu/qemu/blob/master/hw/rtc/pl031.c) · [Service acceptance test](../tests/cases/service-availability.case)

## Current limitations

The interactive development console waits for unfinished input and gives a
child an unlimited execution budget. The service serializes requests and
retires stalled cells. Interleaved writers require arbitration by the port
owner. The operator retains control over installation and shutdown.
The catalog holds up to 64 records of 32680 source bytes each. Individual
serial frames have a 131072-byte limit. The current CFI adapter assumes the documented QEMU `virt` flash address, bank
width, sector size, and buffered-write contract.

## Durable settings contract

A single local setting has logical target 1 and begins at version 1 with a zero
value. An approved write commits the owner's two state words and its reply.
A read returns that reply and the current version. The sender uses the ordinary
48-byte version 2 exchange ABI. The reference board exposes this service when
a writable 64 MiB backing file is attached as its second CFI flash bank.

| Profile-3 command | Request and result |
| --- | --- |
| `settings-owner` (16) | Install the supplied owner in slot 1. Restore both state words and the committed version. |
| `settings-write` (17) | The sender calls `exchange.request(1, id, payload)`. For a fresh ID the installed approver must return 1 and the installed owner must accept. Success returns status 1, version `id + 1` and the owner's committed reply. |
| `settings-read` (18) | A sender addresses target 1. The supervisor returns status 1, the current version and the committed reply. |

The request ID is the expected version. A client keeps the same ID and payload
across retries. Repeating the most recent committed pair returns the same
receipt without invoking the owner or approver. A conflicting payload, an
older or skipped ID, and a write that would wrap the version all reject with
status 2 and zero version and reply. Two callers using the same ID share one
request identity. A new change needs the next ID. Reads and the most recent
receipt remain available before the operator reinstalls the cells after a
reboot. Fresh writes need both cells. The earlier volatile request commands
reject writes to a settings owner. If the owner fails or the flash reports a
write error, its installation is retired. Reinstallation recovers committed state.

### Commit and recovery

The source catalog occupies flash sectors 0 through 63. Settings alternate
between sectors 64 and 65, starting with sector 64 for ID 1. Each is 256 KiB.
The record body at byte 4096 holds the request ID, payload, first and second
owner state words, reply and an FNV-1a checksum over the preceding 40 bytes.
All six are little-endian 64-bit words. The commit marker `GST1` occupies four bytes
at offset 512, in a separate backing-file sector from the body.

The supervisor erases the inactive sector, writes and reads back each word,
then verifies the body checksum. Programming the marker commits the record.
The guest checks the marker and record before delivering the receipt. A cold
boot reads the valid record with the highest ID whose sector matches its
parity. An interrupted first write can recover the initial empty setting.
During a subsequent write the preceding committed copy stays available.
Durability covers the setting, its receipt and the two state words. Owner code
that performs external I/O is responsible for the effects of that I/O.

The reference launcher uses a write-through raw flash drive. When attaching
it, the launcher sets the privileged board configuration word at `0x47808100`
to 1 using QEMU's generic loader. A zero configuration word disables the
settings service on anonymous flash. Source and application requests arrive
over the UART. The guest selects the record and judges each request.

The power-cut case boots the retained image, pauses on actual flash accesses
using QEMU's built-in debugger, kills the paused emulator, and opens the same
disk in a new machine. It checks the last acknowledged value during a partial
write and the new value after commit but before the reply. An accumulating
owner makes a second application observable. The requests case also cuts
power after the example owner acknowledges 7 and while it is writing 9.
Both recovery sequences finish with guest-requested shutdown. These tests
interrupt the virtual machine while the host and its storage stay powered.
[Power-cut case](../tests/cases/settings-power.case) · [Requests case](../tests/cases/settings-requests.case)
