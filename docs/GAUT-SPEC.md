# Gaut specification - 0.6

Gaut is the one semantic layer shared by the compiler, future kernel, and
later frontends. It is deliberately small, unsafe, and direct.

The 0.6 grammar, word semantics, primitive inventory and platform-effect
inventory are frozen. The first public release of this baseline is v0.6.0.

## 1. One behavior, one primitive

Each observable raw behavior has exactly one primitive ID, one spelling, one
semantic definition, and one lowering function per target.

- No aliases or overloads.
- No hidden macro expansion or compiler-known library helpers.
- No alternative fast path outside the same primitive lowering.
- Derived behavior is ordinary Gaut source.
- A build profile may supply ordinary Gaut source modules that adapt the
  selected machine boundary.

## 2. Not built yet

- signed integers
- source-level type declarations
- separate boolean, byte, pointer, slice, array, structure, enum, or string
  value types
- ownership, garbage collection, exceptions, or hidden bounds checks
- infix precedence, implicit conversions, generics, macros, optimizers, or
  multiple calling conventions

A feature is added only after a compiler or OS program demonstrates that the
existing primitives cannot express a required behavior clearly and correctly.

## 3. Readability is a semantic requirement

The maintained compiler and OS source must expose names and tree structure. A
reader must not have to simulate the data stack or decode numbered slots to
understand an assignment or call.

Gaut uses explicitly terminated statements, braced blocks, and call-shaped
expressions. Whitespace, including line breaks, never changes program meaning.
There is no infix expression parser, operator precedence, indentation
semantics, shorthand, or implicit call syntax.

```text
fn sum(limit) {
  let total = 0;
  let i = 1;

  while lt(i, limit) {
    total = add(total, i);
    i = add(i, 1);
  }

  return total;
}
```

Names replace numbered storage and every operation's arguments are visible at
its use site.

## 4. Lexical format

Source outside quoted bytes is ASCII, including comments. Space, tab, LF, and CR are
equivalent whitespace and separate tokens. A `#` begins a comment through LF
or end of file outside a quoted literal.

- A decimal literal is one or more digits from `0` through `9`.
- A hexadecimal literal starts with lowercase `0x` and contains one or more
  lowercase digits from `0` through `9` or `a` through `f`.
- A name starts with an ASCII letter or underscore and continues with ASCII
  letters, digits, underscore, or dot.
- Punctuation is limited to `(`, `)`, `{`, `}`, `,`, `;`, and `=`.

Whitespace is ignored outside tokens; indentation and line breaks have no
meaning. Decimal and hexadecimal literals produce the same `word`; the notation
does not select a type. A value above the maximum 64-bit unsigned word or any
malformed literal is rejected rather than truncated. Uppercase `0X` and `A-F`
are not alternative spellings.

A double quote opens a byte literal only in a constant initializer. Its
contents must be valid UTF-8. Unescaped ASCII control bytes (0–31 and 127),
embedded zero, invalid encodings and unterminated literals are errors.
The five escapes are `\n`, `\r`, `\t`, `\"` and `\\` for LF, CR,
tab, double quote and backslash respectively. Spaces and `#` are data.

## 5. The only runtime type

```text
word = unsigned 64-bit value
```

Every parameter, local, return value, address, comparison result, and loaded
value is one `word`. Source contains no type annotations because there is no
second value type to select.

- Arithmetic wraps modulo 2^64.
- Comparisons return exactly zero or one.
- Zero is false; every nonzero word is true.
- Addresses are words interpreted as byte addresses by memory primitives.
- Address validity and alignment are programmer obligations.
- Allocation and conversion never happen implicitly.

The compiler still distinguishes name categories at compile time. A value
name, constant name, fixed-memory name, function name, primitive name, and effect name
cannot be redeclared or used in a position that requires another category.
This is name and arity validation, not a source-visible type system.

Gaut is intentionally unsafe. A new type is proposed only with a concrete
compiler or kernel failure that it prevents.

## 6. Canonical grammar and small-parser boundary

The grammar below is the entire maintained source surface for 0.6.

