# Repository host tools

On Apple Silicon, run `dist/gaut-host` from the repository root. The executable
contains Gaut machine code emitted by the retained compiler in networkless
QEMU. macOS starts the executable with dyld and checks its ad-hoc signature.
The guest compiler needs only the retained boot image and its Gaut sources.

| Command | Result |
| --- | --- |
| `run [source ...]` | Compile and run up to nine child programs in one boot. With no arguments, run the two high-memory children. |
| `run --shell [source ...]` | Store the supplied sources and forward terminal or batch input to the resident shell. |
| `request MODE INPUT OUTPUT` | Write one serial frame. Accept a source file, a directory of modules, a stored name, a terminal line or a workspace request according to the mode. |
| `boot STREAM` | Boot QEMU with the given stream. A single dash selects standard input. |
| `build IMAGE PROFILE SOURCE OUTPUT` | Build a Linux ELF, a Gaut OS boot image or a signed macOS executable. The driver validates the serial frame before replacing the output. |
| `build-host OUTPUT` | Build the host tool from the current source and text resources, then ad-hoc sign it. |
| `test [NAME]` | Run one named regression or the entire case inventory. Each case owns a temporary directory. |
| `verify` | Check SHA-256, reproduce the three retained artifacts, build identical source across four profiles, check the default boot and run the full test inventory. |
| `source-share` | Count tracked and non-ignored Gaut and Shell source bytes using a NUL-delimited Git file list. |

`GAUT_OS_IMAGE` selects the guest for individual runs.
`GAUT_WORKSPACE_FLASH` attaches a 64 MiB workspace flash file to a boot.
Release verification uses the retained image and creates its own test flash.
Git, QEMU, the macOS signer and system utilities run as child processes with
explicit argument vectors. The existing POSIX shell entry points remain available for other hosts.
On Apple Silicon the commands above cover all 32 repository Shell files.

## Rebuilding the host

[The host manifest](../tools/host/units) lists ordinary source modules in
dependency order. [The text table](../tools/host/strings.tsv) supplies named
byte strings for paths, command arguments and messages. One row contains a
name, a tab and its ASCII text. An optional third field documents the value. The packager converts backslash-n and
backslash-t into newline and tab, builds a named Gaut accessor unit, and places
the NUL-terminated bytes at offset 1024 of the Mach-O header page before
signing. The program sees byte addresses as ordinary words. Source code and
the Gaut grammar stay the same across target selection.

## Regression data

[The case index](../tests/cases/index) identifies the tests that a release must
run. A case specifies serial requests, expected bytes, temporary artifacts and
reboots. Each record starts with its action and uses tab-separated fields.
`request` invokes the public request encoder. `begin`, `file`, `source` and
`emit` describe custom unit inventories. A generated source uses literal
lines, repetitions or numbered ranges. Tests build large boundary fixtures in
memory. `expect` accumulates exact bytes and `boot` compares them after guest
shutdown. The idle case samples the actual emulator process before sending
the input. Case files and generated outputs live in separate directories.

To repeat release verification with every repository Shell file physically
absent, use a separate checkout.

```sh
git clone --no-local . /tmp/gaut-host-check
git -C /tmp/gaut-host-check sparse-checkout set --no-cone '/*' '!*.sh'
cd /tmp/gaut-host-check
./dist/gaut-host verify
```
