# Native compiler and repository tools

## Native source files

Use `dist/gaut` on arm64 macOS and `dist/gaut-linux` on AArch64 Linux.

| Command | Behavior |
| --- | --- |
| `build INPUT OUTPUT [macos\|linux\|gaut-os\|child] [--incremental]` | Compile to the selected target. The default is the current OS. Publish the output after successful compilation, using a new inode in the output directory. The optional flag retains modules for the next build. |
| `run [INPUT [ARG ...]]` | Compile a native executable, run it with the supplied arguments and inherited environment, return its status, and remove the temporary executable. |
| `request INPUT` | Write the selected `child` source units to standard output as a binary profile 3, command 1 request. The guest compiles the source when it receives the request. |
| `workspace PROJECT [PROFILE [--incremental]]` | Send the selected modules as separate store frames. With a profile, the final request exports the full or incremental image. With no profile it runs the child as a test. `workspace PROJECT gaut-os selfhost` selects the resident fixed-point operation. |
| `--help` | Display command usage. |

A standalone compiler may be installed under the name `gaut` on either OS.
`run` uses a writable, executable `/tmp`. With `build`, the caller selects
the executable's destination directory.

## Project files

A single source file supplies the module `app`. For a multi-file program,
pass its directory or its `gaut.project` to `build` or `run`. A directory
selects the file named `gaut.project` immediately inside it. With no input,
`gaut run` uses the current directory. To pass arguments to that project,
write `gaut run . ARG ...`.

The [copy project](../gaut/examples/copy/gaut.project) shares its program,
file operations and syscall interface between both native targets.
Projects that list `native/sys.gaut` must also list `compiler/span.gaut`
as `span` for decimal diagnostics. This is a source dependency in the
manifest. The source language and target ABI are unchanged.

```text
[modules]
span = ../../compiler/span.gaut
app = copy.gaut
files = ../../native/files.gaut
sys = ../../native/sys.gaut

[targets.macos]
platform = ../../adapters/macos/native.gaut

[targets.linux]
platform = ../../adapters/linux/native.gaut
```

- `[modules]` contributes entries for every target. `[targets.NAME]`
  contributes entries when the requested output target is `NAME`. The
  accepted names are `macos`, `linux`, `gaut-os` and `child`. For example,
  a Linux build on macOS reads the Linux adapter.
- Entries take the form `module.name = path`. Relative paths start at the
  directory containing the project file. Write paths without quotes. Spaces,
  `#` and `=` inside a path are literal. Absolute paths are supported.
  Blank lines, surrounding spaces or tabs, and whole
  lines beginning with `#` after whitespace are ignored. LF and CRLF work.
- Selected entries reach the compiler in file order. A section can be
  reopened to place a target-specific module between common modules. Each
  selected module name must occur once. The compiler reports the path, line
  and name of a second active binding before trying to open its file.
  Bindings in different mutually exclusive targets can share a name.
  The compiler opens files in selected sections only. An unknown section,
  target or malformed entry fails the build.
- Declare text in a regular module such as `text = strings.gaut`. The file
  can contain `const hello = "Hello, Gaut!\n";`. Refer to the address as
  `text.hello` and the UTF-8 byte count as `text.hello.size`. The count
  excludes the terminating zero byte. The module name is your choice.

Keep shared helpers such as `span` in one `[modules]` section. Use the
same adapter name in each applicable target section, as in the copy project.
The selected units are explicit. The compiler does not search directories
or add a dependency on behalf of another source file.

The project file is limited to 16 KiB. Native `build` and `run` open each
selected source once and keep its bytes and origin in a separate process-owned
mapping. A build accepts 1–64 modules of up to 131072 source bytes each. Both
compiler passes and deferred call diagnostics use this snapshot. A subsequent
build opens the selected files again. The function, fixed-memory and generated
image limits still apply.

To run a multi-frame project on Gaut OS, use the repository launcher from its
checkout. The application can live anywhere. On Linux use `./dist/gaut-linux`
as the executable in these examples.

