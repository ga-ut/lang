# Gaut Disk

Gaut Disk scans a directory on Apple Silicon macOS. It reads directory
metadata, including hidden entries, without opening regular files or
writing an index. Each invocation starts a fresh scan.

The [Gaut Disk Map](map/README.md) application displays these rankings in
an interactive macOS treemap. Click a folder in the map or list to open
it. The application requires the macOS import support in `de7d1d1`.

## Try it

From the repository root, use the retained compiler to run the project
or produce a standalone command.

```sh
./dist/gaut run tools/disk du gaut 10
./dist/gaut build tools/disk /tmp/gaut-disk macos
/tmp/gaut-disk --stats summary "$HOME/Downloads"
/tmp/gaut-disk --jobs 1 summary "$HOME/Downloads"
/tmp/gaut-disk --jobs 4 find "$HOME/Downloads" .pdf 20 --json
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

## CPU selection

The default `--jobs auto` reads `hw.activecpu` and
`hw.perflevel0.logicalcpu` on each invocation. The first value counts
online logical CPUs, including busy CPUs. The second sets a budget based
on the highest performance class. macOS chooses the actual cores. The
budget is capped at the online count and 16. If the performance count is
unavailable, the initial budget is four. If the online count is unknown,
the scan stays serial.

- Automatic mode considers the first directory with at least eight immediate
  subdirectories. A narrow root or a single dominant subtree can lead
  to a split deeper in the tree.
  A flat directory runs in one process regardless of its file count.
- `--jobs N` sets an upper limit of N workers (1–16), subject to the online count.
  One forces serial traversal. Larger values allow a split from two
  subdirectories onward. Place the option before the command or after
  positional arguments, before any final `--json`.
- `--stats` before the command prints the detected counts, job limit,
  number of workers whose results were used, and serial retry flag to
  standard error. The output on standard output retains the same format.
  A worker count of one means the original process walked the tree.

## Check the scanner

```sh
./dist/gaut run tools/disk/check tools/disk/check/sample tests/fixtures
./dist/gaut run gaut/examples/range-sum/check
```

The optional second directory for the Disk check must be stable and
readable, with at least two sibling directories. On a multicore machine the checks require
actual parallel execution and compare all four modes with a serial pass.
They also exercise budget selection and duplicate links across ranges.
To inspect the small fixture, run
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
Each [walker](scan.gaut) uses a 256 KiB buffer, one open
descriptor per directory along the active path and a 32 MiB virtual
workspace for frames and pending directory names. A 4 MiB table allocated
on first use tracks up to 262,144 distinct multiply linked files. The
[ranking code](rank.gaut) retains only the requested rows. Constructed
paths may occupy up to 16,383 bytes, subject to macOS path limits when
opening DIR. Workspace exhaustion, size overflow and malformed record
lengths terminate the scan.

The [parallel scan](parallel.gaut) selects one split per invocation.
With the `agree/disk-rebalance` changes, the parent requests optional
directory entry counts while looking for that split. It considers moving
the split inside one folder when its count exceeds twice the sum of the
other counts and one visit per queued directory. An independent first
batch must confirm enough same-device subdirectories to satisfy the
minimum width and worker budget. Missing hints or a flat candidate leave
the original split in place. Counts guide scheduling only. The parent
visits earlier siblings in order so hard-link attribution remains stable.

The [shared runner](../../gaut/native/RANGES.md) assigns consecutive
ranges of sibling directories to child processes. The project binds
`task.work` and `task.merge` to Disk's own traversal and accounting.
Each child inherits an open directory descriptor and its own copy of
the traversal state. Ranges differ by at most one directory, but their
subtrees can differ greatly in size. Work does not move between children.

Each child writes to a separate shared slot. The first MiB holds counters
and ordered records for hard links and direct directory totals. For
`big` and `find`, each worker also retains up to LIMIT ordinary files.
The parent waits for every worker, merges ranges in traversal order,
and resolves linked files before ranking them. This preserves the first
path's allocation even when only a later name matches the search.
If a slot fills, a child cannot read an entry, or worker startup or
completion fails, the parent discards the slots and traverses the pending
range serially. No partial worker totals enter that retry. A parent
merge or cleanup failure stops the scan to avoid applying totals twice.

The [project](gaut.project) selects the existing macOS profile. Gaut
emits the arm64 Mach-O and its ad-hoc signature. The host loads it with
dyld and libSystem. The command needs no Swift or Python installation.

[Native checks](check/check.gaut) · [Parallel measurements](../../docs/PERFORMANCE.md#parallel-gaut-disk)
