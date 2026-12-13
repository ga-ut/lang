# Gaut Disk

Gaut Disk scans a directory on Apple Silicon macOS. It reads directory
metadata, including hidden entries, without opening regular files or
writing an index. Each invocation starts a fresh scan.

## Try it

From the repository root, use the retained compiler to run the project
or produce a standalone command.

```sh
./dist/gaut run tools/disk du gaut 10
./dist/gaut build tools/disk /tmp/gaut-disk macos
/tmp/gaut-disk summary "$HOME/Downloads"
/tmp/gaut-disk du "$HOME/Downloads" 10
/tmp/gaut-disk big "$HOME/Downloads" 5
/tmp/gaut-disk find "$HOME/Downloads" .pdf 20 --json
```

| Command | Results |
| --- | --- |
| `summary DIR` | Totals for the whole tree |
| `du DIR [LIMIT]` | Immediate files and directories, with recursive directory totals |
| `big DIR [LIMIT]` | Largest regular files at any depth |
| `find DIR NAME [LIMIT]` | Regular files whose basename contains the literal sequence of bytes in NAME |

Use `--json` last with any command. Ranked commands default to 20 rows
and accept limits from 1 to 200. Rows sort by allocated bytes descending,
then logical bytes descending, then path bytes ascending. Matching is
case-sensitive and does not normalize Unicode. A search for `.pdf` will
also match `draft.pdf.bak`. The root totals always cover the full scan.

For example, `./dist/gaut run tools/disk/check tools/disk/check/sample`
runs the native checks. To inspect the same fixture, run
`./dist/gaut run tools/disk find tools/disk/check/sample file 1 --json`.
The result counts three files, one subdirectory and 14 logical bytes.
Two names match and the limit selects one row.

## Reading the results

- `files` and `logical_bytes` count every regular file name, including
  every hard link. `directories` counts opened subdirectories below DIR.
- `allocated_bytes` sums the filesystem's file allocation values. The
  first path seen for each multiply linked inode receives its allocation.
  Later paths contribute zero and increment `duplicate_links`. Traversal
  order can change attribution between directories. APFS clones, snapshots
  and compression make this an unreliable estimate of space freed by deletion.
- `symlinks`, `special` and `other_devices` count skipped entries. The
  scanner rejects a symlink as the last component of DIR, opens children
  relative to their parent directory descriptor without following symlinks,
  and stays on the starting device. Earlier components of DIR are resolved
  by macOS. A live scan can observe concurrent changes.
- `matches` counts eligible rows before truncation. `summary` omits it
  and returns an empty `rows` array. JSON sizes are exact byte counts.
  Paths retain the supplied root prefix, with redundant trailing slashes
  removed. Output escapes quotes, backslashes and ASCII control characters.
- Exit status 0 means success, including an empty match set. Status 2
  indicates invalid arguments. Status 1 indicates an incomplete scan or
  a fatal error. Partial results include `errors`, with up to five warnings
  on standard error. A fatal error such as an unreadable root can leave
  standard output empty. Check the status before consuming the results.

## Implementation and limits

The [Darwin adapter](darwin.gaut) obtains batches of directory attributes.
The [single-threaded walker](scan.gaut) uses a 256 KiB buffer, one open
descriptor per directory along the active path and a 32 MiB virtual
workspace for frames and pending directory names. A 4 MiB table allocated
on first use tracks up to 262,144 distinct multiply linked files. The
[ranking code](rank.gaut) retains only the requested rows. Constructed
paths may occupy up to 16,383 bytes, subject to macOS path limits when
opening DIR. Workspace exhaustion, size overflow and malformed record
lengths terminate the scan.

The [project](gaut.project) selects the existing macOS profile. Gaut
emits the arm64 Mach-O and its ad-hoc signature. The host loads it with
dyld and libSystem. The command needs no Swift or Python installation.

[Native checks](check/check.gaut) · [Measured comparison](../../docs/PERFORMANCE.md#gaut-disk-on-apple-silicon)
