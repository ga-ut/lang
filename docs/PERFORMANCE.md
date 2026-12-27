# Gaut performance and capacity baseline

## Checked input, cache layout and source diagnostics in Gaut 0.6

The 2026-12-27 comparison uses `ab44f15` as the starting point on Apple
M4, macOS 27.2.1. Each condition had six warmup pairs followed by 80 pairs
per build or 50 per program. Launch order alternated. Medians below include
CPU (user plus system), elapsed time (process launch through exit and file
I/O) and process peak RSS from `wait4`. There were 3,060 measured launches.

The self-build rows use each revision's own compiler source. All other
compilation comparisons use identical inputs with byte-for-byte output
checks. Each compiler has a separate warm cache. The edit alternates one
comment in the revised compiler source. Disk Map has native bindings and
builds in full. The CLI runs one worker on the same `tests/fixtures` tree
with `du` and a limit of 50. This measures a directory scan, not the GUI.

| Input | CPU ms | Elapsed ms | Peak RSS KiB |
|---|---:|---:|---:|
| Each compiler builds itself · full | 13.737 → 14.102 (+2.7%) | 14.183 → 14.554 (+2.6%) | 3,040 → 3,040 |
| Each compiler builds itself · warm | 7.518 → 7.585 (+0.9%) | 8.091 → 8.202 (+1.4%) | 4,464 → 4,464 |
| Revised compiler · full | 14.037 → 14.326 (+2.1%) | 14.543 → 14.845 (+2.1%) | 3,040 → 3,040 |
| Revised compiler · warm | 7.541 → 7.574 (+0.4%) | 7.990 → 8.025 (+0.4%) | 4,464 → 4,464 |
| Original compiler · full | 13.733 → 14.067 (+2.4%) | 14.192 → 14.507 (+2.2%) | 3,040 → 3,040 |
| Original compiler · warm | 7.490 → 7.545 (+0.7%) | 7.922 → 8.024 (+1.3%) | 4,464 → 4,464 |
| Gaut OS · full | 10.381 → 10.673 (+2.8%) | 10.825 → 11.104 (+2.6%) | 2,976 → 2,976 |
| Gaut OS · warm | 4.205 → 4.259 (+1.3%) | 4.665 → 4.698 (+0.7%) | 4,400 → 4,400 |
| Disk Map · full | 6.979 → 7.093 (+1.6%) | 7.400 → 7.505 (+1.4%) | 2,752 → 2,752 |
| Guide generator · full | 9.186 → 9.367 (+2.0%) | 9.603 → 9.782 (+1.9%) | 2,944 → 2,944 |
| Guide generator · warm | 5.911 → 5.947 (+0.6%) | 6.354 → 6.393 (+0.6%) | 4,080 → 4,080 |
| Host tools · full | 8.290 → 8.445 (+1.9%) | 8.699 → 8.855 (+1.8%) | 2,800 → 2,800 |
| Host tools · warm | 5.712 → 5.764 (+0.9%) | 6.122 → 6.164 (+0.7%) | 3,872 → 3,872 |
| Constants fixture · full | 1.609 → 1.611 (+0.1%) | 2.034 → 2.031 (-0.2%) | 2,016 → 2,016 |
| Constants fixture · warm | 2.438 → 2.434 (-0.2%) | 2.832 → 2.824 (-0.3%) | 2,592 → 2,592 |
| Comment edit · incremental | 8.384 → 8.454 (+0.8%) | 9.047 → 9.127 (+0.9%) | 4,464 → 4,464 |
| Integer · run | 76.533 → 76.694 (+0.2%) | 77.140 → 77.273 (+0.2%) | 1,648 → 1,648 |
| Hash · run | 35.288 → 35.281 (-0.0%) | 35.927 → 35.885 (-0.1%) | 1,712 → 1,712 |
| Mixed · run | 40.017 → 40.033 (+0.0%) | 40.577 → 40.641 (+0.2%) | 1,648 → 1,648 |
| Disk CLI · run | 2.795 → 2.816 (+0.7%) | 3.293 → 3.300 (+0.2%) | 2,448 → 2,448 |
| Decimal input · run | 6.818 → 8.271 (+21.3%) | 7.317 → 8.772 (+19.9%) | 1,648 → 1,648 |

The three arithmetic programs were byte-identical. Every measured pair
produced matching output. The decimal benchmark reads a 20-digit maximum
word and parses it 500,000 times per process. The baseline reads a prefix
and allows arithmetic to wrap. The revised version validates all 20 bytes,
checks for overflow and writes a word on success. These are different
contracts. The timing difference includes the additional checks and output
handling. The prefix reader is still available.

The 19-unit macOS compiler grew from 5,577 to 5,611 nonblank noncomment
lines and from 321 to 324 functions. Source including comments grew from
233,011 to 234,993 bytes. The resident project grew from 5,957 to 5,986
code lines. Across the nine changed implementation files, code lines grew
from 3,181 to 3,215. The four retained file sizes stayed the same (macOS
168,401 bytes, Linux hosted 135,168, ELF 114,688 and OS 139,264). The
cache format remains `GAUTIN14`. Compiler identity still invalidates a cache
produced by a different compiler build.

## Named state offsets and incremental reuse in Gaut 0.6

On 2026-12-27 an Apple M4 running macOS 27.2.1 compared `a85f8f4` with
the revised compiler. Each pair alternated launch order across 80 measured
pairs per build and 50 per application after six warmup pairs. The table
shows medians. CPU adds user and system time. Elapsed time includes process
launch, file I/O and exit. RSS is the individual process peak from `wait4`.

The first two rows build each compiler from its own sources. The other
build rows use identical inputs with both compilers and check byte equality.
Warm builds have separate populated caches. The edit alternates one comment
in the revised `compiler.gaut`. The original compiler reanalyzes all 19
units. The revised compiler reanalyzes the edited unit and can reuse the
other 18. The disk application uses each revision's own CLI with one worker
and the same fixture tree (`--jobs 1 du tests/fixtures 50`).

| Input | CPU ms | Elapsed ms | Peak RSS KiB |
|---|---:|---:|---:|
| Each compiler builds itself · full | 18.446 → 13.756 (-25.4%) | 18.913 → 14.211 (-24.9%) | 3,072 → 3,040 |
| Each compiler builds itself · warm | 7.896 → 7.607 (-3.7%) | 8.481 → 8.175 (-3.6%) | 4,528 → 4,464 |
| Revised compiler · full | 18.633 → 13.747 (-26.2%) | 19.102 → 14.220 (-25.6%) | 3,040 → 3,040 |
| Revised compiler · warm | 7.640 → 7.516 (-1.6%) | 8.189 → 8.070 (-1.5%) | 4,464 → 4,464 |
| Original compiler · full | 18.275 → 13.444 (-26.4%) | 18.749 → 13.925 (-25.7%) | 3,072 → 3,072 |
| Original compiler · warm | 7.725 → 7.624 (-1.3%) | 8.212 → 8.098 (-1.4%) | 4,528 → 4,560 |
| Gaut OS · full | 15.079 → 10.288 (-31.8%) | 15.514 → 10.729 (-30.8%) | 2,976 → 2,976 |
| Gaut OS · warm | 4.312 → 4.230 (-1.9%) | 4.731 → 4.647 (-1.8%) | 4,400 → 4,400 |
| Disk Map · full | 8.872 → 6.964 (-21.5%) | 9.282 → 7.379 (-20.5%) | 2,752 → 2,752 |
| Guide generator · full | 12.008 → 9.105 (-24.2%) | 12.412 → 9.522 (-23.3%) | 2,944 → 2,944 |
| Guide generator · warm | 5.982 → 5.906 (-1.3%) | 6.399 → 6.333 (-1.0%) | 4,048 → 4,080 |
| Host tools · full | 10.667 → 8.232 (-22.8%) | 11.088 → 8.642 (-22.1%) | 2,800 → 2,800 |
| Host tools · warm | 5.777 → 5.737 (-0.7%) | 6.192 → 6.151 (-0.7%) | 3,840 → 3,872 |
| Constants fixture · full | 1.620 → 1.587 (-2.0%) | 1.986 → 1.952 (-1.7%) | 2,016 → 2,016 |
| Constants fixture · warm | 2.497 → 2.489 (-0.3%) | 2.919 → 2.895 (-0.8%) | 2,592 → 2,592 |
| Comment edit · incremental | 21.127 → 8.323 (-60.6%) | 21.865 → 8.917 (-59.2%) | 4,464 → 4,464 |
| Integer · run | 76.463 → 76.607 (+0.2%) | 77.076 → 77.143 (+0.1%) | 1,648 → 1,648 |
| Hash · run | 35.422 → 35.617 (+0.5%) | 35.890 → 36.096 (+0.6%) | 1,712 → 1,712 |
| Mixed · run | 40.344 → 40.474 (+0.3%) | 40.869 → 41.018 (+0.4%) | 1,648 → 1,648 |
| Disk CLI · run | 2.796 → 2.834 (+1.4%) | 3.198 → 3.249 (+1.6%) | 2,448 → 2,448 |

The three arithmetic executables matched byte for byte, and all paired runs
produced identical output. Timing differences between identical executables
are measurement variation. The disk executables differ and their reports
matched. A separate 200-pair repeat of the disk command measured 3.111 →
3.124 ms elapsed (+0.4%), 2.690 → 2.717 ms CPU (+1.0%) and 2,448 KiB RSS
for both. These runs show a small cost for this workload. They do not
measure GUI responsiveness or performance on other directory trees.

The native project still has 19 source units. Excluding blanks and full-line
comments, it grew from 5,476 to 5,577 lines (222,982 to 233,011 source
bytes including comments). Functions fell from 324 to 321. The resident
project grew from 5,861 to 5,957 such lines. The largest compiler source
shrank from 31,498 to 29,985 bytes against a 32,680-byte storage limit.
The macOS executable stayed at 168,401 bytes. The hosted Linux executable
fell from 143,360 to 135,168 bytes, the ELF from 126,976 to 114,688 bytes
and the OS image from 147,456 to 139,264 bytes.

The native self-build cache shrank from 735,040 to 716,664 bytes. With
identical revised input the cache grew from 710,920 to 716,664 bytes for
exact declaration comparison. On that same input both compilers reached
251,704 bytes at the table cursor and used 6,048 bytes for constant records.
Table cursor, cache file size and process RSS measure different resources.
The single-word language, primitive inventory and platform effects are unchanged.

## Shared name resolution and static literals in Gaut 0.6

On 2026-12-27 the baseline was the first 0.6 compiler at `4be7f43`.
Both compilers built each identical input on Apple M4, macOS 27.2.1.
Inputs came from the revised tree except for the original compiler row.
The resident target used `gaut-os`. All other builds targeted macOS.
Disk Map specifies native imports and always builds in full.

Each row gives medians for 80 pairs after six warmup pairs. Launch order
alternated. CPU includes user and system time. Elapsed time runs from
launch through exit, including file I/O. Peak RSS is per compiler process
from macOS wait4. Warm builds used separate populated caches with unchanged
sources. All 1,040 measured pairs produced byte-identical files.

