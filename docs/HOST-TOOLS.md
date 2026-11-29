# Native compiler and repository tools

## Native source files

Use `dist/gaut` on arm64 macOS and `dist/gaut-linux` on AArch64 Linux.

| Command | Behavior |
| --- | --- |
| `build SOURCE OUTPUT [macos\|linux\|gaut-os\|child]` | Compile to the selected target. The default is the current OS. Publish the output after successful compilation, using a new inode in the output directory. |
| `run SOURCE [ARG ...]` | Compile a native executable, run it with the supplied arguments and inherited environment, return its status, and remove the temporary executable. |
| `--help` | Display command usage. |

A standalone compiler may be installed under the name `gaut` on either OS.
`run` uses a writable, executable `/tmp`. With `build`, the caller selects
the executable's destination directory.

A single file is the unit `app`. A `.units` manifest lists each external
module name, a tab and a path relative to the manifest. Absolute paths are
also supported. Blank lines and lines beginning with `#` are ignored. The
compiler enforces the same bounded request format, language grammar and
code generator for single files and manifests.

A manifest can include one `@text<TAB>path` row for a native program. The
TSV contains accessor names and text with backslash-n and backslash-t escapes.
Gaut creates a named `text` unit and embeds the bytes in the executable. A
Mach-O uses its header-page data area. A resource-bearing Linux ELF appends a
15360-byte bank to its loadable segment. The native source compiler can build
itself without a resource table.

```text
./dist/gaut build gaut/native/macos.units /tmp/gaut-macos macos
./dist/gaut build gaut/native/linux.units /tmp/gaut-linux linux
./dist/gaut build gaut/resident.units /tmp/gaut-os.img gaut-os
./dist/gaut build gaut/framed-linux.units /tmp/gaut.elf linux
```

The native front end reads files and starts processes through the selected
OS adapter. Gaut generates machine code, assembles ELF and Mach-O containers
and signs its own Mach-O output with a SHA-256 ad-hoc CodeDirectory. Linux
runs the static ELF directly. macOS loads the Mach-O with the system dyld and
libSystem. The release Apple Silicon kernel requires dynamic Mach-O loading
for ordinary native executables. The Linux and freestanding compiler paths
run without a dynamic loader. Individual source-file builds and execution
require only the selected OS and its Gaut compiler.
[Apple XNU executable loading](https://github.com/apple-oss-distributions/xnu/blob/main/bsd/kern/mach_loader.c#L1056-L1078)

## Repository automation

From the repository root, pass `tools/host/macos.units` or
`tools/host/linux.units` to the native compiler's `run` command, followed by
a repository command. This builds and runs the maintained Gaut sources.

| Repository command | Behavior |
| --- | --- |
| `run [SOURCE ...]` | Compile and run up to nine children in one Gaut OS boot. The default runs the two high-memory acceptance programs. |
| `run --shell [SOURCE ...]` | Preload sources and relay terminal or batch input to the guest. Direct serial-console operation is documented in [the OS contract](OS.md#gaut-shell). |
| `request MODE INPUT OUTPUT` | Write one binary request for a source, directory, stored name, terminal line or workspace operation. |
| `boot STREAM` | Boot the reference machine with a binary stream. A dash selects standard input. |
| `build IMAGE PROFILE SOURCE OUTPUT` | Exercise a particular resident compiler through QEMU and validate its reply before publishing an artifact. |
| `test [NAME]` | Run a named case or the complete case inventory. |
| `verify` | Check four SHA-256 entries, reproduce the retained artifacts, exercise the four build profiles, boot the default children and run every case. |
| `source-share [DIRECTORY\|--git]` | Count regular Gaut and Shell files. The default walks the four maintained source roots. A directory selects its tree. The optional Git mode uses Git's tracked and non-ignored file inventory. |

QEMU supplies the reference hardware during emulator tests. Gaut handles
directory traversal, file copies and comparisons, hashes, child-process CPU
sampling and cleanup. Only `source-share --git` requests Git. Set
`GAUT_OS_IMAGE` or `GAUT_WORKSPACE_FLASH` for individual guest sessions.
Release verification uses the retained image and its own temporary flash.

The [case index](../tests/cases/index) lists each required regression. Cases
contain tab-separated actions, serial requests, temporary artifacts and
expected bytes. The `console` action sends literal terminal input to the
guest. The idle case measures the emulator process before sending input.