```text
./dist/gaut run /path/to/application
./dist/gaut run . boot --requests /tmp/application.flash workspace /path/to/application
```

The native `workspace PROJECT` command writes one bounded store request per
selected child module followed by a command `6` selection. The launcher appends
the shutdown request. Each stored source can contain up to 32680 bytes and
each module name up to 64 bytes. Opening the same flash replaces matching names.
The final selection checks source fingerprints and compiles only the names in
this project's manifest order. A mismatching or missing record rejects the
selection. The guest reports the original path, line and byte column for a bad
call. `gaut request PROJECT` continues to emit one inline child frame with a
131072-byte limit. [External project regression](../tests/cases/large-project.case)

```text
./dist/gaut build gaut/native /tmp/gaut-macos macos
./dist/gaut build gaut/native /tmp/gaut-linux linux
./dist/gaut build gaut /tmp/gaut-os.img gaut-os
./dist/gaut build gaut /tmp/gaut.elf linux
```

Existing `.units` files still accept `NAME<TAB>PATH`.
The eight earlier repository paths now each contain
a single `@project<TAB>TARGET<TAB>path/to/gaut.project` row. This form
selects the same source set as the original list, including when the caller
explicitly requests a different output profile. Edit the referenced project
to change its modules. Projects and forwarding paths require a native compiler
from the project-manifest release or later.

## macOS function imports

The native `build` and `run` commands accept one optional import file
under `[targets.macos]`. Here is a complete program that calls the system
clock and returns success when it reads a nonzero value.

`gaut.project`

```text
[targets.macos]
@imports = imports.gaut
app = main.gaut
```

`imports.gaut`

```gaut
const module = "api";
const ticks = "mach_absolute_time";
const ticks_abi = "w:";
```

`main.gaut`

```gaut
fn main() {
  return eq(api.ticks(), 0);
}
```

The macOS adapter reads ordinary Gaut string constants in declaration
order. The first constant, `module`, names the module of callable functions.
For each function, declare its native symbol without the Mach-O prefix
underscore, then its fixed signature with the same name followed by `_abi`.
The example exposes `api.ticks()` to the application. Only the adapter
interprets these names. They remain ordinary identifiers in Gaut modules.

The initial library is libSystem. A declaration such as
`const library_1 = "/usr/lib/libobjc.A.dylib";` selects an absolute dylib or
framework binary path for subsequent pairs. Number extra libraries in order
starting at 1. See the [AppKit example](../gaut/examples/window/imports.gaut).

The letter before the colon specifies the result. Each letter after it
consumes one Gaut word in source order. For example, `w:wwd` takes two
integer or address words and one binary64 bit pattern and returns a word.

| Letter | Apple arm64 convention | Input | Result |
| --- | --- | --- | --- |
| `w` | Integer or pointer | All 64 bits | All 64 bits |
| `i` | 32-bit integer | Low 32 bits | Low 32 bits, zero extended |
| `b` | Boolean | Low bit | Low bit |
| `d` | Double | Raw binary64 bits | Raw binary64 bits |
| `r` | Four consecutive doubles by value | Address of four aligned words | Unsupported |
| `v` | Void | Unsupported | Gaut result is zero |

The compiler accepts up to eight integer and eight floating-point argument
registers independently. A rectangle uses four floating-point registers.
Calls use the ordinary Gaut name and arity checks. With known block extents
the compiler also checks the first and last eight-byte reads of a rectangle.
The author must supply the exact native signature, valid pointers, storage
lifetimes and object ownership rules. An opaque `w` argument provides no
information about the bytes accessed or retained by a foreign function.
Native callbacks into Gaut, variadic calls, stack arguments, aggregate
results and imports of data symbols are unsupported.