| Input and mode | CPU ms | Elapsed ms | Peak RSS KiB |
| --- | ---: | ---: | ---: |
| macOS compiler · full | 21.054 → 18.583 (-11.7%) | 21.694 → 19.290 (-11.1%) | 3,072 → 3,072 |
| macOS compiler · warm | 8.242 → 8.255 (+0.1%) | 8.997 → 9.041 (+0.5%) | 4,512 → 4,528 |
| Gaut OS · full | 17.456 → 15.149 (-13.2%) | 18.109 → 15.755 (-13.0%) | 3,024 → 3,008 |
| Gaut OS · warm | 5.383 → 5.379 (-0.1%) | 6.170 → 6.212 (+0.7%) | 4,464 → 4,448 |
| Disk Map · full | 10.549 → 9.424 (-10.7%) | 11.192 → 10.081 (-9.9%) | 2,720 → 2,720 |
| Guide generator · full | 13.730 → 12.188 (-11.2%) | 14.352 → 12.797 (-10.8%) | 2,976 → 2,976 |
| Guide generator · warm | 6.309 → 6.227 (-1.3%) | 6.837 → 6.748 (-1.3%) | 4,096 → 4,112 |
| Original compiler source · full | 21.824 → 19.347 (-11.3%) | 22.600 → 20.170 (-10.7%) | 3,056 → 3,056 |
| Original compiler source · warm | 8.006 → 8.077 (+0.9%) | 8.633 → 8.701 (+0.8%) | 4,528 → 4,544 |
| Repository tools · full | 12.325 → 10.922 (-11.4%) | 12.910 → 11.510 (-10.8%) | 2,768 → 2,768 |
| Repository tools · warm | 6.012 → 5.982 (-0.5%) | 6.628 → 6.577 (-0.8%) | 3,792 → 3,808 |
| Constant fixture · full | 1.792 → 1.768 (-1.4%) | 2.255 → 2.217 (-1.6%) | 2,032 → 2,016 |
| Constant fixture · warm | 2.725 → 2.775 (+1.8%) | 3.302 → 3.289 (-0.4%) | 2,576 → 2,592 |

Across the 19 modules selected for the macOS compiler, source fell from
5,594 to 5,476 nonblank, noncomment lines and from 225,668 to 222,982
bytes. The static count of `if` and `while` fell from 951 to 934. Sharing
lookup, parsing and diagnostics raised the function count from 317 to 324.
The constant module alone went from 219 to 184 lines by the same rule.
The macOS executable remained 168,401 bytes. The Linux hosted compiler
went from 147,456 to 143,360 bytes.

In separately instrumented builds, the compiler table cursor advanced
70,512 → 3,408 bytes while collecting constants in the revised native
project and 77,280 → 12,480 bytes for Disk Map. For one numeric constant
it advanced 67,632 → 40 bytes. The new index uses 4 KiB inside the existing
64 KiB compiler state. Each 40-byte record is followed only by its own
decoded bytes, rounded up to an eight-byte boundary. The output omits this
padding. The 64 KiB packed literal limit and the 4 MiB native table budget
are unchanged. A smaller advance leaves more room for other records.
Peak RSS for the full native build stayed at 3 MiB.

A separate comparison matched 110 outputs byte for byte and 59 rejections
by exit status and diagnostic. This covered all four profiles, the packed
byte limit, 64 modules, static access checks and existing benchmarks.
A numeric literal and its named form generated identical files on all
four profiles. A byte string used
twice occurred once in each image. These checks establish equal generated
code for the tested inputs. They do not measure application elapsed time.

## Parallel Gaut Disk