```text
unit       := constant+ function* | function+
constant   := "const" name "=" (literal | quoted-bytes) ";"
extent     := literal | name
function   := "fn" name "(" parameters? ")" function-body
parameters := name ("," name)*
function-body := "{" statement* "return" expression ";" "}"
block      := "{" statement* "}"

statement  := "let" name "=" expression ";"
            | name "=" expression ";"
            | "memory" name extent ";"
            | "drop" expression ";"
            | call ";"
            | "if" expression block ("else" block)?
            | "while" expression block

expression := literal
            | name
            | call
call       := name "(" arguments? ")"
arguments  := expression ("," expression)*
```

The lexer recognizes a name, unsigned literal, opening quote, left/right
parenthesis, left/right brace, comma, equals, semicolon and end-of-file.
The declaration reader consumes quoted bytes. Keywords are ordinary names
interpreted by position. Expression parsing still uses one token of
lookahead for literal, name or call.

`let` introduces one initialized local. Plain assignment changes an existing
local. Parameters and locals share one namespace; shadowing, redeclaration, and
assignment before declaration are errors.

Every function ends with exactly one `return` and returns one word. `return`
is not a general statement and therefore cannot occur inside `if`, `while`, or
another nested block. Early return, void functions, and recursion are outside
0.6. Calls may name functions declared later in the same build request.
Every call must resolve after all source units are parsed and must match
parameter count. A direct or indirect call cycle is rejected.

Arguments evaluate left to right exactly once. A call whose inventory entry
has zero outputs is legal only as a `call ";"` statement and cannot appear
inside an expression. A call with one output must be consumed by an expression,
assignment, return, condition, or explicit `drop`; it is an error to use it as
a bare statement.

### 6.1 Named source units

A build request contains one or more externally named source units. Each unit
uses the grammar above and must contain at least one declaration. Source
does not contain `module` or `import` declarations.

- A module name is one or more ordinary name segments separated by dots.
- A function declaration name contains no dot.
- An unqualified call such as `answer()` resolves in the current module.
- A qualified call such as `math.vector.answer()` resolves `answer` in module
  `math.vector`; the last dot separates module and function.
- Equal function names in different modules are distinct.
- Duplicate module names, duplicate functions within one module, unresolved
  calls, and more than one `main()` are errors.
- One parameterless `main()` across the whole build request is required.