The import file is limited to 16 KiB, 128 functions, eight additional
libraries and one of the 64 module slots. Use simple identifiers. Within
this file, the adapter reserves `module`, the `library_` prefix and the
`_abi` suffix. Gaut whitespace, comments and string escapes apply.
The additional library load commands together have 352 bytes of header
space, including each 24-byte command header, NUL-terminated path and
alignment to eight bytes. With any reachable import the compiler loads
every declared library, allowing a framework to register Objective-C
classes. Only reachable functions get code and bindings. Multiple signatures
of one library symbol share its pointer. Missing symbols are diagnosed by
the system loader at launch. If no import is reachable, the executable has
the ordinary layout.

The native compiler emits a Mach-O data page and chained fixups for
Apple Silicon macOS 12 or later. It writes the code signature itself.
No Swift or C compilation, assembly or external linking step is needed.
The selected native library or framework remains a runtime dependency.
An import project always receives a full build, including when
`--incremental` is supplied. The compiler neither reads nor updates its
module cache for that build. An inactive macOS section never opens the
import file. Host import metadata is unavailable to resident workspace
requests and cannot be forwarded to another output format.

[Headless checks](../tests/cases/macos-imports.case) ·
[Window and event loop](../gaut/examples/window/README.md)

## Incremental builds

Keep the same output path across edits. On macOS and Linux the native
compiler writes one `OUTPUT.gaut-cache` file after a successful build.
Each run prints `compile NAME` or `reuse NAME` on standard error, in
manifest order. The first build compiles every module. The following
commands produce independently comparable executables.

```text
gaut build /path/to/project ./app --incremental
gaut build /path/to/project ./app.full
cmp ./app ./app.full
```

Gaut reads the selected sources on every invocation and compares their exact
bytes, module name and position in the manifest. A match restores the
module's declarations and calls. The compiler
resolves the current graph, checks arities and lays out all reachable
functions. It copies the old machine code when the module's fixed addresses,
frame slots, reachable functions and call displacements still match. A
longer function can therefore cause another module to emit a new branch.
A changed module is reanalyzed. If its constants are unchanged, other
modules remain eligible for reuse. For example, changing a function body,
editing a comment or spelling 8 as 0x08 leaves the same constant records.
A change to the ordered declarations or their owning module names or positions
forces fresh analysis across the project, including earlier callers. With
static byte data, modules whose starting addresses move also emit fresh code
because references to those bytes are PC-relative.

The version 14 cache stores each module's function records at a file-relative
byte offset. Calls and fixed-block access records identify their caller within
that module. A new build assigns current project-wide function IDs even when an
earlier module gains a declaration. The first build with an older cache
compiles from source. Version 14 uses the eight-byte tag `GAUTIN14`.
A 64-bit mask at file offset 72 marks modules that declare constants in
manifest order, starting with bit zero. Offset 80 holds the byte length of
the ordered declaration records starting at file offset 270336. Each record
contains three words (name length in the low 32 bits and module index in
the high 32, value or static offset, byte count), the name, the decoded bytes
including their zero terminator if present, then zero padding to eight bytes.
Numeric constants have a byte count of zero. The compiler bounds-checks the
span and compares its bytes directly. The records contain no process pointers.
A project that exceeds the cache budget still builds without publishing a
partial cache.

Each 120-byte module header includes an offset and count for 32-byte access
records. The tag at offset 20 distinguishes calls and aligned accesses
(0) from byte transfers (1). Bit 3 marks uses inside a conditional or
loop. Bit 4 marks a store or input buffer that requires writable storage.
A zero spelling length on these records indicates a required width.
With a nonzero spelling length the records describe operands of one call.
Its arguments stay together even if a nested call finishes between them.
Slot 256 marks a call without known arguments. The origin identifies a
block, a signed parameter term, a base with one added or subtracted index,
a prior result or `0xffffffff` for a numeric constant. Origins 917505
through 983040 represent static storage of 1 through 65536 bytes,
including the final zero. Origin `0x300002` preserves read-only status
after an unknown displacement.
A zero-length spelling uses that origin in place of the old parameter
slot. The compiler validates both parameter positions against the owning
function's arity before replay. The last eight bytes preserve the full
word displacement or constant. A transfer with a parameter count stores
two adjacent records, count then address in file order. Both identify the
same function and source site.