On 2026-12-13 an Apple M4 running macOS 27.2.1 reported 10 active
logical CPUs and 4 in the highest performance class. [Gaut Disk](../tools/disk/README.md)
automatically used four child processes for the 20 top-level directories
in the [60,000-file fixture](#gaut-disk-on-apple-silicon). Each child
scanned five complete subtrees. The comparison includes a fresh run of
the original single-process executable at `6d8f529`.

| Elapsed time (ms) | Original | 1 worker | 2 workers | Auto (4) | 8 workers | 10 workers | Speedup over original |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Summary | 57.380 | 58.432 | 33.860 | 19.965 | 23.286 | 29.413 | 2.87× |
| Name search | 61.109 | 61.552 | 36.131 | 22.266 | 25.422 | 29.735 | 2.74× |
| Directory sizes | 59.404 | 60.078 | 34.854 | 21.089 | 24.594 | 29.741 | 2.82× |
| Largest files | 60.786 | 60.490 | 35.376 | 21.507 | 24.756 | 31.203 | 2.83× |

Values are median elapsed milliseconds from launch to exit. Numbered
columns indicate worker limits. One runs serially in the caller. All
Gaut runs used JSON and requested 20 rows for ranked output. The driver
warmed each combination once, then rotated launch positions over 24
rounds, reversing the order after each full rotation. It checked all
576 timed Gaut outputs against the original byte for byte. The same
Swift driver and scanner as below ran another 96 times for summary
and search. Eight Swift threads took 32.089 ms and 47.735 ms respectively.
The Swift driver retains every entry and reports match counts, while
Gaut retains ranked candidates and returns the top paths.

| Operation | Original CPU ms | Auto CPU ms | 8 workers CPU ms | 10 workers CPU ms |
| --- | ---: | ---: | ---: | ---: |
| Summary | 56.858 | 71.201 | 133.644 | 222.991 |
| Name search | 60.467 | 76.108 | 133.318 | 205.243 |
| Directory sizes | 58.807 | 72.204 | 135.897 | 211.497 |
| Largest files | 60.040 | 73.637 | 143.737 | 232.734 |

CPU is the median user plus system time reported by `wait4` after
child collection. Automatic summary spent about 25% more CPU time
than the original. All four operations finished fastest at four workers
among the tested configurations. These warm, evenly sized subtrees
do not predict results for a flat tree, uneven subtrees or cold storage.

Separate runs sampled the sum of parent and child resident sizes.
The median of seven sampled peaks for summary was 5.47 MiB in the
original and 5.45 MiB in automatic mode. For name search it was 5.78
and 6.66 MiB respectively. Sampling can miss short peaks and count
shared pages more than once. These numbers give no evidence of a
memory saving.

For smaller inputs, 48 more rounds per configuration measured summary
on the repository's `tests` tree (257 files) at 2.293 ms originally
and 2.256 ms on automatic. A single 3,000-file group from the fixture
took 3.364 and 2.345 ms respectively. A directory count alone cannot
predict how much work is available.

## Gaut Disk on Apple Silicon

On 2026-12-13, an Apple M4 running macOS 27.2.1 ran
[Gaut Disk](../tools/disk/README.md) built with `858b8fd` and the Swift
FSQScan scanner used by Gaut Disk Map. Times are medians in milliseconds
from process launch through exit. CPU adds user and system time across
threads. Peak resident memory is the median of per-process peaks.

| Operation | Engine | Threads | Elapsed ms | CPU ms | Peak MiB |
| --- | --- | ---: | ---: | ---: | ---: |
| Summary | Gaut | 1 | 57.146 | 56.447 | 5.500 |
| Summary | Swift | 1 | 65.919 | 64.327 | 18.312 |
| Summary | Swift | 8 | 32.561 | 166.356 | 21.586 |
| Name search | Gaut | 1 | 62.183 | 61.186 | 5.812 |
| Name search | Swift | 1 | 85.224 | 83.231 | 18.375 |
| Name search | Swift | 8 | 52.252 | 180.591 | 21.852 |

Each operation used one warm-up per engine and 24 timed runs per engine.
All six engine orders ran four times, one process at a time. The tree
contained 20 groups of 30 folders with 100 regular file names per folder.
Each folder had one duplicate hard link and a sparse file. Every tenth
folder had a symbolic link. The 144 timed runs agreed on 60,000 regular
file names, 620 subdirectories, 60 symlinks, 1,478,106,000 logical bytes,
12,288,000 allocated bytes and zero read errors. Searching for `needle`
matched 6,000 names. An independent directory walk checked the totals
using file sizes, inode identities and 512-byte block counts.

Gaut streamed metadata and emitted JSON, including the first 20 ranked
matches for search. The Swift driver built with Swift 6.4.2 `-O` used
`scan` with `keepEntries` and `readLinkCounts` enabled, followed by
`countLinkedBlocksOnce()` and a single pass for totals and match counts.
FSQScan `Scanner.swift` SHA-256 was
`25d6f9b6b89b9c6acecf47fe60f41892695d00a1686b34d9da315058be114a63`.

Swift with eight workers finished first in both operations. Gaut used
less peak resident memory and CPU time on this tree. Retention, hard-link
handling and string matching differ between the two implementations.
The measurements cover warm scans and exclude GUI rendering, persistent
indexes and whole-volume scans. They cannot establish a general language
speed advantage.

## Empty Ethernet queue

On 2026-12-12, QEMU 11.1.0 on Apple Silicon ran the resident virt-net
compiler on a single emulated Cortex-A53. With an empty port, a blocking
receive waited for its two PL031 ticks. A nonblocking receive returned
after one check. Both requests preserved the posted RX buffer.

| Operation | Expected status | Median elapsed | Range |
| --- | --- | ---: | ---: |
| `receive` | 4, timed out | 1992.31 ms | 1968.51–2000.01 ms |
| `try_receive` | 6, empty | 15.48 ms | 15.31–15.98 ms |

Each 945-byte command-10 request selected port 0, a 60-byte window at
offset 48 and operation 2 or 4. The sender checked status and a zero
reply value. The host warmed each operation once and alternated the order
of six pairs within one boot, requiring a pass and the next ready marker.
Elapsed time runs from the serial write through that marker, including
compilation, installation and both cell entries. The difference measures
the waiting policy. The blocking deadline depends on the clock phase.
[Guest checks and interleaved counter](../tests/cases/ethernet.case)

In two separate boots with three empty requests each, QEMU consumed
78.07 ms of process CPU for the nonblocking run and 5801.44 ms for
the blocking run. CPU includes startup and shutdown. The original blocking
loop repeatedly read the used index and PL031 clock until the deadline.

## Blocking Ethernet receive

On 2026-12-12 the same QEMU machine received three consecutive 945-byte
command-10 requests per boot on empty port 0. Each request checked status
4 and a zero reply value. Three pairs of boots alternated the order of the
`df34b74` and interrupt-driven images. Each boot used the ordinary isolated
hub with default QEMU clocks. The guest requested PSCI shutdown each time.

| Three blocking requests | Median QEMU CPU (range) | Median elapsed |
| --- | ---: | ---: |
| Polling at `df34b74` | 5653.68 ms (5223.80–5966.73) | 5646.26 ms |
| Interrupt wait | 119.02 ms (81.34–137.93) | 6095.40 ms |

QEMU user plus system CPU, including startup and shutdown, fell 97.9%.
Elapsed time covers the first request through the last ready marker.
The original loop sampled the integer seconds counter. The new wait arms
a two-tick PL031 alarm. Both paths wait for the timeout when input is absent.

The [Ethernet regression](../tests/cases/ethernet.case) separately delays
replies with an 800 ms QEMU buffer filter and a fixed virtual instruction
cost. It checks that the first receiver sleeps, wakes before its alarm and
returns the complete frame. During a subsequent empty receive it allows
at most five CPU centiseconds in a 500 ms sample. The next queued serial
request must still complete a 128-byte round trip.

## Cell installation

On 2026-12-12 QEMU 11.1.0 ran the networkless `virt` machine with one
emulated Cortex-A53 and 128 MiB of RAM. The only change from `e6d3130`
was the Gaut OS RAM copy loop. It transfers an aligned 256 KiB slot in
32768 load/store pairs, down from 262144. Each installation still clears
the full 1 MiB private data arena.

| Work per boot | Median process CPU in ms (range) | Median elapsed in ms |
| --- | ---: | ---: |
| 128 installs and retirements, byte copy | 197.24 (196.44–244.95) | 199.88 |
| 128 installs and retirements, aligned copy | 97.27 (97.03–99.73) | 100.13 |
| Counter owner and 32 requests, byte copy | 639.56 (622.27–743.54) | 626.53 |
| Counter owner and 32 requests, aligned copy | 604.39 (598.97–659.67) | 592.30 |

Each workload warmed both images once and alternated their order for ten
pairs of boots. CPU includes QEMU user and system time from launch to exit.
Every transcript matched exactly and each guest requested PSCI SYSTEM_OFF.
The 50.7% CPU saving in the installation workload translated to 5.5% in
the serial workload, which also compiles, enters cells and handles I/O.
The latter ranges overlap. These results describe the emulated OS only.

Build the [installation workload](../tests/benchmarks/cell_install.gaut)
with the same retained compiler against each version of the platform module.
For the baseline, supply the same benchmark file in the `e6d3130` checkout.

```
./dist/gaut run . build dist/gaut-os.img gaut-os tests/benchmarks/cell_install.gaut /tmp/install.img
qemu-system-aarch64 -machine virt,virtualization=off -cpu cortex-a53 -m 128M \
  -display none -monitor none -nic none -no-reboot -serial stdio \
  -trace arm_psci_call -kernel /tmp/install.img
```

The guest prints `128` and LF after checking the last code and data words
at every installation and comparing the entire final image. For the serial
workload, boot the corresponding resident compiler with the same options.
Send one `cell-owner-v2` frame for `os/examples/counter/owner.gaut`,
32 `cell-request-v2` frames for `os/examples/counter/increment.gaut` and
16 zero bytes. Require all 33 passes and the exact counter sequence 1–32.

## Consecutive sender requests

On 2026-12-12 the networkless machine above ran the same counter owner and
32 command-10 requests per boot. Sender A was the public
[`increment.gaut`](../os/examples/counter/increment.gaut). Sender B changed
only its payload digit from 1 to 2 in the encoded frame. Each sender frame
was 1475 bytes. The UART input was 48075 bytes per boot including the
859-byte owner and the shutdown frame. Every response had to contain the
correct running total, verdict and next ready marker.

| Input order | Sender builds before → after | Median QEMU CPU before → after | Median elapsed before → after | Lower CPU in paired boots |
| --- | ---: | ---: | ---: | ---: |
| A × 32 | 32 → 1 | 628.69 → 580.27 ms | 615.94 → 562.67 ms | 9/10 |
| AABB × 8 | 32 → 16 | 632.93 → 608.14 ms | 617.71 → 598.68 ms | 8/10 |
| AB × 16 | 32 → 32 | 668.45 → 685.65 ms | 638.64 → 664.21 ms | 4/10 |

Each input order warmed `79fc917` and the new image once, then alternated
the order of ten pairs of boots. Times include startup, serial transfer,
compilation, installation, execution and shutdown. Median process CPU fell
7.7% for identical requests and 3.9% for pairs. It rose 2.6% for alternating
requests, which compare and save frames without skipping any build. All
three timing ranges overlap between versions. The counts are deterministic
and timing is sensitive to host load.

Separate QEMU execution traces counted entries into `request.build` on
both unmodified images. We excluded blocks stopped before entry and
subtracted one owner build per boot. A separate UART marker at the build
call produced the same counts. The [regression](../tests/cases/sender-reuse.case)
uses a [test-only Gaut module](../tests/fixtures/sender-builds/observe.gaut)
to mark calls while forwarding them to the maintained compiler.
The [memory contract](OS.md#consecutive-sender-requests) uses the inactive
input bank. No additional fixed arena or second image is reserved.

## Four-way native benchmark with Rust

On 2026-12-10 an Apple M4 running macOS 27.2 compared the current native arm64
Gaut programs with the same integer and FNV-1a C references at `-O2` and `-O3`,
and Rust references compiled with `rustc -C opt-level=3 -C target-cpu=native`.
All four binaries for each workload consumed the same input file and were
required to produce the same eight little-endian output bytes. The integer
workload performs 50 million xorshift64 updates; the hash workload processes
512 passes over 64 KiB (32 MiB total). Gaut was built with the retained
compiler and the `macos` profile. The host used Apple Clang 21.0.0 and rustc
1.87.0. The integer input was `0x7ad8db373fb1a20d`, producing
`0x0596f8ed643d42a2`; hash input byte `i` was `(i * 37 + 11) mod 256`,
producing `0x65be784b00222325`. The C and Rust reference sources are shown
below.

The runner warmed each executable once, then ran 24 balanced-order rounds and
recorded child user plus system CPU time, including startup and I/O. Each C
reference used `-mcpu=native`, matching Rust's CPU target. All 96 timed
invocations per workload (192 total) exited successfully and matched the
expected output. The host was busy during the run: load averages were about 7,
and background CPU activity changed substantially. The wide ranges and within-run
drift make these medians unsuitable for ranking implementations; they are a
smoke baseline only.

| Workload | Gaut median (range) | C `-O2` median (range) | C `-O3` median (range) | Rust `-O3` median (range) |
| --- | ---: | ---: | ---: | ---: |
| Integer | 77.598 (76.685–108.412) ms | 78.613 (76.659–96.940) ms | 77.680 (76.621–90.180) ms | 78.023 (77.044–86.987) ms |
| Hash | 39.118 (35.433–43.555) ms | 38.722 (35.252–42.460) ms | 38.758 (35.513–42.991) ms | 38.814 (35.613–45.396) ms |

The timing runner accepts these four executables in order: Gaut, C `-O2`, C
`-O3`, Rust `-O3`. For a new measurement, first build the Gaut runner and
benchmark sources and save the reference source listings below as `integer.c`,
`hash.c`, `integer.rs`, and `hash.rs`. Compile Rust with
`rustc -C opt-level=3 -C target-cpu=native`, and pass a shared input and expected
output file after the four binaries. Rust is an optional benchmark reference;
it is not part of the compiler or OS build path.

```sh
./dist/gaut build tests/benchmarks/timing /tmp/timer macos
./dist/gaut build tests/benchmarks/integer.gaut /tmp/integer-gaut macos
./dist/gaut build tests/benchmarks/hash.gaut /tmp/hash-gaut macos
clang -std=c11 -O2 -arch arm64 -mcpu=native integer.c -o /tmp/integer-c-o2
clang -std=c11 -O3 -arch arm64 -mcpu=native integer.c -o /tmp/integer-c-o3
rustc -C opt-level=3 -C target-cpu=native integer.rs -o /tmp/integer-rust-o3
clang -std=c11 -O2 -arch arm64 -mcpu=native hash.c -o /tmp/hash-c-o2
clang -std=c11 -O3 -arch arm64 -mcpu=native hash.c -o /tmp/hash-c-o3
rustc -C opt-level=3 -C target-cpu=native hash.rs -o /tmp/hash-rust-o3
/tmp/timer /tmp/integer-gaut /tmp/integer-c-o2 /tmp/integer-c-o3 /tmp/integer-rust-o3 integer.input integer.expected
/tmp/timer /tmp/hash-gaut /tmp/hash-c-o2 /tmp/hash-c-o3 /tmp/hash-rust-o3 hash.input hash.expected
```

Gaut keeps performance policy out of source syntax. Optimizer work must not add
types, keywords, aliases, hidden allocation, or a second lowering for a
canonical primitive. A backend change is accepted only when an ordinary Gaut
program demonstrates the need and the retained compiler still reaches the
Gaut-native fixed point.

## Cost of tracking local block addresses

On the same M4, two compilers built the native compiler source from
`6c01f94` for macOS. The compiler with direct fixed-block checks took
13.43 ms median child CPU time (12.65–14.25 ms). The compiler which also
tracks local variables took 14.68 ms (13.75–15.66 ms). Twelve timed pairs
alternated the order, using full builds and the same input tree. Both
produced the same executable bytes. The local analysis uses compiler
workspace to compare branch paths and scans loop bodies for assignments.
An `else` reuses the incoming branch snapshot. Even with 256 scalar slots
and 64 nested branches, the snapshots occupy at most 263168 bytes of the
existing 4 MiB build workspace.

The integer and hash programs retained the exact executables timed above.
The same byte comparison passed for the NVDLA board, its resident OS
and the accelerator cell against the direct-checking compiler.

## Checking fixed-block arguments

On 2026-12-12 an Apple M4 used the `308a147` compiler and the new compiler
to build the same updated `gaut/native` sources for macOS. Both produced
the same 151985-byte executable. Each mode warmed both compilers once and
alternated their order for 20 pairs. Times are child user plus system CPU.
Each compiler kept its own cache. Every timed incremental invocation reused
all 16 modules.

| Mode | Previous median (range), ms | New median (range), ms |
| --- | ---: | ---: |
| Full | 15.660 (15.210–16.445) | 15.850 (15.397–16.487) |
| Warm incremental | 6.395 (6.012–6.763) | 6.527 (6.279–6.954) |

The medians increased 1.2% and 2.1% with overlapping ranges. The cache grew
from 470032 to 503664 bytes. The compiler records a 40-byte fact for each
tracked argument or unconditional parameter access in its existing 4 MiB
workspace. It walks the slot allocator's topological order backwards to
compute a required byte span and the permitted address alignments for each
accessed parameter. The temporary index takes 16 bytes per function and
each such parameter takes 32 bytes. A shared callee contributes its summary
once per relevant argument, independent of the number of deeper call paths.

Nineteen target outputs matched `308a147` byte for byte. The integer and
hash workloads matched for macOS, Linux and Gaut OS. The fixed-block call,
dynamic address and alias fixtures matched for all four profiles, and the
NVDLA application matched for the child profile. The compiler emits no
runtime instructions for this check. [Rules](GAUT-SPEC.md#8-canonical-memory-primitives)
· [Incremental regression](../tests/cases/incremental-build.case)

## Byte counts for host I/O

On 2026-12-12 the same M4 procedure compared `e67bb23` with the compiler
checking constant byte counts. Both built the same updated `gaut/native`
sources for macOS. Each mode alternated the order of 20 pairs after warmup.

| Mode | Previous median (range), ms | New median (range), ms |
| --- | ---: | ---: |
| Full | 14.969 (14.728–15.503) | 15.025 (14.804–15.867) |
| Warm incremental | 6.118 (5.993–6.519) | 6.115 (6.026–6.649) |

Both changes were under 0.4% with overlapping ranges. One more 32-byte
access record brought the cache from 504808 to 504840 bytes. The parser
keeps the preceding operand in the existing expression frame. Byte counts
use the same access table as loads and stores. Counts exceeding the entire
917504-byte arena share one impossible width before conversion to 32 bits.

The 19 outputs above and seven more I/O outputs were identical to the
previous compiler's output. These include all four profiles for writes and
all three profiles supporting reads. The [serial test](../tests/cases/fixed-memory-io.case)
checks device order and distinguishes raw and framed zero-byte reads.

## One analysis of fixed blocks

On 2026-12-12 an Apple M4 compared `fc8c6da` and the revised compiler on
the same updated `gaut/native` source. Each mode warmed both compilers
once and then ran 40 pairs, balancing first place across the two variants
of the source and the two compilers. Each compiler used a separate output
and cache. The table gives child user plus system CPU time in milliseconds.

| Mode | Previous median (range) | New median (range) | Lower CPU in pairs |
| --- | ---: | ---: | ---: |
| Full | 15.1205 (14.921–15.691) | 14.415 (14.145–15.982) | 39/40 |
| Change emitter | 11.085 (10.939–11.913) | 10.564 (10.381–11.317) | 40/40 |
| Reuse all 16 modules | 6.1935 (6.049–6.525) | 6.1635 (6.058–6.543) | 24/40 |

The first pass already checks every function. It records requirements for
the call graph, including modules restored from cache. Final emission no
longer copies the address of each local at branches, scans loop bodies for
assignments or reconstructs expression facts. It still validates names,
arities, frame layout and instruction counts.

The edit workload alternately inserted and removed `drop load64(state);`
at the start of `emit_word` in a temporary source copy. The change shifted
call destinations. Both compilers emitted seven modules and reused nine
each time. Each of the 240 timed builds matched a clean reference for its
source. Median CPU fell 4.67% for full builds and 4.70% for the edit.
Unchanged warm builds already skip the parser. Their ranges overlap and
the median difference was under 0.5%. Both warm caches used 505512 bytes.
[Unreachable function checks](../tests/cases/unreachable-functions.case)
· [Branch and loop checks](../tests/cases/fixed-memory-alias.case)

## Native execution after the analysis changes

On 2026-12-12 the Apple M4 ran macOS 27.2.1, Apple Clang 21.0.0 and rustc
1.87.0. The integer and hash executables from Gaut matched `e67bb23` and
`fc8c6da` byte for byte. The [four-way procedure](#four-way-native-benchmark-with-rust)
used the same inputs, expected eight-byte outputs and native CPU flags as
on December 10. After the QEMU runs ended, the first 24 rounds used Gaut,
C `-O2`, C `-O3`, Rust `-O3` in the runner's argument list. Another 24
rounds reversed the argument list and workload order. The runner warmed
each executable and rotated and reversed the execution order within each
run. All 384 timed invocations returned the expected bytes and exited
successfully.

| Workload | Gaut | C `-O2` | C `-O3` | Rust `-O3` |
| --- | ---: | ---: | ---: | ---: |
| Integer, median ms | 73.299 | 69.572 | 69.534 | 69.743 |
| Hash, median ms | 33.922 | 31.766 | 31.853 | 32.255 |

Gaut used 5.1–5.4% more median CPU time on integer and 5.2–6.8% more
on hash. Both runs showed the same direction. The machine was busy, with
one-minute load averages from 6.0 to 8.7. These measurements cover two
workloads and include startup and I/O.

Before the constant-operand changes, Gaut's integer loop contained 21
instructions and the inner hash loop contained 19. Both C optimization
levels used five and six respectively. Gaut loaded the shift count,
shifted and then applied XOR. Clang used one shifted XOR. The Gaut hash
loop also materialized its buffer base and constants on every iteration.
Instruction counts alone cannot establish the cause of timing differences.

## AArch64 constant operands

The emitter uses 12-bit unsigned immediates for the right operand of
`add`, `sub`, `eq` and `lt`, including a field shifted by 12 bits.
It splits fixed block addresses into the page displacement from the arena
register and an optional byte displacement within the page. A literal
shift uses the low six bits of the count. The existing operand record
can hold one pending shift. An arithmetic, logical or compare instruction
that supports this right operand can consume the shift directly. Other
consumers materialize the shifted word, including when spilling before a
call. Explicit loads and device effects still execute in source order.

The [capacity case](../tests/cases/constant-operands.case) expands
`x = add(bitxor(x, shr(x, 7)), 4095);` across ten modules. The old
compiler emitted eight instructions per update and the revised compiler
emits five. At 7900 updates the Linux image fell from 253952 to 159744
bytes. At 8800 updates `ed309cc` failed on all four profiles. The same
281979 source bytes now fit on all four without changing the 256 KiB
limit. macOS, AArch64 Linux and a Gaut OS child produced the expected
word `0x9e3779b9433a0a7e` from `0x9e3779b97f4a7c15`.

### Code size and build time

Both compilers built the same revised sources. The counts exclude
padding and the 120-byte Linux ELF header. The NVDLA cell uses the child
profile. The compiler board images use the freestanding profile.

| Program | Instructions with `ed309cc` | Revised | Reduction |
| --- | ---: | ---: | ---: |
| Linux native compiler | 29263 | 27555 | 5.84% |
| Gaut OS compiler | 32021 | 30251 | 5.53% |
| virt-net compiler | 33888 | 32049 | 5.43% |
| NVDLA resident compiler | 33772 | 31900 | 5.54% |
| NVDLA cell | 357 | 326 | 8.68% |

On December 12, 2026, an Apple M4 built the revised `gaut/native` for
macOS. After warmup, 40 pairs alternated compiler order. Each result
matched that compiler's clean reference. Median child CPU fell from
14.614 to 14.233 ms for full builds and from 6.244 to 5.871 ms with all
16 modules reused. Each compiler had its own cache.

### Execution time

On the same M4 running macOS 27.2.1, the [Gaut timer](../tests/benchmarks/timing/main.gaut)
compared two Gaut builds, Apple Clang 21.0.0 at two optimization levels
and rustc 1.87.0. Each value is the median child user plus system CPU
time over 80 samples, including startup and I/O. All 800 timed processes
exited successfully and returned the expected eight bytes.

| Workload | Gaut `ed309cc` | Revised Gaut | C `-O2` | C `-O3` | Rust `-O3` |
| --- | ---: | ---: | ---: | ---: | ---: |
| Integer, ms | 71.126 | 70.095 | 69.941 | 70.000 | 70.1575 |
| Hash, ms | 33.179 | 32.3695 | 31.6905 | 31.735 | 31.987 |
| Integer loop instructions | 21 | 14 | 5 | 5 | 5 |
| Inner hash loop instructions | 19 | 14 | 6 | 6 | 7 |

Median CPU fell 1.45% for integer and 2.44% for hash. Revised Gaut used
less CPU than the previous build in 63 and 69 of the 80 paired rounds,
respectively. Integer medians were within 0.23% of all three references.
Hash used 2.14% more CPU than C `-O2`, 2.00% more than C `-O3` and 1.20%
more than Rust. The hash gap to C `-O2` varied from 2.75% in the first
series to 0.25% in the second. These figures describe two workloads on
one machine. The one-minute load average was about 2.0 to 2.5.

Use the [same sources, flags and inputs](#four-way-native-benchmark-with-rust).
Also build the two Gaut workloads with the compiler from `ed309cc`.
Pass five executable paths followed by the input and expected output paths.
For the first series use the table order, integer then hash. For the second
use C `-O3`, revised Gaut, Rust, previous Gaut and C `-O2`, hash then integer.
Each invocation warms every program once. Across 40 rounds each program
runs in each position eight times and precedes each other program 20 times.

## Separate buffer and count arguments

On 2026-12-12 the Apple M4 compared `a93f2f7` and the compiler that
checks separate buffer and count arguments. Both built the same revised
`gaut/native` sources for macOS. After one warmup per compiler, 40 pairs
alternated the compiler order in each mode. All 160 timed builds produced
the same 135569-byte executable. The warm builds used separate caches
and reused all 16 modules each time.

| Mode | Previous median CPU (range), ms | Revised median CPU (range), ms | Change |
| --- | ---: | ---: | ---: |
| Full | 14.5555 (14.298–14.943) | 14.646 (14.423–15.245) | +0.62% |
| Warm incremental | 6.2215 (5.721–6.995) | 6.3365 (5.864–6.738) | +1.85% |

These are child user plus system CPU times. Both ranges overlap. The
cache grew from 516408 to 553944 bytes. Its additional 32-byte records
preserve constant arguments and the operands of transfers with parameter
counts. In the existing compiler workspace the temporary function index
uses 24 bytes per function, up from 16. Each distinct parameter pair
with a required transfer needs 40 bytes. The argument lookup reuses the
parser's local table between passes.

The [branching call test](../tests/cases/fixed-memory-pairs.case) has
60 levels. Each forwards two calls, adding one byte to either the
address or the count. The compiler combines their requirements per
function instead of walking 2^60 paths. A 64-byte block accommodates
an initial count of four. Five fails at the invoking call. Neither
program executes the calls.

The checks emit no runtime instructions. The integer and hash executables
for macOS, Linux and Gaut OS matched `a93f2f7` byte for byte.

## Indexed block accesses

On 2026-12-12 an Apple M4 compared `089a577` and the compiler that
substitutes a base and an index at the same call. Both compiled the
same revised `gaut/native` sources. Each mode warmed both compilers once
before 40 pairs in alternating order. All 160 timed builds matched the
same 151985-byte macOS executable. Each warm build reused 16 modules.

| Mode | Previous median CPU (range), ms | Revised median CPU (range), ms |
| --- | ---: | ---: |
| Full | 15.428 (15.203–16.530) | 15.4405 (15.183–17.011) |
| Warm incremental | 6.481 (6.368–7.196) | 6.4775 (6.353–6.738) |

The changes in median child user plus system CPU were below 0.1% with
overlapping ranges. Separate caches grew from 558240 to 558816 bytes.
The existing 32-byte record can identify a base and one signed index
while retaining a full 64-bit displacement. Equal symbolic addresses
share one required range and alignment mask per function.

The retained macOS compiler crossed a 16 KiB text segment boundary and
grew from 135569 to 151985 bytes. The Linux compiler grew from 114688
to 118784 bytes. The Gaut OS compiler stayed at 126976 bytes. The
integer and hash programs matched their earlier bytes for all three
profiles. The checks add no instructions to the compiled applications.
[Indexed access cases](../tests/cases/fixed-memory-index.case) ·
[Incremental edits](../tests/cases/incremental-build.case)

## Scaled indices and byte counts

On 2026-12-12 the Apple M4 compared `d6bb7eb` and the compiler checking
constant strides. Both compiled the same updated `gaut/native` sources.
After warmup, 40 pairs in each mode alternated compiler order. All 160
timed macOS builds produced identical 151985-byte executables. Each warm
build reused all 16 modules in its own compiler's cache.

| Mode | Previous median CPU (range), ms | Revised median CPU (range), ms |
| --- | ---: | ---: |
| Full | 15.8175 (15.666–16.357) | 15.8085 (15.646–16.024) |
| Warm incremental | 6.5245 (6.397–7.162) | 6.5385 (6.410–7.212) |

Median child user plus system CPU changed by −0.06% and +0.21%.
Both ranges overlap. The caches used 569048 and 569208 bytes. The
compiler reuses 2048 bytes between the local facts and module directory
for a hash table. An entry in the fixed build workspace takes 24 bytes
per distinct combination of base, index slot and non-unit stride. The
corresponding cache entry takes 16 bytes. The compiler checks the
complete key when entries share a bucket. Strides of one and minus
one retain the compact representation.

The retained Linux compiler grew from 118784 to 122880 bytes and the
Gaut OS compiler from 126976 to 135168. On macOS the compiler stayed
at 151985 bytes. The integer and hash programs matched the previous
executables on all three targets. The new checks run at compile time.
An unknown stride or a product of two independent parameters still
requires explicit validation.
[Regression cases](../tests/cases/fixed-memory-scale.case) ·
[Cache format](HOST-TOOLS.md#incremental-builds)

## AArch64 memory operands

The [address fixture](../tests/fixtures/codegen-baseline/address.gaut)
exercises the same memory primitives as the compiler, OS and device
drivers. A read of `load64(add(base, shl(index, 3)))` now lowers to
`ldr x10, [x1, x2, lsl #3]` once the inputs are in registers. The
previous compiler added the shifted index to the base in a separate
instruction. A multiplication by a literal power of two on the right
can supply the same shift under 64-bit wrapping arithmetic.

The [selector](../gaut/compiler/operands.gaut) accepts an unsigned
offset of up to 4095 elements, a signed byte displacement from −256
through 255, or a register with either no shift or the element-size
shift. It preserves the page addition for large offsets such as
`0x12000`. The parser defers only the last arithmetic operation on the
address. Explicit loads, calls and platform effects retain their
positions. The [ordering test](../tests/fixtures/address-operands/uart.gaut)
reads `abc` from PL011 while computing the value, base and index of a
store. It must write exactly `>bCA`.

### Generated code

Both `c506131` and the revised compiler built the same revised sources.
The instruction counts exclude padding and the 120-byte header on
Linux. File sizes include padding. The first two rows use Linux ELF,
the next three use freestanding images, and the NVDLA cell uses the
child profile.

| Program | Instructions before → after | File bytes before → after |
| --- | ---: | ---: |
| Linux native compiler | 30651 → 29663 | 122880 → 118784 |
| Linux hosted compiler | 27722 → 26844 | 114688 → 110592 |
| Gaut OS compiler | 33347 → 32313 | 135168 → 131072 |
| virt-net compiler | 35145 → 34071 | 143360 → 139264 |
| NVDLA resident compiler | 34996 → 33883 | 143360 → 139264 |
| NVDLA cell | 326 → 315 | 4096 → 4096 |
| Linux address fixture | 77 → 68 | 4096 → 4096 |

The retained `c506131` compiler originally produced a 139264-byte
image for each optional board from its own sources. The two revised
board images also occupy 139264 bytes. The one-page savings in the
table measure instruction selection on identical source.

The [capacity check](../tests/cases/address-operands.case) calls 16
modules from one entry module. Each call updates the same 64-bit word
within its own block 480 times and checks the final value. With 390
updates per module the Linux file shrank from 225280 to 176128 bytes.
With 480 updates, `c506131` rejected the 378499 bytes of Gaut source
on every profile. The revised compiler accepted all 7680 updates
under the existing 256 KiB output limit. The resulting files occupy
234065 bytes on macOS, 217088 bytes for Linux and the freestanding
board, and 212992 bytes for the child.

### Build and execution time

On December 12, 2026 an Apple M4 running macOS 27.2.1 built the revised
`gaut/native` with both compilers. In each mode 40 timed pairs alternated
compiler order after warmup. Each file matched its compiler's clean
reference. All warm builds reused all 17 modules in separate caches.
Median child CPU time for a full build fell from 16.126 to 16.027 ms
(−0.61%, lower in 31 of 40 pairs). Warm incremental builds went from
6.6975 to 6.7095 ms (+0.18%, lower in 22 pairs).

On the same machine, the [five-program timing procedure](#execution-time)
used `c506131` as the previous Gaut compiler and the same
[reference inputs, sources and flags](#four-way-native-benchmark-with-rust).
The controls used Apple Clang 21.0.0 and rustc 1.87.0. All 800 timed
processes returned the expected eight bytes and exited zero. Each time
below is the median of 80 child CPU samples including startup and I/O.
No emulator ran during measurement.

| Workload | Gaut `c506131` | Revised Gaut | C `-O2` | C `-O3` | Rust `-O3` |
| --- | ---: | ---: | ---: | ---: | ---: |
| Integer, ms | 75.426 | 75.406 | 74.9865 | 74.8485 | 75.3145 |
| Hash, ms | 34.3855 | 34.3455 | 34.207 | 34.1895 | 34.4835 |
| Integer loop instructions | 14 | 14 | 5 | 5 | 5 |
| Inner hash loop instructions | 14 | 13 | 6 | 6 | 7 |

The two Gaut integer executables were byte-identical. Their 0.03%
difference measures run variation. In the hash loop an indexed byte
load replaced an addition and a load. Median CPU fell 0.12% and the
new build used less CPU in 48 of 80 pairs. The first series measured
a 0.11% increase and the second a 0.31% decrease. The smaller loop
did not yield a consistent timing improvement.

Both Clang levels emitted identical hot loops for each workload.
Revised Gaut used 0.56% and 0.74% more CPU than the two C medians for
integer, and 0.40% and 0.46% more for hash. Relative to Rust the changes
were +0.12% and −0.40%. These small differences describe this run only.

## AArch64 conditional branches

When the entire condition is an equality or an unsigned less-than
comparison, the [selector](../gaut/compiler/operands.gaut) emits a
comparison followed immediately by a branch on the false condition.
For example, the integer loop now ends its test with `CMP` and `B.HS`.
The previous sequence used `CMP`, `CSET` and `CBZ`. With a zero literal
still available, `eq(x, 0)` and `eq(0, x)` can use `CBNZ` directly.
`lt(0, x)` can use `CBZ`. An ordinary word condition still uses `CBZ`.

The [branch fixture](../tests/fixtures/codegen-baseline/branch.gaut)
uses five comparisons as conditions and two in a sum. The guest
counts one `B.HS`, one `B.NE`, one `CBZ`, two `CBNZ` and two `CSET`
instructions. The [execution tests](../tests/cases/direct-branches.case)
also check a branch spanning more than 32767 instructions, calls,
spills, nested loops and ordered PL011 input. Each byte of `+az+za.bb`
is consumed once and the output is exactly `+az<+za>.bb=`.

### Image capacity

An entry module calls 16 functions in separate modules. Each starts
with `x = 0`, executes 590 copies of `if lt(x, 511) { x = add(x, 1); }`
and checks the final value. The previous compiler, `bdd4821`, rejected
this 312931-byte project on all four profiles. Both compilers accepted
the same functions when the entry point did not call them.

The revised compiler fits all 9440 conditions in a 250481-byte macOS
file and 229376 bytes each for Linux, the board and the child. For a
boundary check, distribute the statements evenly among the 16 functions
and give the first few functions one extra statement for any remainder.
Each added statement costs 24 bytes on Linux, down from 28. The largest
accepted Linux build changed from 9305 to 10855 statements (+16.66%).
Both files occupy 262144 bytes with padding. Both compilers rejected
one additional statement. These counts apply to this fixture only.

Both compilers built the same revised source for the following rows.
Instruction counts exclude padding and the 120-byte ELF header on Linux.

| Program | Instructions before → after | File bytes before → after |
| --- | ---: | ---: |
| Linux native compiler | 29946 → 29453 | 122880 → 118784 |
| Linux hosted compiler | 27127 → 26645 | 110592 → 110592 |
| Gaut OS compiler | 32596 → 32018 | 131072 → 131072 |
| virt-net compiler | 34354 → 33754 | 139264 → 135168 |
| NVDLA resident compiler | 34166 → 33578 | 139264 → 135168 |
| NVDLA cell | 315 → 308 | 4096 → 4096 |
| Linux branch fixture | 68 → 59 | 4096 → 4096 |

The retained Linux native compiler from `bdd4821` already occupied
118784 bytes. The size difference in the first row measures how much
space the two compilers need to encode the same expanded sources.

### Compiler time and loop measurements

On December 12, 2026 an Apple M4 on macOS 27.2.1 built the revised
`gaut/native` with both compilers. Each series alternated order across
40 timed pairs per mode after warmup. The second series reversed the
mode order and the first compiler. Every output matched its own clean
reference. The two caches each reused all 17 modules on warm builds.
The table gives median child CPU time in milliseconds.

| Series | Full before → after | Change | Warm before → after | Change |
| --- | ---: | ---: | ---: | ---: |
| 1 | 16.2665 → 16.1395 | −0.78% | 7.0115 → 6.7095 | −4.31% |
| 2 | 16.0100 → 15.8995 | −0.69% | 6.7050 → 6.4710 | −3.49% |

The revised compiler used less CPU in 66 of 80 full build pairs and
75 of 80 warm build pairs. The [five-program timer](#execution-time)
compared the two Gaut builds, Apple Clang 21.0.0 and rustc 1.87.0 with
the [same reference sources, inputs and flags](#four-way-native-benchmark-with-rust).
All 800 timed processes returned the expected eight bytes and exited
zero. Each median includes startup and I/O across 80 runs. No emulator
was running during measurement.

| Workload | Gaut `bdd4821` | Revised Gaut | C `-O2` | C `-O3` | Rust `-O3` |
| --- | ---: | ---: | ---: | ---: | ---: |
| Integer, ms | 75.634 | 75.717 | 75.6585 | 75.704 | 75.8875 |
| Hash, ms | 34.418 | 34.425 | 34.3575 | 34.397 | 34.5835 |
| Integer loop instructions | 14 | 13 | 5 | 5 | 5 |
| Inner hash loop instructions | 13 | 12 | 6 | 6 | 7 |

The two Gaut medians increased by 0.11% and 0.02%. In paired rounds
the revised programs used less CPU 43 and 42 times respectively.
The middle half of paired changes spanned −0.35% to +0.30% for integer
and −0.28% to +0.59% for hash. These runs show a smaller instruction
sequence without establishing a speedup on either workload.
Clang emitted identical hot loops at both levels. Relative to C
`-O2`, C `-O3` and Rust, Gaut's median changes were +0.08%, +0.02% and
−0.22% for integer and +0.20%, +0.08% and −0.46% for hash.

## AArch64 local destinations

The [emitter](../gaut/compiler/emitter.gaut) records a result's final
instruction and its position in the existing operand descriptor. It can
then change just the destination of that instruction when the next
consumer assigns the result to a register local. For example, the
integer loop now increments its counter with `ADD X26, X26, #1`.
Previously it used `ADD X10, X26, #1` followed by `MOV X26, X10`.
No instruction moves across a read, write, call or branch. Literal
moves, stack reloads and pending shifts can take the destination as
they are emitted.

The [loop measurement](../tests/support/codegen_metrics.gaut) checks
that both additions update their first operand in place. It rejects a
register copy or a frame or evaluation-stack access inside that loop.
The [execution case](../tests/cases/local-destinations.case) covers a
callee that uses its own loop registers, a repeated argument across
calls, spills, numeric comparisons, indexed loads and PL011 I/O.

### Output capacity

Each of 16 modules contains a loop with 2400 copies of `x = add(x, 1);`.
The loop runs twice and checks that the result is 4800. An entry module
calls all 16 functions. The 17 sources total 462899 bytes. The previous
compiler, `20eb4fa`, rejected this project on all four profiles. Both
compilers accepted it when the 16 functions were unreachable. The
revised compiler produced 184817 bytes for macOS and 159744 bytes each
for Linux, the board and the child. All still use a 262144-byte limit.

To locate the Linux boundary, distribute the updates evenly among 28
functions in separate modules, with one extra update in each of the
first few functions for a remainder. Each function checks twice its
own update count. The largest successful build grew from 32183 to
64451 updates. One more update failed in each version. The last
update cost eight bytes before and four bytes after. These limits
apply to this program shape.

Both compilers built the same revised sources for the following rows.
Instruction counts exclude padding and the 120-byte Linux ELF header.

| Program | Instructions before → after | File bytes before → after |
| --- | ---: | ---: |
| Linux native compiler | 29618 → 29087 | 118784 → 118784 |
| Linux hosted compiler | 26810 → 26378 | 110592 → 106496 |
| Gaut OS compiler | 32183 → 31637 | 131072 → 126976 |
| virt-net compiler | 33919 → 33342 | 139264 → 135168 |
| NVDLA resident compiler | 33743 → 33176 | 135168 → 135168 |
| NVDLA cell | 308 → 299 | 4096 → 4096 |
| Linux branch fixture | 59 → 52 | 4096 → 4096 |

### Time to build and run

On December 12, 2026 an Apple M4 running macOS 27.2.1 built the same
revised `gaut/native` project using both compilers. Each series alternated
the compiler order across 40 pairs after warmup. The second series also
reversed the first compiler and build mode. Every build matched its own
clean reference. Every warm build reused all 17 modules. Each cache
occupied 579040 bytes. The table reports median child CPU milliseconds.

| Series | Full before → after | Change | Warm before → after | Change |
| --- | ---: | ---: | ---: | ---: |
| 1 | 16.0705 → 16.2410 | +1.06% | 6.4690 → 6.6435 | +2.70% |
| 2 | 16.0115 → 16.1835 | +1.07% | 6.4595 → 6.6700 | +3.26% |

The new compiler took more CPU time in both series. It won 11 of
80 full pairs and two of 80 warm pairs. These runs do not isolate
the source of the warm-build cost.

With the emulators stopped, the [Gaut timer](../tests/benchmarks/timing/main.gaut)
ran two 40-round series with the second series reversing workload order
and permuting the five executable arguments. Each executable appeared
in each position eight times per series. All 800 timed processes exited
zero and produced the expected eight bytes. Medians include startup
and I/O. Apple Clang 21.0.0 and rustc 1.87.0 used the
[same native settings and inputs](#four-way-native-benchmark-with-rust).

| Workload | Gaut `20eb4fa` | Revised Gaut | C `-O2` | C `-O3` | Rust `-O3` |
| --- | ---: | ---: | ---: | ---: | ---: |
| Integer, ms | 75.6275 | 75.5445 | 75.4810 | 75.4840 | 75.7065 |
| Hash, ms | 34.3800 | 34.3490 | 34.3170 | 34.3315 | 34.5370 |
| Integer loop instructions | 13 | 9 | 5 | 5 | 5 |
| Inner hash loop instructions | 12 | 10 | 6 | 6 | 7 |

Gaut's medians decreased by 0.11% and 0.09%. The revised programs
used less CPU in 50 and 44 of 80 paired rounds respectively. The
middle half of paired changes spanned −0.52% to +0.32% for integer
and −0.57% to +0.29% for hash. The smaller code therefore has no
clear execution-time advantage in these runs. Both C levels emitted
the same hot loops. Relative to C `-O2`, C `-O3` and Rust the Gaut
medians differed by +0.08%, +0.08% and −0.21% for integer and +0.09%,
+0.05% and −0.54% for hash. Gaut still constructs the integer bound
and the hash multiplier inside their respective loops.

## AArch64 loop literals

The [selector](../gaut/compiler/operands.gaut) can prepare the first
five distinct wide literal operands of an outer loop nest in `x3`
through `x7`. It emits their moves before the condition. A back edge
returns to the condition, skipping the moves. The four registers for
local variables and the six expression registers remain available.
The calling convention needs no extra saves. A user call or platform
effect anywhere in the nest cancels the plan. An explicit memory
access can still use a prepared address without moving the access.

Immediate and shifted operands are selected first. A literal that
initializes a local directly stays in its destination. Additional
values use the original moves. A skipped loop can now pay for
preparing up to five literal words, even when their uses are skipped.
Only repeated materializations of the same word reduce static size.

The [nested loop check](../tests/cases/loop-constants.case) counts
two backward branches and six high-chunk `MOVK` instructions. None
are inside either loop. Previously the ELF contained nine such
instructions and 61 instructions in total, now 57. In the PL011
[example](../tests/fixtures/loop-constants/uart.gaut), the first
loop went from 24 instructions to 14, keeping the status load,
data load and output store. The following loop with `host.write`
retained all 244 of its instruction bytes.

### Image and workspace cost

An entry module calls 16 functions in separate modules. Each function
starts at 37, applies 860 copies of `x = bitxor(x, 0x123456789abcdef0);`
per iteration, runs three iterations and verifies 37. The 442403 bytes
of source were rejected on every profile by `a7209ce`. The revised
compiler produced 86321 bytes for macOS and 61440 for Linux, board
and child. At 720 copies per module both Linux builds fit, falling
from 233472 bytes to 49152. In a separate 672-loop project the Linux
ELF fell from 217088 bytes to 196608.

The compiler itself grew. The table compares released artifacts, so
the new sizes include analysis, emission and cache support. Compiling
the same revised sources with the two compilers removed just two
instructions from the default resident image and none from the
Linux native compiler. Each prepared literal adds 24 bytes to the
existing compilation workspace and 16 to the incremental cache.

| Retained artifact | Before, bytes | After, bytes |
| --- | ---: | ---: |
| macOS native compiler | 151985 | 151985 |
| Linux native compiler | 118784 | 122880 |
| Linux hosted compiler | 106496 | 110592 |
| Gaut OS compiler | 126976 | 131072 |

### Three native workloads

The [word mixer](../tests/benchmarks/mix.gaut) uses the same eight-byte
integer input as [the two reference workloads](#four-way-native-benchmark-with-rust).
Each of 12000000 rounds feeds the next. All five executables and an
independent word model produced `0x4e7e7056eff6cb3e`. To reproduce the
C and Rust controls, keep the respective integer input and output
code and replace the integer loop with the corresponding loop below.

```c
for (uint64_t i = 0; i < 12000000; ++i) {
    word += UINT64_C(0x9e3779b97f4a7c15);
    word = (word ^ (word >> 30)) * UINT64_C(0xbf58476d1ce4e5b9);
    word = (word ^ (word >> 27)) * UINT64_C(0x94d049bb133111eb);
    word ^= word >> 31;
}
```

```rust
for _ in 0..12_000_000 {
    word = word.wrapping_add(0x9e3779b97f4a7c15);
    word = (word ^ (word >> 30)).wrapping_mul(0xbf58476d1ce4e5b9);
    word = (word ^ (word >> 27)).wrapping_mul(0x94d049bb133111eb);
    word ^= word >> 31;
}
```

On December 12, 2026, an Apple M4 running macOS 27.2.1 compared both
Gaut compilers with Apple Clang 21.0.0 and rustc 1.87.0 using the
native flags above. With no emulator running, the Gaut timer warmed
each executable and ran 40 balanced rounds per workload twice. The
second series reversed the workload order and permuted the executable
arguments. All 1200 measured runs returned the expected eight bytes
and exited zero. Each median covers 80 runs of child CPU time including
startup and I/O.

| Workload | Gaut `a7209ce` | Revised Gaut | C `-O2` | C `-O3` | Rust `-O3` |
| --- | ---: | ---: | ---: | ---: | ---: |
| Integer, ms | 75.5235 | 75.4235 | 75.2835 | 75.2680 | 75.4955 |
| Hash, ms | 34.3480 | 34.3620 | 34.3060 | 34.3420 | 34.5690 |
| Mixer, ms | 39.6720 | 39.3910 | 39.4795 | 39.3980 | 39.6765 |
| Integer loop instructions | 9 | 7 | 5 | 5 | 5 |
| Inner hash loop instructions | 10 | 8 | 6 | 6 | 7 |
| Mixer loop instructions | 24 | 10 | 8 | 8 | 8 |

Gaut's median CPU changes were −0.13%, +0.04% and −0.71% respectively.
The revised programs used less CPU in 51, 39 and 60 pairs out of 80.
The middle half of the paired changes spanned −0.53% to +0.21%,
−0.33% to +0.46% and −1.08% to +0.01%. The mixer improved in both
series, by 0.14% and 1.01%. Its data dependency through both multiplies
remains. Clang produced the same hot loops at both optimization levels.
All median differences between revised Gaut and each C and Rust
control were below one percent. No general speed advantage follows.

### Native compiler cost

Each compiler built the same revised `gaut/native` sources with the
macOS profile. Two series alternated the order of 40 timed pairs per
mode after warmup. The second reversed both the mode order and the
first compiler. All outputs matched their respective clean references.
Each warm build reused all 17 modules. Cache size rose from 588680 to
588696 bytes.

| Series | Full CPU ms before → after | Change | Warm CPU ms before → after | Change |
| --- | ---: | ---: | ---: | ---: |
| 1 | 16.6220 → 16.5795 | −0.26% | 6.7355 → 6.7135 | −0.33% |
| 2 | 17.0355 → 16.8445 | −1.12% | 6.6725 → 6.6775 | +0.07% |

## Fixed-block returns

The analysis follows known offsets and byte counts through returned
words. It emits no instructions. Compiling the same sources with
`ab098a9` and the revised compiler gave byte-identical Linux native
and hosted compilers, three board images, the NVDLA cell, the branch
fixture and the integer and hash programs. On macOS the integer, hash
and mixer executables matched byte for byte as well.

A known return uses one 40-byte analysis record. An operation waiting
on a return, including a branch join, uses two. A call uses its
argument records or one record when no arguments are known. Each
record uses 32 bytes on disk. During checking the compiler borrows
16 bytes per result from the existing 4 MiB workspace and releases
them at the end of each function.

In a 17-module project, the entry point passed an eight-byte block to
16 readers. Each reader called 70 helpers that returned the last byte's
address. The 1137 functions produced the same binary as before on all
four profiles. The cache grew from 497488 to 569168 bytes. Changing
one helper in `m8` from byte 7 to byte 8 made both full and incremental
builds reject the call at `entry.gaut:13:22`. The previous image and
cache survived and all modules were reused after restoring `m8`.

| Retained artifact | Before, bytes | After, bytes |
| --- | ---: | ---: |
| macOS native compiler | 151985 | 151985 |
| Linux native compiler | 122880 | 126976 |
| Linux hosted compiler | 110592 | 114688 |
| Gaut OS compiler | 131072 | 139264 |

On December 12, 2026 an Apple M4 running macOS 27.2.1 built the same
revised `gaut/native` sources using both compilers. After warmup each
series alternated compiler order over 40 pairs per mode. The second
series reversed mode order and starting compiler. Each warm build
reused all 17 modules. The cache grew from 600040 to 674136 bytes.
The additional analysis and cache processing cost about 0.17 ms per
full build and 0.43 ms per warm build on these sources.

| Series | Full CPU ms before → after | Change | Warm CPU ms before → after | Change |
| --- | ---: | ---: | ---: | ---: |
| 1 | 17.0720 → 17.2475 | +1.03% | 6.7985 → 7.2195 | +6.19% |
| 2 | 17.0635 → 17.2305 | +0.98% | 6.8145 → 7.2460 | +6.33% |

With QEMU stopped, the [same three workloads](#three-native-workloads)
ran against Apple Clang 21.0.0 and rustc 1.87.0 with native CPU flags.
Each median includes startup and I/O over two balanced 40-round series.
All 1200 measured executions returned the expected eight bytes and
exited zero.

| Workload | Gaut `ab098a9` | Revised Gaut | C `-O2` | C `-O3` | Rust `-O3` |
| --- | ---: | ---: | ---: | ---: | ---: |
| Integer, ms | 75.5500 | 75.5450 | 75.5630 | 75.5325 | 75.8785 |
| Hash, ms | 34.3035 | 34.2550 | 34.2465 | 34.2625 | 34.5345 |
| Mixer, ms | 39.2990 | 39.2660 | 39.2930 | 39.3150 | 39.5340 |

The small changes between identical Gaut binaries illustrate run-to-run
variation. The revised medians were within 0.13% of both C builds and
0.44% to 0.81% below Rust on these inputs. This comparison does not
establish a general execution speed advantage.

## Fixed-block lifetimes

The compiler now tracks the invocation that owns a returned block.
The check adds no runtime instructions. On December 12, 2026, the
macOS integer, hash and mixer executables built with `ec5fb09` and
the revised compiler matched byte for byte. In a separate comparison
across profiles, 377 successful builds retained identical output,
985 previously accepted builds received an expired-access diagnostic
and 16 builds were rejected by both compilers.

| Retained artifact | Before, bytes | After, bytes |
| --- | ---: | ---: |
| macOS native compiler | 151985 | 151985 |
| Linux native compiler | 126976 | 131072 |
| Linux hosted compiler | 114688 | 118784 |
| Gaut OS compiler | 139264 | 139264 |

On an Apple M4 running macOS 27.2.1, both compilers built the same
revised `gaut/native` sources. Each series alternated compiler order
over 40 measured pairs per mode after warmup. Series 2 reversed the
starting compiler and mode order. All 17 modules were reused on warm
builds. The cache grew by 2560 bytes, from 682336 (`GAUTIN11`) to
684896 (`GAUTIN12`). The table gives median child CPU time.

| Series | Full CPU ms before → after | Change | Warm CPU ms before → after | Change |
| --- | ---: | ---: | ---: | ---: |
| 1 | 16.6025 → 16.6835 | +0.49% | 6.8585 → 6.8975 | +0.57% |
| 2 | 17.8760 → 17.9205 | +0.25% | 7.8635 → 7.9500 | +1.10% |

The [three native workloads](#three-native-workloads) ran in two
balanced series of 40 rounds. Each program occupied every position
eight times per series. The table gives median CPU milliseconds over
80 runs per cell, including startup and I/O, for 1200 runs in total.

| Workload | Gaut `ec5fb09` | Revised Gaut | C `-O2` | C `-O3` | Rust `-O3` |
| --- | ---: | ---: | ---: | ---: | ---: |
| Integer | 69.2445 | 69.2505 | 69.3455 | 69.3940 | 69.5750 |
| Hash | 31.3985 | 31.4110 | 31.3885 | 31.3800 | 31.5470 |
| Mixer | 36.2995 | 36.3400 | 36.3415 | 36.3635 | 36.5875 |

The revised medians were within 0.21% of both C builds. Even the
byte-identical Gaut binaries differed by up to 0.11% across these
measurements. These workloads do not establish a general speed
advantage over C or Rust.

## Transfer starts with runtime counts

When a byte count comes from a load, the compiler can check the start of
the transfer using the minimum length of zero. One 40-byte access record
now carries that requirement in memory, down from two records for a
symbolic buffer and a runtime count. Each record takes 32 bytes in the
cache. A count that could still resolve to a constant at a call keeps
both operands.

For the capacity measurement, `main` passed an eight-byte block to
`emit(p)`. The helper stored zero in a one-byte local named `count` and
contained 512 copies of `drop host.write(1, p, load8(count));`. On all
four profiles the number of analysis records on disk fell from 1027
to 515, reducing the cache from 323464 to 307080 bytes. Each warm
build reused the module. The generated images matched `bb6448e` byte
for byte. The revised 17-module compiler project itself had 4971
records and a 684800-byte cache with either compiler.

In a separate set of 280 builds, eight expression forms used offsets
0, 7, 8, 9 and the largest word in an eight-byte block. Writes covered
all four profiles and reads covered the three with `host.read`. The
112 starts beyond the end were newly rejected. The other 168 outputs
matched byte for byte. The integer, hash and mixer programs also matched
on macOS, Linux and Gaut OS and produced the expected results on macOS.

On December 13, 2026, an Apple M4 running macOS 27.2.1 built the revised
`gaut/native` project with both compilers. Each mode used one warmup
and 40 pairs with alternating order. Series 2 reversed mode order and
the first compiler. All warm builds reused 17 modules. Compare median
child CPU milliseconds within each series. Absolute times differed
substantially from the previous day's measurements.

| Series | Full CPU ms before → after | Change | Warm CPU ms before → after | Change |
| --- | ---: | ---: | ---: | ---: |
| 1 | 46.2170 → 46.6970 | +1.04% | 20.6655 → 21.0110 | +1.67% |
| 2 | 47.1355 → 47.7060 | +1.21% | 19.6055 → 19.5835 | −0.11% |

## Native comparison with optimized C

On 2026-11-29 an Apple M4 running macOS 26.5.2 ran the native arm64 programs
from Gaut `94c6cad` and Apple Clang 17.0.0 (`clang-1700.4.4.1`). Every build
read the same regular file at runtime and wrote one little-endian 64-bit result.
The integer kernel performs 50 million xorshift64 updates. The hash kernel
computes FNV-1a 64 across 512 passes over 64 KiB (32 MiB in total).

| Workload | Gaut | C `-O2` | C `-O3` | Gaut CPU time vs C `-O2` |
| --- | ---: | ---: | ---: | ---: |
| Integer | 78.92 ms | 78.74 ms | 78.68 ms | +0.22% |
| Hash | 35.76 ms | 35.72 ms | 35.88 ms | +0.11% |

The Gaut runner warmed each program once, then executed all six orders four
times. The table gives median child user plus system CPU time across the 24
runs of each build, including process startup and I/O. Percentages use the
unrounded medians. Gaut finished ahead of C `-O2` in 9 of 24 integer rounds
and 11 of 24 hash rounds. The middle half of same-round Gaut/C `-O2` time
ratios spanned 0.991–1.011 for integer and 0.996–1.005 for hash.

A second 24-round comparison used the previous Gaut compiler `a219762`,
the current compiler and C `-O2` together. Their medians were 328.60, 78.03
and 77.83 ms for integer, and 91.25, 36.27 and 36.26 ms for hash. The previous
Gaut compiler's programs took 4.22× and 2.52× the CPU time of C respectively.
All 288 timed invocations across both comparisons produced the expected eight
bytes and exited successfully.

The integer inner loop had 21 instructions in that Gaut build and five in C
at both optimization levels. Clang folded a shift into the corresponding
`eor` instruction. The hash inner loop had 19 instructions in Gaut and six in
C, with one input-byte load in each. The two C hash executables were identical
byte for byte. Adding `-mcpu=native` to `-O3` also reproduced both measured
`-O3` executables byte for byte. These timings describe the two scalar kernels
on this CPU.

To repeat the comparison, build the runner once as shown below. Save the C
sources in the expandable section as `integer.c` and `hash.c`. For each
workload substitute its name, input file and expected output file. Each row
contains a round, a zero-based build index in argument order and child CPU
microseconds. Passing two executables retains the 12-round alternating run.
[Integer Gaut source](../tests/benchmarks/integer.gaut) · [Hash Gaut source](../tests/benchmarks/hash.gaut) · [Timing runner](../tests/benchmarks/timing/main.gaut)

```sh
./dist/gaut build tests/benchmarks/timing /tmp/gaut-timer macos
./dist/gaut build tests/benchmarks/integer.gaut /tmp/integer-gaut macos
clang -std=c11 -O2 -arch arm64 integer.c -o /tmp/integer-o2
clang -std=c11 -O3 -arch arm64 integer.c -o /tmp/integer-o3
/tmp/gaut-timer /tmp/integer-gaut /tmp/integer-o2 /tmp/integer-o3 integer.input integer.expected
```

<details>
<summary>C and Rust reference sources</summary>

`integer.c`

```c
#include <stdint.h>
#include <unistd.h>

int main(void) {
    uint64_t word;
    if (read(0, &word, sizeof(word)) != sizeof(word)) return 1;
    for (uint64_t i = 0; i < 50000000; ++i) {
        word ^= word << 13;
        word ^= word >> 7;
        word ^= word << 17;
    }
    return write(1, &word, sizeof(word)) != sizeof(word);
}
```

`hash.c`

```c
#include <stdint.h>
#include <unistd.h>

int main(void) {
    uint8_t data[65536];
    if (read(0, data, sizeof(data)) != sizeof(data)) return 1;
    uint64_t hash = UINT64_C(0xcbf29ce484222325);
    for (unsigned pass = 0; pass < 512; ++pass) {
        for (unsigned i = 0; i < sizeof(data); ++i) {
            hash = (hash ^ data[i]) * UINT64_C(0x100000001b3);
        }
    }
    return write(1, &hash, sizeof(hash)) != sizeof(hash);
}
```

`integer.rs`

```rust
use std::io::{self, Read, Write};

fn main() -> io::Result<()> {
    let mut bytes = [0u8; 8];
    io::stdin().read_exact(&mut bytes)?;
    let mut word = u64::from_le_bytes(bytes);
    for _ in 0..50_000_000 {
        word ^= word << 13;
        word ^= word >> 7;
        word ^= word << 17;
    }
    io::stdout().write_all(&word.to_le_bytes())
}
```

`hash.rs`

```rust
use std::io::{self, Read, Write};

fn main() -> io::Result<()> {
    let mut data = vec![0u8; 65_536];
    io::stdin().read_exact(&mut data)?;
    let mut hash = 0xcbf29ce484222325u64;
    for _ in 0..512 {
        for &byte in &data {
            hash = (hash ^ u64::from(byte)).wrapping_mul(0x100000001b3);
        }
    }
    io::stdout().write_all(&hash.to_le_bytes())
}
```

</details>

## Expression operands in registers

For an expression such as `add(left, right)`, the AArch64 emitter can name
both operands' existing registers in the ADD instruction. A computed result
stays in a temporary register for its next consumer. The same lowering handles
arithmetic, comparisons, memory addresses and values, and conditions throughout
every function. It uses six temporary registers (`x10` through `x15`).
Overflow spills the pending values in argument order. Before user calls and
platform effects, live values and arguments use the existing calling convention.
An explicit load executes when its operand is evaluated, including when its
result is discarded. Stores and platform effects execute in source order.

On 2026-11-29 we compiled the same two ordinary Gaut programs with the retained
compiler at `a219762` and the new emitter. An Apple M4 running macOS 26.5.2
executed the resulting native arm64 programs. A Gaut runner warmed up each
binary once, alternated the first build across 12 pairs and checked the exact
eight output bytes on every run. Times are median child user plus system CPU
time from `wait4`, including the program's startup and I/O.

| Workload | CPU before | CPU after | Time saved | Speedup | Inner-loop instructions | Inner-loop stack accesses |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| xorshift64, 50 million updates | 317.985 ms | 76.549 ms | 75.9% | 4.15× | 64 → 21 | 16 → 0 |
| FNV-1a 64, 64 KiB × 512 passes | 89.593 ms | 35.228 ms | 60.7% | 2.54× | 44 → 19 | 10 → 0 |

The counts cover one emitted inner loop, from condition through back edge.
The hash loop retains its input-byte load on every iteration. The integer
loop has no data loads or stores. The seed, input digest and output words are
the same as in the earlier loop-local measurements below.

To repeat a comparison, build each benchmark source once with each compiler,
then run the following commands. Supply a binary input and its expected
little-endian output word. Each output row gives the trial, build (0 before,
1 after) and CPU microseconds. On AArch64 Linux use `dist/gaut-linux` and the
`linux` target. [Timing runner](../tests/benchmarks/timing/main.gaut)

```sh
./dist/gaut build tests/benchmarks/timing /tmp/gaut-timer macos
/tmp/gaut-timer ./before ./after ./input ./expected
```

`./dist/gaut run . test expression-registers` checks both branch paths, values
live across nested calls, and expressions exceeding six registers. For 256
inputs it also compares nested calls and overlapping byte, 32-bit and 64-bit
accesses with the same operations sequenced into separate statements. The
same case boots a PL011 program using two different branches, including a
platform write inside an expression. In separate paced boots, both compilers'
images read four data bytes, wrote eight, and produced `AazaBbyb`. Their
device-register traces matched after collapsing consecutive identical status
polls. [Regression case](../tests/cases/expression-registers.case)

## Loop-local register allocation

The AArch64 backend counts scalar reads and assignments in each function's
`while` conditions and bodies. An access contributes its lexical loop depth.
Up to four locals or parameters with positive weights keep their values in
`x25` through `x28` throughout the function. Ties follow declaration order.
On entry and return, each selected register exchanges values with its original
frame word. This preserves callers across nested calls and retains the frame's
contents across a skipped initializer. Other scalars use their usual slots.
Explicit loads, stores and platform calls still execute in source order.

On 2026-11-29 the same Apple M4 running macOS 26.5.2 executed arm64 Mach-O
programs built with baseline `8e02faa` and the loop allocator. Each executable
ran once to warm up, then 12 times per workload, alternating which build ran
first. Every invocation read the same input and wrote the expected eight bytes.
CPU is the median child user plus system time from `wait4`. Wall time includes
startup, input, output and exit.

| Workload | CPU before → after | CPU time saved | Wall before → after | Inner-loop scalar loads/stores | All inner-loop loads/stores |
| --- | ---: | ---: | ---: | ---: | ---: |
| xorshift64, 50 million updates | 935.018 → 625.287 ms | 33.1% | 1124.979 → 757.746 ms | 12 → 0 | 28 → 16 |
| FNV-1a 64, 64 KiB × 512 passes | 255.417 → 223.076 ms | 12.7% | 297.286 → 257.975 ms | 6 → 0 | 17 → 11 |

The inner-loop totals are static instructions from condition through back edge.
The integer loop has 64 instructions in both builds, including 16 evaluation-stack
accesses. The hash loop has 44, including ten evaluation-stack accesses and one
input-byte load. The integer seed was `0x7ad8db373fb1a20d` and the result was
`0x0596f8ed643d42a2`. The hash input had SHA-256
`65503d0b8552601f8eb9ff8ed6c99c69c8d180712ddbb1ecf00d64f1e59b01c4`
and produced `0xe64f545bf9cfaf25`. Both programs accept binary input on stdin
and write a little-endian word on stdout. [Integer source](../tests/benchmarks/integer.gaut) · [Hash source](../tests/benchmarks/hash.gaut)

`./dist/gaut run . test loop-registers` checks nested calls and loops, register
pressure, a skipped loop, scalar slot 255, a generated loop with no scalar-frame
accesses, and ordered reads and writes on the QEMU virt PL011. In a separate
handshake, the host waited for each empty-FIFO poll before supplying one byte.
Both images issued the same four data-register reads and eight writes, produced
`AazaBbyb`, and powered down. Only the number of repeated empty-status polls
varied with host timing. [Regression case](../tests/cases/loop-registers.case) · [UART source](../tests/fixtures/loop-registers/uart.gaut)

## Deterministic code-generation baseline

`tests/cases/codegen-baseline.case` builds seven small programs with the selected Gaut OS
compiler. The host sends each emitted ELF file over serial to a standalone
Gaut program. It reports the padded length, the position of the last nonzero
byte, the instruction count after the 120-byte ELF headers, and the two
evaluation-stack counts. The Gaut test driver compares each report with the
[baseline compiled into the driver](../tests/fixtures/codegen-baseline/EXPECTED.gaut).
The direct-expression test uses the same Gaut program to check that pushes
are below 43 and pops are below 46. [Gaut measurement source](../tests/support/codegen_metrics.gaut)

The current Linux profile includes the ordinary `platform`, `cell`, and
`verification` modules in every request. Reachable-only emission removes module
functions not called by the selected `main`, so the rows measure complete final
artifacts without charging unused adapter code.

| program | image bytes | used bytes | instructions | pushes | pops |
| --- | ---: | ---: | ---: | ---: | ---: |
| constant | 4096 | 188 | 17 | 1 | 1 |
| binary | 4096 | 212 | 23 | 1 | 1 |
| call | 4096 | 236 | 29 | 2 | 2 |
| memory | 4096 | 204 | 21 | 1 | 1 |
| shifted | 4096 | 236 | 29 | 1 | 1 |
| address | 4096 | 392 | 68 | 3 | 3 |
| branch | 4096 | 328 | 52 | 1 | 1 |

Constant operands removed four instructions from the two block addresses
in `memory`. The `shifted` fixture combines a shifted addition and a
subtraction by 4096. Its result is also checked in a Gaut OS child.
The `address` fixture checks scaled, signed and indexed accesses and
an offset of 73728 bytes that still needs the original page addition.
The `branch` fixture tests five conditions and uses two comparison
results in arithmetic. The measurement program checks the instruction
families as well as the total size.

The persistent workspace gate added two ordinary hosted `platform` stubs to
every Linux-profile image. This deliberately moved each fixture by 88 used
bytes, 22 instructions, two pushes, and two pops. The storage driver itself is
present only in the QEMU adapter. The later unreachable-function gate removes
these and every other function that the selected `main` cannot reach.

Direct expression lowering changed the complete-image baseline as follows:

| program | used bytes removed | instructions removed | pushes removed | pops removed |
| --- | ---: | ---: | ---: | ---: |
| constant | 312 | 78 | 20 | 20 |
| binary | 360 | 90 | 23 | 23 |
| call | 312 | 78 | 20 | 20 |
| memory | 312 | 78 | 20 | 20 |

The first direct-expression emitter deferred one constant, local load or
computed result. It kept the top value in `x0` and saved older values on the
evaluation stack. The six-register emitter above supersedes this layout.

These values are characterization results, not performance targets. A backend
optimization should normally reduce one or more values. Any intentional change
updates `tests/fixtures/codegen-baseline/EXPECTED.gaut` only after the generated
programs run correctly and the compiler passes fixed-point verification. Local
slot lifetime reuse and loop-local register allocation are now implemented.
Measured call-site inlining remains a candidate.

The lowercase hexadecimal-literal lexer gate did not change any of the four
generated-program rows above. It increased the retained freestanding compiler
from 73728 to 77824 padded bytes; the hosted compiler remained within its 69632
byte padding boundary. This is compiler parsing cost, not generated-program
runtime cost. Hardware addresses, masks, flags, ELF fields, and AArch64 words
now use hexadecimal notation while quantities and capacity limits remain
decimal.

The local-slot lifetime gate also left all four generated-program rows
unchanged. After calls resolve, the compiler topologically assigns one fixed
range per activation depth, using the largest function at that depth. Final
emission adds that fixed base to each function-relative local slot. Functions at
the same depth cannot reach one another and share that range; every caller and
reachable callee remain disjoint.
This first allocator is deliberately conservative: unrelated functions at
different depths do not yet share a range. A more exact reachability allocator
requires a separate failing program before adding that complexity.
The final AArch64 instructions contain ordinary fixed offsets, so execution adds
no allocator, release, branch, or call overhead. The retained freestanding
compiler remains 77824 padded bytes, while the hosted compiler moved from 69632
to 73728 padded bytes.

The flash-backed source-catalog gate also leaves every generated-program row
unchanged. It preserves the existing one-argument hosted platform stubs, so
ordinary Linux images gain no catalog instructions or stack traffic. Inside the
resident compiler, 327680 bytes previously reserved for ten simultaneous source
payloads became an 8192-byte catalog for up to 64 names. The existing output
region is reused as one 32768-byte record scratch area, so supervisor fixed
memory falls by 319488 bytes without dynamic allocation. Catalog boot scanning
and record checksumming are bounded platform-storage work; child execution gains
no lookup, allocation, or dispatch overhead. The retained freestanding compiler
grew from 77824 to 81920 padded bytes, while the hosted compiler remains within
73728 bytes.

Unreachable-function removal changed every small Linux fixture by the same
platform overhead: 724 used bytes, 181 instructions, 18 pushes, and 21 pops
were removed. All source is still parsed and resolved before removal. The
resolved call graph marks `main` and its transitive callees with a bounded queue;
reachable bodies are copied forward once in source order. Internal relative
branches move with their function, while entry and user-call branches are
patched to the compacted indices. Generated code adds no reachability table,
runtime branch, allocator, or dispatch. The compiler implementation itself adds
one 4096-byte padding page: the retained freestanding image moves from 81920 to
86016 bytes and the hosted compiler from 73728 to 77824 bytes.

`tests/cases/unreachable-functions.case` proves byte-identical Linux images with an
unused function inserted before both forward and backward cross-module calls.
The moved backward callee includes `while` and `if` control flow, both directions
execute under profile 3, and a 256-function reachable chain exercises the queue.
Unresolved calls and call cycles inside unreachable functions still
reject before a following passing request.

Staged emission removes the remaining temporary output cost of unreachable
functions. One parser now performs two bounded passes over the same request.
Complete validation and call-graph construction record each function's
instruction size; those sizes determine reachable layout without reparsing.
The second parser pass writes final bytes. This retains one syntax path and one
lowering implementation while allowing final branch targets and fixed local
bases to be known before bytes are written.

`tests/cases/staged-emission.case` records the deterministic boundary without host
timing:

| fixture | source bytes | functions | repeated calls | image bytes |
| --- | ---: | ---: | ---: | ---: |
| clean `main` | 24 | 1 | 0 | 4096 |
| large unreachable, two modules | 76502 | 3 | 5458 unreachable | 4096 |
| reachable at limit (child profile) | 76464 | 2 | 5457 reachable | 262144 |
| reachable over limit (child profile) | 76478 | 2 | 5458 reachable | rejected |

The large unreachable image is byte-identical to the clean image. Invalid
unreachable calls and cycles still reject during analysis, and a rejected
reachable overflow still recovers to a following passing request. Generated
program instruction and evaluation-stack rows do not move. The retained
freestanding and hosted compilers remain within 86016-byte and 77824-byte
padding boundaries at this gate.

The cell-lifecycle v0a gate leaves all four generated-program rows unchanged.
The common module performs fixed-record lookup only when `platform.run` installs
or removes a child; child instructions gain no per-load bounds check, allocator,
dispatch, or background work. The QEMU adapter adds one 32-byte static record
and bounded lifecycle calls at child entry and return. This moves the retained
freestanding compiler from 86016 to 90112 padded bytes. The Linux compiler stays
at 77824 bytes because its reachable path does not use the QEMU run adapter.

## Capacity baseline

MMU enforcement adds work at cell installation and return: clearing one 1 MiB
data arena, copying a 256 KiB executable arena, rebuilding five 4 KiB tables,
and switching CPU state. Platform metadata, vectors and an exception stack
reserve 32 KiB at a fixed board address outside compiler memory. Ordinary
child loads/stores gain no inserted software comparisons. Output now crosses
one checked exception per `host.write` call. No wall-clock speedup is claimed;
entry latency and hardware translation costs differ from instruction counts.
The existing Linux instruction/stack baselines and capacity limits are retained.
The freestanding compiler grows from 90112 to 98304 padded bytes and the hosted
compiler from 77824 to 86016 bytes. Both compile the new hardware lowering;
ordinary Linux programs do not gain its execution machinery.

A cell exchange uses a 32-byte record in each participant's arena. A
successful exchange enters the sender twice and the owner once. The retained
OS compiler grows from 98304 to 102400 padded bytes at this gate. The hosted
compiler still occupies 86016 bytes.

In exchange ABI v2 the adapter reserves those 32 bytes plus 16 bytes of
installation-lifetime state per cell. The remaining ordinary fixed memory
accepts 917456 bytes and rejects 917457. The original child profile still
accepts 917504 bytes. Both retained compilers stay within the same padding
sizes after the lifetime and serial-framing changes.

Installing an approval cell adds one EL0 entry to a direct change. Its 256 KiB
code window and 1 MiB private arena use the same layout as the other cells.
The supervisor stores one 32-byte approval record. The retained OS compiler
with approval and the text shell occupies 106496 bytes. The static Linux
compiler occupies 90112 bytes.

Earlier releases held 128 pending calls in 2048 bytes. The current compiler
uses a 4 MiB arena shared by function records, deferred call sites, distinct
call edges and a traversal queue. A 64-function block occupies 5120 bytes,
including the 32-byte symbol and 48 bytes of per-function analysis data.
Each deferred site uses 32 bytes and each distinct edge uses 16 bytes.
The name table uses 1024 buckets with collision chains and full name comparisons.
`tests/cases/unreachable-functions.case` executes both 128 and 129 forward calls.

`tests/cases/capacity-baseline.case` verifies these capacities:

- a 131072-byte request is accepted and the next byte is rejected;
- 64 named source units are accepted and 65 are rejected by request framing;
- programs on both sides of the old 256-function limit execute successfully;
- a two-function active call chain can consume 256 locals in each function,
  while one more active slot is rejected;
- three mutually non-overlapping functions can declare 600 total locals and
  reuse a 200-slot range;
- 917504 fixed-memory bytes are accepted and 917505 are rejected; and
- 5457 calls to an ordinary three-argument function fit in a 262144-byte
  child image, while a 5458th call exceeds the limit.

The last boundary is now a final-image limit. Complete validation still visits
unreachable source, but only reachable functions consume the 262144-byte output
workspace. The staged fixture crosses that boundary with 5458
unreachable statements while retaining a 4096-byte image.

Every guest-side rejection is followed by a valid Gaut test in the same boot.
This proves that a capacity failure does not create a second recovery path or
prevent clean shutdown.

These numbers describe the current compiler tables, request framing, output
buffer, and 1 MiB runtime arena. They are not Gaut grammar or value semantics.
Increasing them requires a platform memory-layout change and the same boundary,
isolation, fixed-point, and boot tests; it does not require new source syntax.

Report the optimized C control alongside changes to these two native benchmark
results. The C build is an optional measurement on the host. The retained Gaut
compiler and conformance suites use their existing Gaut build paths.