A filesystem adapter may remove the final `.gaut` suffix from a path relative
to its source root and replace path separators with dots. Therefore
`browser/render/html.gaut` becomes module `browser.render.html`. Filesystem
paths are adapter input, not Gaut syntax or compiler behavior. The native
compiler takes explicit module names and paths from the
[project file](HOST-TOOLS.md#project-files) and supplies the selected units
in the same build-request format.

### 6.2 Module constants

```gaut
const stdout = 1;
const greeting = "안녕, Gaut!\n";

fn main() {
  drop host.write(stdout, greeting, greeting.size);
  return 0;
}
```

Declare constants before the first function. An initializer is a single
unsigned literal or quoted byte sequence. No expression is evaluated and
no initializer runs at startup. The declaration name is one segment.
It must be distinct from canonical names and from every other constant,
function, parameter, local or fixed block in the same module. Assignment
to a constant and calling it as a function are errors. A module may consist
entirely of constants. Declaration order between modules has no effect on
name resolution. An unqualified reference selects the current module.
A qualified reference such as `ui.labels.greeting` selects module
`ui.labels`. Ambiguous uses of a qualified name and a byte length are errors.

- An unsigned constant has exactly the meaning of its literal. It can also
  supply a positive fixed-memory extent.
- A quoted constant is a word containing the byte address of static,
  read-only storage. Its bytes remain live for the lifetime of the image.
  Each declaration contributes its decoded UTF-8 bytes followed by one zero.
  The suffix `.size` gives the byte count excluding that zero. For the
  example above, the count is 14. An empty literal occupies one byte and
  has size zero. The size can be used wherever a numeric constant is legal
  in a function. Numeric constants have no size suffix.
- The compiler rejects writes through known static addresses, including
  stores and input buffers, and checks known spans including the terminator.
  The ordinary limits on static analysis apply to aliases, conditional calls
  and computed addresses. Maintaining valid addresses, alignment and read-only
  access remains the programmer's responsibility. Only byte alignment is
  guaranteed. Copy bytes into explicit `memory` for mutable storage.

The current compiler packs at most 65536 bytes per build including terminators
in declaration order. AArch64 uses a PC-relative address in the image.
There is no per-call allocation. The ordinary image and source limits apply.
The project reader handles these modules in the same way as functions.
The [primitive inventory](PRIMITIVES.gaut) and [effect inventory](EFFECTS.gaut)
use these declarations and ordinary calls to emit their rows.

## 7. Canonical value primitives

Each name below has one arity, one meaning, and one primitive ID.
`PRIMITIVES.gaut` is the machine-readable authoritative inventory. Compiler
dispatch, lowering coverage, and conformance coverage must be checked against
that file; a backend must not maintain a second handwritten inventory.

```text
add a b      wrapping addition
sub a b      wrapping subtraction
mul a b      low 64 bits of multiplication
bitand a b   bitwise AND
bitor a b    bitwise OR
bitxor a b   bitwise XOR
shl a n      shift left by (n bitand 63)
shr a n      unsigned shift right by (n bitand 63)
eq a b       one when equal, otherwise zero
lt a b       one when a is unsigned-less-than b, otherwise zero
```

There is no primitive division, remainder, not-equal, greater-than,
less-or-equal, or greater-or-equal. Such behavior begins as an ordinary Gaut
function composed from the canonical primitives. The compiler never
recognizes that helper as special.

There are no source-visible `dup`, `swap`, `over`, local-slot, register, or
stack operations. Evaluation storage is an implementation detail, not work the
human author must simulate.

## 8. Canonical memory primitives

`memory name extent;` declares one fixed byte region. Its size is a positive
compile-time constant. The compiler aligns the region's base to eight
bytes and decides its physical placement; no allocator is called at runtime.

- The name evaluates to the region's base byte address but cannot be assigned.
- The declaration is visible from its source position to the end of the
  function, including later nested blocks; there is no shadowing.
- Each function invocation has a fresh logical region. Its bytes are
  uninitialized, and reading a byte not written during that invocation
  violates the program contract.
- The address becomes invalid when the invocation returns. Retaining or using
  it afterward violates the program contract.
- A declaration inside a repeated or conditional block still denotes the one
  statically allocated region for that function invocation. Entering the block
  does not allocate or initialize it.
- A zero size, a region larger than the target limit, or total fixed storage
  beyond the target limit is a compile error.

A platform may also provide addresses with a documented lifetime. For example,
the Gaut OS cell exchange ABI supplies initialized input on each entry and a
private 16-byte state area valid from installation through removal. Programs
obtain these addresses from the supplied `exchange` module. Ordinary `memory`
declarations in the same program follow the invocation rules above.

```text
load8 address
load32 address
load64 address
store8 value address
store32 value address
store64 value address
```

The three widths are different observable behaviors, not aliases. They are
already justified by source parsing, 32-bit instruction/MMIO emission, and
64-bit machine values.

Every Gaut memory access is ordered and observable. A compiler must not
remove, duplicate, merge, or move it across another memory or target effect.
The same primitive therefore serves RAM and device access through one lowering
path. Reorderable ordinary memory is not introduced yet.

Stores keep the low 8, 32, or 64 bits. Loads zero-extend 8- and 32-bit values.
Misaligned or invalid addresses violate the Gaut program contract and may
produce a target fault; no hidden check is inserted.

For a named fixed block, the compiler checks a load or store when the
address expression identifies that block and a constant byte offset. A bare
block starts at offset zero. Nested `add` and `sub` of literals compute
word constants. Adding a constant on either side of a block address or
subtracting a constant from it preserves the block and updates the offset
modulo 2^64. The entire access width must fit inside the declared size and
the offset must be aligned to the width. Bounds take priority over alignment.
Computing an end address is allowed. A scalar initialized or assigned from a
known block address or word constant carries that information until its next
assignment. At an `if` join, the compiler retains an offset and extent only
when both paths agree, including the path which skips a branch. Equal
extents and offsets suffice even when the two blocks have different names.
Before checking a `while` condition or body, it forgets the incoming values
of scalars assigned anywhere in the body. A definite assignment can establish
a value again within the body. The loop exit also includes the path with
zero iterations. Calls preserve the caller's scalars.

A parameter can carry an address relative to the caller's block. The compiler
records unconditional reads and writes at constant offsets from that parameter.
Passing the parameter on to another function at a constant offset carries the
same requirements back through the resolved, acyclic call graph. Each call
with a known fixed-block argument must satisfy every required byte range and
alignment. Diagnostics point to that call. Adding or subtracting a constant
can bring an end address back inside its block before an access.

The address may also combine two parameters with `add` or subtract an
index parameter from a base with `sub`. A function can supply its own
fixed block and take just the index. The compiler substitutes arguments
from the same call, including constant displacements and aliases, until
the result identifies a block and a constant byte offset. Width and
alignment apply to the resulting address. For example, `load32(add(p, i))`
can read the last four bytes of an eight-byte block when the arguments
are its base plus one and the index three. An index of four would put
the last byte outside the block. These rules also apply when the
computed address is passed on to a helper.

The index may be multiplied on either side by a constant word, or
shifted left by a constant count. These operations apply to the index
and its existing displacement. For instance, `mul(add(i, 1), 3)`
contributes `3 * i + 3` bytes. Products and additions wrap as words.
The low six bits of a shift count select the power of two. Scales
can compose through unconditional calls. With a 16-byte block,
`load64(add(p, shl(i, 3)))` accepts index one and rejects index two.
Multiplication by a runtime stride still requires explicit validation.

When a function returns a known constant or a supported expression of
its parameters, the caller substitutes the arguments from that call.
This applies through forward references, module boundaries and aliases.
Two separately computed results at a branch join can agree after
substitution. The same arithmetic rules apply to returned addresses,
indices and transfer counts. For example, with the following helper an
eight-byte block may supply the end address to a caller.

```gaut
fn end(p) { return add(p, 8); }

fn main() {
  memory block 8;
  let edge = end(block);
  store8(42, sub(edge, 1));
  return load8(sub(edge, 1));
}
```

The example returns 42. Replacing the last expression with `load8(edge)`
is a compile error at the load. The caller owns `block` throughout both
calls. A helper can also return a word read from its own live block.

When the compiler can establish that the invocation owning a block
has returned, it rejects a load, store, `host.read` or `host.write` using
that address. The diagnostic identifies the access or the call that
establishes the violation. For example, the following load is invalid
even though all eight bytes fit the original declaration.

```gaut
fn main() {
  return load64(make());
}

fn make() {
  memory block 8;
  store64(42, block);
  return block;
}
```

The check follows returned addresses through aliases and forwarding
calls across modules. Returning a parameter preserves its caller's
ownership. An unknown byte displacement can lose the exact range while
preserving the owner. At a branch join, two expired addresses remain
expired. If one path supplies a local block and the other an expired
block, both have expired once this function returns. A transfer still
requires a live buffer when its count is zero or known only at runtime.
These are compile-time checks. The program contract also applies when
the compiler cannot establish ownership, for example after storing an
address in memory and loading it back.

An access or forwarding call inside a conditional or loop body does not
impose an unconditional requirement on its function's parameters. The
caller must validate any unresolved range or lifetime, including accesses
through raw addresses and indices loaded at runtime.

The same block and offset rules apply to `host.read` and `host.write`.
A transfer may start at any byte through the end of a live block. The
compiler rejects a known offset greater than the block size even when
the count is only available at runtime. The count must fit in the
remaining bytes. At the end of a block only a count of zero fits. Even
an empty transfer evaluates its arguments and invokes the selected adapter.
An unconditional transfer carries this requirement back through callers
even when the address and count arrive in different parameters. Each
call supplies its own arguments. Constant additions and subtractions on
either parameter wrap as words before the range check. The compiler checks
the start as soon as the fixed range is known and checks the entire
transfer when the count is also known. A callee can supply its own
block. A constant multiplication or left shift can scale the count.
The count and address may use different scales. Both wrap as words
before the compiler compares the count with the remaining block size.
For example, passing an eight-byte block and `9` to
`send(base, count)` is invalid if it always
executes `host.write(1, base, count)`. With the same block,
`host.write(1, add(base, 9), load8(base))` fails for every possible
count. At offset eight the caller must ensure a runtime count is zero.
These checks emit no instructions and preserve the order of effects.

For a buffer whose length arrives at runtime, a project can include
the ordinary Gaut module `span = path/to/span.gaut`. Its function
`span.contains(extent, offset, length)` returns one if the entire
byte range fits and zero otherwise. All three arguments are unsigned
words. A zero-length range fits at the end. The function only compares
words. The caller supplies the actual extent of live storage and the
length of the intended access. After a successful check, the caller
forms the address explicitly. Wider accesses also require alignment.

```gaut
fn byte_or_zero(base, extent, offset) {
  let value = 0;
  if span.contains(extent, offset, 1) { value = load8(add(base, offset)); }
  return value;
}
```

[Range predicate](../gaut/compiler/span.gaut)

## 9. Control and function behavior

`if` evaluates its condition once and executes exactly one explicit branch.
`while` evaluates its condition before every iteration. There are no labels,
numeric branches, fallthrough cases, or second control-flow representation.

Each function invocation receives fresh storage for its parameters and locals.
The backend may assign the same physical slot range to functions that cannot be
active together. Every caller and reachable callee receive disjoint ranges, so
this compile-time reuse changes neither value lifetime nor call behavior. Slot
selection is not source syntax and adds no runtime allocation or release step.
The AArch64 backend may keep scalar parameters and locals in registers across
loop iterations and function calls. It may also retain expression operands in
temporary registers. Each use of a local on the right of an assignment
reads its value before the assignment, even across nested calls. The final
operation may write its result directly to that local's register.
Operands are evaluated left to right. An explicit load
observes memory at that point, including when a later operand calls a function
that writes to the same address. Calls preserve pending values, and each branch
executes the memory accesses and platform effects of its selected path in order.
The backend has one calling convention. Stack underflow cannot be a source
concept because the maintained language has expression arity; arity mismatch
is rejected before emission.

`main` has no parameters and returns one word as the bootstrap-host status. A
freestanding target supplies a separate, explicit entry adapter.

## 10. Platform boundary

Platform effects are outside the canonical value primitive set and are legal
only for the selected platform. Trap numbers and device addresses are backend
data, never implicit source behavior.

Platform selection is not Gaut syntax. `target`, platform names, ABI names,
container names, and board names are never keywords or canonical source names.
Identical source bytes may be submitted with different external build profiles
without changing the source or parser.

The compiler consumes one binary request. The first twenty-four bytes are:

```text
offset  size  meaning
0       8     little-endian build profile ID
8       8     little-endian bytes following this sixteen-byte serial header
16      8     little-endian command ID
```

Command `1` builds immediately. It is followed by an eight-byte source-unit
count and that many unpadded source-unit records. The payload length includes
the command, source-unit count, and every record:

```text
offset  size  meaning
0       8     little-endian module-name byte length
8       8     little-endian source byte length
16      N     exact ASCII module-name bytes
16+N    M     exact Gaut source bytes
```

Command `2` is valid only for profile `3` and stores exactly one source-unit
record without compiling it. Command `3` is valid only for profile `3` and is
followed by an eight-byte module-name length and the exact name bytes. It finds
the stored source, validates the record and runs the module. Command
`4` is valid only for profile `3` and carries the same source-unit payload as
command `1`. The supervisor compiles and runs it through the same path, treats
the returned `main()` word as a test result, and emits one result record: zero
passes and every nonzero word fails. Command `5` is valid only for profile `2`
and also carries the command `1` source-unit payload. It retains the generated
compiler, transfers control to it, and has that compiler build and compare the
following generation before emitting the same test result record. Command `6`
selects stored modules. A 24-byte request selects the entire catalog in physical
order. A longer request carries a little-endian count (1–64) followed by one
unpadded record for each selected module in project order. Each record contains
a u64 name length, a u64 origin length, the name, a little-endian u64 FNV-1a
fingerprint of the exact source bytes, and the original path bytes. The origin
length includes the eight fingerprint bytes and 1–1023 path bytes. The receiver
checks each named source against its fingerprint before parsing. Profile `3`
runs the result as a test. Profile `2` builds and compares compiler generations.
Other profiles reject command `6`. Profile-3 commands `7` (install or replace an owner) and `8` (run a
requesting cell) carry the command `1` source-unit payload. The resident
supervisor uses the four-word exchange record documented in `docs/OS.md`.
Commands `9` and `10` select the version 2 owner and sender ABI. Commands
`11`, `12` and `13` install an approver, propose a value and apply an approved
value. All five carry the same profile-3 source-unit payload. Both compiler
passes start ordinary fixed storage after a 48-byte platform prefix. The
framer supplies the ordinary Gaut module `exchange` for these builds.
The profile-2 board can bind a supervisor handler to a command-10 target.
The NVDLA board supplies its interface version and packet layout through
ordinary Gaut modules. [Resident device interface](NVDLA.md#resident-application-interface)
Profile-3 command `14` carries one command line for the resident shell.
Command `15` compiles stored sources for the requested profile and writes
`gaut-os: image\n`, an eight-byte little-endian size, and that many image bytes.
Command `19` uses the same protocol and prints one `compile NAME\n` or
`reuse NAME\n` line per module before the image header. Both accept profiles
1–4 and the ordered selection payload of command `6`. An empty payload
after the command word selects the entire catalog in slot order.
Profile-3 commands `16`, `17` and `18` install a durable settings owner,
write and read. They carry the same named source payload and reserve the
same 48-byte prefix as the version 2 exchange. The serial console also
accepts plain commands and multiline source.
[Durable settings](OS.md#durable-settings-contract) · [Console protocol](OS.md#gaut-shell) · [Cell approval protocol](OS.md#three-cell-approval)

Profile `1` selects the current AArch64 Linux static ELF adapter. Profile `2`
selects the current AArch64 QEMU virt boot-image adapter. Profile `3` selects
the returnable Gaut OS child-image adapter when a stored or immediate source is
run. Profile `4` selects the Apple Silicon Mach-O host adapter. These IDs belong to the compiler
request protocol, not the language inventory. A command `1` request contains
between one and 64 units. Every request occupies at most 131072 bytes and
contains no trailing bytes.

The current resident catalog has 64 fixed 112-byte entries in an 8192-byte
region. Each occupied entry holds exact name and source lengths, a physical
record index, format version, checksum, and up to 64 name bytes. Source payloads
remain in platform storage instead of reserving one full RAM slot per name.
Storing an existing name replaces the same physical record; a new name takes
the first empty catalog entry. No allocator or implicit growth exists. Under
profile `2`, ordinary platform functions read or write one exact 32768-byte
record through the board adapter; persistence remains platform behavior rather
than Gaut syntax. The compiler's two passes use an ordered table of
module names, stable source spans and optional diagnostic paths. Inline requests
point into the checked frame. A stored project points into the validated flash
records. Source size across modules can therefore exceed one serial frame.

The resident Gaut OS input channel may place multiple requests consecutively.
Serial requests have no padding because `host.read` consumes the exact declared
record length. A sixteen-byte zero record terminates a bounded session.
Termination is supervisor framing rather than Gaut source or a build profile.

A build profile selects the architecture backend, ABI, container, entry
adapter, available effect lowering, and any profile-supplied source units.
Profiles `1` and `2` append ordinary source units externally named `platform`,
`cell`, and `verification`; this does not add syntax, perform an import search,
or reserve those names for other profiles. `cell` implements a fixed-record
install, generation handle, state version, lookup, and removal contract with
ordinary Gaut memory primitives. `verification` compares explicit byte regions
and sizes in the same way. Adding a new platform changes that external profile
table and its adapters; it must not change the Gaut grammar.

Profile selection does not grant an implicit UART operation. Gaut board source
performs device access through the same ordered `load32` and `store32`
primitive implementations used for ordinary explicit addresses. Board
addresses belong in board-specific source and must not leak into portable
programs.

Compiler-known effects retain one spelling and arity across targets. Their
lowerings may differ only where the selected machine boundary requires it:

- `host.read(descriptor, address, count)` reads platform input bytes and
  returns the number copied. On bootstrap Linux it is the direct descriptor
  read. In the QEMU `virt` compiler image, it reads one complete build request
  from the PL011 serial receive channel. When no byte is available, the adapter
  waits through a PL011/GIC wake event and `WFI` rather than polling
  continuously. Descriptor 3 reads raw UART bytes. Descriptor 4 reads raw
  bytes until the count is reached or the board alarm expires, returning the
  number copied. Other descriptors use the framed reader.
  A framed output buffer shorter than the 16-byte header returns the
  all-ones word before reading or writing a byte. A payload exceeding the
  remaining capacity returns the same error after copying only the header.
  A successful read returns the full frame length for an aligned or unaligned
  byte buffer. The resident platform's recovery policy is specified in
  `docs/OS.md`.
- `host.write(descriptor, address, count)` writes platform output bytes and
  returns the number written. On bootstrap Linux it is the direct descriptor
  write. Under profile `2`, the machine has one polled PL011 serial output
  channel, so every descriptor maps to that channel.
- `host.exit(status)` terminates the current hosted process. Under profile `2`,
  status zero invokes PSCI `SYSTEM_OFF` through the configured HVC conduit,
  while a nonzero status abandons the current build request, restores the
  resident compiler entry state, and accepts another request. Under profile
  `3`, the development board policy invokes PSCI `SYSTEM_OFF` for every
  status. In the settings service deployment any status aborts the cell entry
  and returns failure to the supervisor.
- `cpu.wait();` issues an ordered interrupt wait at EL1 on profile `2`.
  The AArch64 lowering completes preceding memory accesses with `DSB SY`
  and issues `WFI`. It has no inputs or result. The caller configures
  wake sources, checks the condition before sleeping and rechecks it after
  each return, including immediate or unrelated wakeups. The effect leaves
  interrupt masks, device acknowledgements and input queues to the caller.
  A supplied module named `cpu` takes precedence in any unit order.
  Profiles `1`, `3` and `4` resolve `cpu.wait` only as an ordinary module call.
- `call_image(address)` is the irreducible profile `2` control-transfer
  operation. It preserves the resident supervisor continuation and runtime
  registers and calls a generated raw-image entry. A retained profile `2`
  compiler takes over
  the supervisor arena and continues the serial session instead of returning
  to the overwritten generation. Other profiles currently reject this effect.

`platform.run(address)`, `platform.fixed_point(address, size)`,
`platform.workspace_record(index)`, `platform.workspace_save(record)`, and
`platform.ready()` are not effects. They are ordinary functions in the
profile-supplied `platform` module. The profile `2` module implements `run` by
installing the image in one fixed `cell` record, resolving its generation
handle, calling `enter_image(address, tables)`, and removing the record after
return or fault. Translation policy is built in ordinary Gaut platform code. It
stages a fixed-point generation with ordinary loads and stores before the same
control transfer, and owns the retained-image and CFI workspace layout behind
ordinary Gaut functions. Workspace functions
use the same ordered memory primitives as other RAM and device access. A read returns the address of the validated flash record or zero.
A save receives one 32768-byte scratch record followed by its physical-index
word. `ready` is
implemented in Gaut with ordered PL011 `load32` and `store32` operations. The
profile `1` module supplies hosted no-op or rejection implementations. A
profile `3` request receives no implicit `platform`, `cell`, or `verification`
module. Version 2 exchange builds explicitly supply `exchange` through their
build request. All of these names follow ordinary module resolution.

The complete effect IDs and arities are in `EFFECTS.gaut`. These are ordered,
observable effects, not value primitives. The current freestanding adapter
accepts a bounded serial request stream and one generated-image transfer at a
time; it is not a file system.

The QEMU profile additionally supports `enter_image(address, tables)`. This
irreducible effect installs platform-supplied stage-1 translation tables,
enters an image at EL0, and restores the EL1 caller on return or access fault.
An access fault returns the all-ones word. Table layout and cell policy belong
to the supplied Gaut platform module. Profile-3 output uses the same
`host.write` spelling through a checked exception adapter; the buffer must be
entirely inside the current cell data arena or its immutable byte payload.
The service adapter also returns the
all-ones word when an entry exceeds its board-clock budget or invokes
`host.exit`. [Service deployment](OS.md#settings-service-availability-contract)

## 11. Determinism and failure

Identical request bytes and compiler version must produce identical artifact
bytes.

- Output contains no timestamps, machine paths, locale, or randomness.
- Unknown forms, wrong arity, malformed names, duplicate bindings, bad literal
  width, and unmatched parentheses are compile errors.
- The whole source is validated before an artifact is written.
- Failure emits zero artifact bytes and returns a nonzero status.
- Diagnostic labels use ASCII on a separate error channel. Native builds and path-bearing workspace selections
  include the original path bytes and the source location for an unknown
  callee or a wrong argument count. [Native diagnostic format](HOST-TOOLS.md#build-and-diagnose-an-external-application)

## 12. Single lowering path

The pipeline is fixed:

```text
source form -> primitive ID -> validated operands -> platform lowering
```

There is no second source-to-instruction route. Compiler, kernel, and user
programs use the same primitive inventory and lowering. Container headers,
entry setup, and image metadata remain separate platform construction.

The reference parser passes arithmetic and memory primitive IDs to
`gaut/compiler/operands.gaut`. It can defer the final address addition
or subtraction until the enclosing load or store has been checked.
The access still occurs at its original position and width. The selector
uses the existing operand registers and instruction writer in
`gaut/compiler/emitter.gaut`, which also lowers calls, branches, returns
and platform effects. The build request module writes the ELF or Mach-O
header once it knows the final image size.

When the entire condition of an `if` or `while` is `eq` or `lt`, the
branch can consume the comparison directly. Both operands are still
evaluated once in source order. A nested comparison, a stored result or
a returned result still produces the word zero or one. Any other
condition tests the entire word for zero.

An arithmetic result, materialized comparison, block address, load or
returned effect word can carry its final instruction site and template
in the current operand. Only the immediately consuming assignment may
change that instruction's destination. A pending shift first consumes
its input and can itself write the destination. Stores have no result
to redirect. Analysis counts each eliminated frame access when it
computes the function size used for call placement.

For a `while` and its nested loops, the AArch64 emitter may build
literal words once before the outer condition. It does this only
when the entire nest contains no user call or platform effect. A loop
that executes zero times can still prepare those literal words.
Preparing an address literal never reads the device or memory at that
address. The load or store still occurs only when execution reaches
that expression, with its original width and ordering.

Each platform owns exactly one lowering function for each supported primitive.
An unsupported primitive is a compile error. On a clean build, after every
function has been parsed, calls have resolved, call cycles and local capacity have been checked,
the compiler marks `main` and its transitive callees in the existing call graph.
The validated function sizes lay out reachable functions in source order. The
same parser then performs one final pass that writes only those functions.
Final user-call branches and fixed local offsets therefore use resolved
positions before output bytes are written. An unreachable function is still
fully validated and can still reject the request, but consumes no output
workspace. These two parser passes add no second parser, lowering, runtime
dispatch, source form, or observable effect.

Function declarations receive project-wide IDs in source order. The reference
compiler grows their records in blocks of 64 within a platform-supplied build
workspace. It records distinct call edges and keeps the original source span,
module, caller ID and argument count for each unresolved call. The workspace
budget bounds the number of records that fit in a build.

An incremental request can restore a previously validated module's function
information and call sites from an exact source match. It resolves those
calls using the current project and recomputes reachability, local-slot
allocation and code positions. A module can reuse its emitted bytes when
the compiler, target, fixed-storage base for its declarations, reachable
function set, required frame offsets and live call displacements agree.
The entry branch and container are produced for each build. A successful
incremental build must produce every byte of a full build of the same input.

## 13. Conformance gate

A compiler conforms only after all of these pass:

1. one semantic vector per primitive, including boundary values;
2. parser and arity rejection vectors with zero artifact bytes;
3. an inventory proving one spelling and one lowering per primitive ID;
4. repeated-build artifact equality;
5. Gaut-native size and byte equality for self-host generations N and N+1;
6. the same primitive vectors on every new platform;
7. human review showing maintained source uses names rather than numbered slots
   or exposed evaluation-stack bookkeeping.

## 14. Current implementation boundary

The source units in `gaut/compiler/` implement this grammar and directly emit
static AArch64 Linux ELF, QEMU `virt` boot and child images, and Apple Silicon
Mach-O selected by the external build profile. The resident compiler accepts consecutive returnable
children with non-overlapping compiler and child arenas and can hand control to
one retained compiler generation. That generation builds and judges its
successor with ordinary Gaut byte operations. Draft 0.5 adds externally named
source units without adding module or import syntax. Gaut 0.6 adds module
constants and byte lengths while retaining the same runtime word and effects.

### AArch64 host programs

External profile `4` builds a position-independent AArch64 macOS executable.
The host adapter uses the existing word grammar. Profiles `1` and `4` bind
`host.startup()` and `host.trap(number, arguments)`. An externally supplied module named
`host` takes precedence for these two names in every unit order. The first
three startup words hold argc, argv and envp. On macOS the fourth points to
offset 1024 of the Mach-O header page. The compiler uses this stable address
to find its executable section for cache identity. String constants live
in the executable section after the entry stub. The trap takes a buffer of six
argument words, writes the secondary result to its second word, and returns
the primary word or negated Darwin errno. On Linux the fourth startup word
is zero, and the trap returns the kernel's signed result. The static Linux
ELF obtains its arguments from the initial process stack. File and process
policy lives in the OS adapter.

On the reference board, input descriptor 0 retains the bounded binary frame
contract. Descriptor 3 reads exactly the requested number of bytes from the
same UART. Both wait for receive interrupts while the UART is idle. Gaut
code in the board adapter selects the console or binary transport.