Tag 2 records the function's return expression. Tags 3 and 4 record
the two operands of an operation waiting on a result, including a
branch join. These records have zero spelling length. In evaluation
order each call and each such operation produces one result, numbered
from zero within the function. Origins starting at `0xc0000000` encode
those numbers. Replay checks the owner, operation, operand pair and
reference to an earlier result before use. A cached caller keeps the
expression so changing a callee rechecks the access against its new
return value.

Version 12 can retain ownership when the exact offset is lost. Origin
`0x300000` denotes a local block in an expression or argument. Origins
`0x300100` through `0x3001ff` identify the owning parameter by its
zero-based position, checked against the function's arity. The compiler
determines expiration while resolving returns in callee-first order.
It never reads a cached verdict that an address has expired. A helper
that starts returning its own block can therefore invalidate a cached
reader even when the old and new offsets both fit.

When a load supplies the count for a symbolic buffer, one tag-1 access
with zero spelling length and width zero preserves the start and lifetime.
The actual transfer still uses the runtime count. A count that may be
resolved through a parameter or return keeps both records. A zero count
origin in a pair also denotes an unresolved count. In a deferred sum
either operand may have unknown origin zero when the other is a pending
result. In a deferred subtraction only the displacement may be unknown.
These forms use the existing 32-byte records.

An index with a stride other than one or minus one can refer to a
16-byte record by file offset. It contains the base, parameter slot
and full 64-bit multiplier. A zero base denotes a scaled scalar, such
as the count in a byte transfer. Each distinct record is saved once.
Replay checks the offset, alignment, fields and parameter slots, then
looks up the expression in the current compiler workspace. Cached
records can therefore be shared even when an earlier module changes
the order in which expressions are encountered.

The compiler checks both records before restoring that pair. It reconstructs
the requirements using the current callees before emitting any module.
Changing one argument or one offset can change the verdict without changing
the callee's signature or machine-code size. Caches through version 5
lack stride information. Version 6 uses the previous AArch64 address
selection rules. Version 7 predates direct comparison branches and
version 8 predates direct local destinations. Version 9 lacks the
loop literal records needed to reconstruct the current code layout.
Version 10 omits return expressions. Version 11 (`GAUTIN11`) lacks the
ownership and runtime-displacement information needed for lifetime checks.
Version 12 (`GAUTIN12`) predates module constants. Version 13 (`GAUTIN13`)
compared the entire source of each declaring module.

At offsets 112 and 116 each module header stores a 32-bit file offset
and count for the loop literal list. Each 16-byte entry holds the
source byte offset of an outer `while` within the module and the complete
64-bit value. The compiler checks the array bounds and alignment, the
source offsets, their order and the five-register limit before replay.
This lets it emit an unchanged caller again when a different module
moves a call target. The 64 headers still fit before the code at byte
8192. Each selected word uses 24 bytes in the compiler workspace.

Before replay the reader also checks the writer's record order. A cursor
advances over declarations, each unit's name and source, alignment padding,
calls, functions, access facts, optional scaled origins and loop records.
Each unit must start where the preceding one ends. The last loop array
must end at the file length. This catches misplaced records whose individual
spans would otherwise fit. The on-disk representation remains `GAUTIN14`.

The cache holds up to 4 MiB, including its tables, machine code and source.
A missing, damaged or incompatible cache starts a cold build. Changing
the target or compiler also starts a cold build. If the project outgrows
the cache, the compiler can still finish within its ordinary language
limits. A source error preserves the published executable and previous cache.

On Gaut OS, enter `rebuild` at the serial console or send an external
project through the launcher. The guest prints the module decisions before
the framed image. Use the same flash file across boots. The `workspace-export`
mode produces an independent full build of the selected sources.

```text
./dist/gaut run . boot --requests /tmp/app.flash incremental-build /path/to/project
./dist/gaut run . boot --requests /tmp/app.flash workspace-export /path/to/project
```

