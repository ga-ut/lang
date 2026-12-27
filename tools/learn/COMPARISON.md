# Playground comparison, 2026-12-16

The baseline is `agree/playground` at `130cc7e`. Rebuilding that tree produced
the same HTML bytes as the prior publication artifact. The candidate replaces
the checked guest adapter, diagnostics and editor calculations with Gaut. It
also caches a compiled module when the browser can clone it, decodes Base64
with a native API when available and reuses the bit display's DOM nodes.
Both versions still execute user programs in a new Worker per run.

| Local page | SHA-256 |
| --- | --- |
| Previous | `81506dcca43f456293db5692c565ea516dd329162dc9dc9e5fd5cea06ba996b6` |
| Candidate | `7b93374feb2416f6a03e7e66cd9a5cc899a0d073aeba94754f47dc24e5b6695e` |

## Elapsed time

Apple M4, macOS 27.2.1, headless Chromium 148.0.7778.96, Playwright 1.60.0,
1440 × 960, local files. Each row uses 50 observations per version with
alternating order. The two columns per version are the median and nearest-rank
95th percentile in milliseconds. A negative change means less time.

| Work | Previous median | Previous p95 | Candidate median | Candidate p95 | Median change |
| --- | ---: | ---: | ---: | ---: | ---: |
| Open Playground through first result | 32.90 | 38.10 | 31.55 | 36.90 | −4.1% |
| Return 42 | 3.80 | 4.60 | 2.15 | 2.90 | −43.4% |
| Sum 5,000,000 integers | 7.05 | 8.60 | 5.40 | 6.80 | −23.4% |
| Update one 8-byte block 50,000 times | 17.30 | 18.20 | 3.30 | 4.00 | −80.9% |
| Write and read 896 KiB in 8-byte steps | 26.60 | 27.30 | 4.80 | 5.50 | −82.0% |
| Paste and lay out 4,085 bytes | 2.70 | 2.90 | 2.00 | 2.50 | −25.9% |

Each navigation used a fresh browser context in a warm browser process.
The other tests discarded five warmup rounds and rotated workload order.
Execution starts at a Run button click and ends at the final result DOM
update. It includes Worker startup, compilation, execution and formatting.
A mutation observer checked the answer and both streams. The edit test
dispatched an input event and forced layout. Neither measurement includes
physical screen presentation or a network fetch.

The arithmetic workload sums 0 through 4,999,999. The single-block workload
adds each integer 0 through 49,999 to a stored word. The sweep stores each
byte offset in the corresponding word, immediately reads it and accumulates
114,688 results.

### Control for compiler caching and UI changes

A second 50-pair run used the same candidate editor for both sides. Each
received predecoded compiler bytes and constructed a fresh Wasm compiler
module and instance in every Worker. Only the worker code and embedded
compiler differed. The single-block median fell from 16.35 to 4.50 ms and
the sweep from 25.70 to 6.15 ms. The arithmetic median moved from 6.30 to
5.90 ms. The largest gain occurred on accesses that previously crossed
between Wasm and JavaScript for block lookup and checked reads and writes.
These end-to-end timings do not establish a general language speed ratio.

## Memory

Twenty alternating pairs used one fresh page and a single Chromium renderer
per observation, after one discarded pair. The renderer PID was verified
via the browser process list. Each observation took the median of macOS
`ps` RSS samples around 150, 200 and 250 ms in each state. Idle followed
the initial result and a paste. The active job swept the entire arena and
then summed one billion integers with the block still live. Each job had
one Worker at sampling time and its final answer was checked. RSS includes
shared resident pages and the Worker. It excludes the separate browser and
GPU processes. These samples measure neither peak RSS nor private heap.

| Renderer, median MiB | Previous | Candidate | Change |
| --- | ---: | ---: | ---: |
| Idle | 141.88 | 136.38 | −3.9% |
| Running | 152.43 | 141.95 | −6.9% |
| Per-run increase over idle | 10.48 | 5.55 | −47.0% |

The increase is computed within each trial before taking the median.
Separately, 20 fresh Node v24.13.0 processes per version and workload ran
the embedded worker handler directly. The median process peak RSS from
`process.resourceUsage().maxRSS` for the sweep was 54.35 to 48.48 MiB.
For the tiny program it was 43.86 to 43.71 MiB. This includes Node startup
and excludes the browser UI. The 6 MiB worker and 256 KiB editor linear
memory capacities describe a different quantity from RSS.

## Source and distribution size

Physical lines include comments and blanks under `tools/learn` only. The
shared compiler sources, optional Node test, documentation, generated HTML
and external measurement scripts are excluded from the implementation
total. The production total also counts HTML, CSS, TSV and `gaut.project`.

| Quantity | Previous | Candidate | Change |
| --- | ---: | ---: | ---: |
| Worker JavaScript lines | 214 | 54 | −74.8% |
| Page JavaScript lines | 288 | 249 | −13.5% |
| All shipped JavaScript lines | 502 | 303 | −39.6% |
| JavaScript source bytes | 20,736 | 13,032 | −37.2% |
| Gaut lines | 892 | 1,442 | +61.7% |
| Gaut and JavaScript lines | 1,394 | 1,745 | +25.2% |
| Gaut and JavaScript bytes | 50,017 | 59,700 | +19.4% |
| All production source lines | 2,149 | 2,554 | +18.8% |
| Standalone HTML bytes | 141,815 | 145,201 | +2.4% |
| Local gzip level 9 bytes | 48,142 | 50,186 | +4.2% |

The candidate ships a 31,113-byte worker module and a 1,935-byte editor
module. The baseline shipped a 25,403-byte compiler. Explicit memory
bookkeeping, token scanning and message formatting cost more source lines
than the former JavaScript built-ins. JavaScript still handles DOM and
browser events, unbounded draft strings, clipboard and downloads, module
loading, Worker lifecycle, text encoding and message delivery.

## Equivalence checks

- The 505 worker replies matched, including 133 results, 61 compile errors
  and 311 runtime errors. Comparison included values, location, message,
  stdout and stderr. The native compiler independently rejected 48 sources.
- 1,010 partial and complete inputs matched the former coloring, gutter and
  word formatting rules, plus 8,080 cursor and selection positions.
- The [checked-in test](test-play.mjs) exercises both module interfaces,
  input and output boundaries, isolated memory, diagnostics and streams.
  It checks 19 results, 11 compile rejections and five runtime failures.
- Chromium at 1440 × 960 and WebKit 26.0 at 390 × 844 exercised execution,
  error navigation, Unicode input, switching and resetting drafts, cancellation,
  the three-second timeout and a subsequent successful run. Both had clean
  consoles and no HTTP requests. Firefox failed during local browser startup,
  before page load. No physical phone was tested.