From the checkout, run `./dist/gaut run . test incremental-build` on macOS or
`./dist/gaut-linux run . test incremental-build` on Linux. The regression
stages an external project, edits one leaf and checks the module decisions
and every output byte. [Incremental build regression](../tests/cases/incremental-build.case)

The native front end reads files and starts processes through the selected
OS adapter. Gaut generates machine code, assembles ELF and Mach-O containers
and signs its own Mach-O output with a SHA-256 ad-hoc CodeDirectory. Linux
runs the static ELF directly. macOS loads the Mach-O with the system dyld and
libSystem. The release Apple Silicon kernel requires dynamic Mach-O loading
for ordinary native executables. The Linux and freestanding compiler paths
run without a dynamic loader. Individual source-file builds and execution
require only the selected OS and its Gaut compiler.
[Apple XNU executable loading](https://github.com/apple-oss-distributions/xnu/blob/main/bsd/kern/mach_loader.c#L1056-L1078)

## Build and diagnose an external application

The settings example has separate projects for the client, owner and approval
policy. Copy their directories and `exchange.gaut` into an application directory,
following the example's symlinks so the copies contain ordinary files. Keep the
native compiler and reference image from one release with its `dist/SHA256SUMS`.
To run the reference machine outside the checkout, build the repository driver
once from that revision with `./dist/gaut build . /path/to/app/dist/gaut-tools`.
On Linux, use `./dist/gaut-linux` for the compiler in these commands.
[Example sources](../os/examples/settings) · [Release checksums](../dist/SHA256SUMS)

From the application directory, build both child images and run the settings
test on a fresh flash file. The driver reads `dist/gaut-os.img` and uses the
installed compiler to select the manifest's child modules for each request.
The resident compiler builds those units with the settings exchange area
reserved, installs the owner and policy, and judges the client's return word.

```text
./dist/gaut build owner owner.img child
./dist/gaut build client client.img child
./dist/gaut-tools boot --service settings.flash settings-owner owner cell-approver approver settings-write client
```

Change `exchange.value()` to `exchange.value(value)` in the client's receipt
helper. The same client build returns status 2 and writes this line to stderr.

```text
client/receipt.gaut:5:24: module settings.receipt: wrong argument count for exchange.value (expected 0, got 1)
```

`build` and `run` report the opened path, one-based line and byte column of
the first character of the callee, and the calling module's manifest name.
LF starts a line, CRLF counts as one line break, and a tab occupies one byte.
For a qualified call the last dot separates the source unit and function.
For example, `missing source unit helper.io for helper.io.read` means the
selected project has no `helper.io` binding. Check the requested target,
the spelling and the manifest. With a matching unit and a missing function,
the message ends with `unknown function helper.io.read`. An unqualified
missing function also uses `unknown function NAME`. Arity errors include
the expected and supplied counts, including for forward references. Other invalid
source continues to use the general compiler diagnostic. A rejected build
preserves the previous output. Restore the zero-argument call, repeat the build
and run the same test to receive `gaut-os: test passed` for all three requests.

Invalid fixed-block loads, stores and byte transfers use the same
location prefix and point to the failing operation. For an error established
at a call with a known block argument, the position identifies the caller's
use of that function. The final message is `fixed-block access is out of
bounds`, `fixed-block access is misaligned for its width` or
`fixed-block access after return`. Columns
count bytes, so a multibyte UTF-8 character occupies multiple columns. Requests
without an opened project path retain the general compiler diagnostic.
[External application regression](../tests/cases/external-application.case)

## Repository automation

From the repository root, use `./dist/gaut run . verify` on macOS or
`./dist/gaut-linux run . verify` on Linux. Replace `verify` with any
repository command below.

| Repository command | Behavior |
| --- | --- |
| `run [SOURCE ...]` | Compile and run up to nine children in one Gaut OS boot. The default runs the two high-memory acceptance programs. |
| `run --shell [SOURCE ...]` | Preload sources and relay terminal or batch input to the guest. Direct serial-console operation is documented in [the OS contract](OS.md#gaut-shell). |
| `request MODE INPUT OUTPUT` | Write one binary request for a source, directory, stored name, terminal line or whole-catalog operation. |
| `boot STREAM` | Boot the reference machine with a binary stream. A dash selects standard input. |
| `boot --requests FLASH MODE INPUT [MODE INPUT ...]` | Encode the pairs, expand `workspace PROJECT` into module stores and a selection, append shutdown and boot once with the specified flash file. A following command can reopen the same disk. |
| `boot --service FLASH [MODE INPUT ...]` | Start the bounded settings deployment. With pairs, encode the requests and append operator shutdown. Without pairs, relay binary standard input directly to the UART. |
| `build IMAGE PROFILE SOURCE OUTPUT` | Exercise a particular resident compiler through QEMU and validate its reply before publishing an artifact. |
| `test [NAME]` | Run a named case or the complete case inventory. |
| `verify` | Check four SHA-256 entries, reproduce the retained artifacts, exercise the four build profiles, boot the default children and run every case. |
| `source-share [DIRECTORY\|--git]` | Count regular Gaut and Shell files. The default walks the four maintained source roots. A directory selects its tree. The optional Git mode uses Git's tracked and non-ignored file inventory. |

QEMU supplies the reference hardware during emulator tests. Gaut handles
directory traversal, file copies and comparisons, hashes, child-process CPU
sampling and cleanup. Only `source-share --git` requests Git. Set
`GAUT_OS_IMAGE` or `GAUT_WORKSPACE_FLASH` for individual guest sessions.
Release verification uses the retained image and its own temporary flash.

For source-bearing child run and test requests, a directory containing
`gaut.project` or the manifest file itself selects exactly its declared child
modules. Include the release's `exchange.gaut` under the module name `exchange`
when using the settings ABI. A loose source directory uses the existing
filename-to-module convention and the request mode's default adapters.

The [case index](../tests/cases/index) lists each required regression. Cases
contain tab-separated actions, serial requests, temporary artifacts and
expected bytes. The `console` action sends literal terminal input to the
guest. The idle case measures the emulator process before sending input.

The durable settings regressions use QEMU's built-in remote-debug protocol to
pause at flash accesses. The Gaut test runner sends the packets, checks the
watchpoint address and UART transcript, then kills the paused emulator. It
boots the release image again to check recovery and normal shutdown.
[Settings contract](OS.md#durable-settings-contract)

In the service case, `service CUT BUSY MARKER` numbers frames starting at 1.
Independent FIFO writers stop during the selected CUT frame. When the BUSY
cell emits MARKER, the runner submits the following healthy frame before
the stalled cell returns. It checks both verdicts and the final shutdown.


## Checked inputs in ordinary Gaut

List `span = path/to/gaut/compiler/span.gaut` once under `[modules]`.
The following helpers operate on caller-supplied storage.

- `span.parse(data, size, out)` reads at most `size` bytes. It requires a
  nonempty sequence of ASCII decimal digits representing a value from zero
  through 18446744073709551615. Leading zeros are allowed. No terminator is
  required. On success it stores one word in `out` and returns 1. On failure
  it returns 0 and leaves the output untouched. Provide readable input and
  an aligned, writable eight-byte result. The case runner and Disk CLI now
  use this routine. The older `span.number(cursor)` retains prefix parsing
  and wrapping arithmetic for callers that specifically want that behavior.
- `span.words(extent, offset, length)` requires the offset and length to be
  multiples of eight and checks that the byte range fits. The base must
  already be aligned. A zero-length range at an aligned end is valid.
  The caller still chooses the field and owns the storage lifetime.
  Use `span.contains` when unaligned byte spans are expected.

```gaut
const input = "42";

fn main() {
  memory result 8;
  let status = 1;
  if span.parse(input, input.size, result) {
    status = sub(load64(result), 42);
  }
  return status;
}
```
