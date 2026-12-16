# Generate the Korean Gaut guide and Playground

Run from the repository root on Apple Silicon. On AArch64 Linux substitute
`./dist/gaut-linux` for `./dist/gaut`.

```sh
./dist/gaut run tools/learn /tmp/gaut-guide.html
```

Open the resulting file directly in a browser. A build reads the local
[specification](../../docs/GAUT-SPEC.md), [primitive inventory](../../docs/PRIMITIVES.tsv),
[platform effects](../../docs/EFFECTS.tsv) and four files in
[examples](../../gaut/examples/). The HTML is a snapshot of that checkout.
Regenerate it to pick up later changes. Keep generated pages out of the
source tree.

- [main.gaut](main.gaut) expands the named slots in [page.html](page.html)
  and publishes the page only after rendering finishes. The template and
  stylesheet are trusted project files. A double brace pair delimits each
  slot and literal opening braces belong in the separate stylesheet.
- [render.gaut](render.gaut) escapes source text, highlights example tokens,
  renders the two TSV tables and groups the spec by its second-level headings.
  It understands the heading, code fence and inline backtick conventions in
  this document. Relative Markdown references remain readable as source text.
- [word.gaut](word.gaut) computes a position and an on/off state for every
  bit of the example value in the SVG diagram.
- The guide's explanations, quiz answers and expected return values are
  authored in the template. Each lesson links to its editable source in
  [Playground](https://ga-ut.github.io/lang/#playground). The Playground
  compiles the current editor text and displays the actual returned word.

Input limits are 128 KiB for the specification, 32 KiB each for the template,
individual stylesheets, scripts and inventories, and 8 KiB for each example
and the worker message catalog.
The output limit is 512 KiB.
A missing input, oversized input or unknown slot stops generation.

## How the Playground runs

1. [bootstrap.gaut](bootstrap.gaut) emits two trusted WebAssembly modules
   with the tool-local [backend](wasm/). It builds the worker compiler from
   the repository's lexer, parser, symbol resolution and fixed-block checks,
   plus the browser runtime. It builds the editor separately. Only the native
   generator selects a nonzero page count and exposes functions by name from
   the last source unit. The retained compiler, profiles, language grammar
   and primitive and effect inventories are unchanged.
2. [editor.gaut](wasm/editor.gaut) has its own four pages. It scans partial
   edits, builds highlight ranges and line numbers, maps cursor positions,
   formats 64-bit values and decides when to run, stop or restore a draft.
   [play.js](play.js) keeps the original browser strings, even for oversized
   pastes, and uses text nodes to display them. One byte per UTF-16 code
   unit preserves textarea offsets. Non-ASCII units become 127 for coloring
   only. The worker sees the original code. Drafts last until reload.
3. Ctrl+Enter, Command+Enter or Run starts a fresh Worker. The page can
   cache the compiled WebAssembly.Module and fall back to sending its bytes.
   Every job gets a fresh instance. The parent terminates the Worker on
   cancellation, editing, leaving the page or a three-second deadline.
   The page uses no execution server or third-party assets.
4. [runner.js](runner.js) transfers text, instantiates modules, bridges
   compiler writes and unwinds host exits. [browser.gaut](wasm/browser.gaut)
   checks input and compiles one module named `app` with path `main.gaut`.
   [report.gaut](wasm/report.gaut) collects diagnostics, resolves locations
   and uses [messages.tsv](wasm/messages.tsv) for Korean hints.
5. The guest exports only `main`, has no linear memory and imports only
   `g.op`, bound directly to the trusted [Gaut runtime](wasm/runtime.gaut).
   Each block gets a tag and an exact extent. Returning pops the frame's
   live records. Fresh tags keep an old address invalid on subsequent calls.
   Loads and transfers check initialized bytes, alignment and bounds. The
   runtime owns standard streams. Device interfaces, files, external
   modules, native imports and platform traps are unavailable to the guest.

### Worker memory

A 64 KiB page is the unit below. The worker has 96 pages (6 MiB). Instantiating
the guest module from the emitted bytes lets the runtime reuse the same memory.
The compiler's direct accesses never become guest capabilities.

| Pages | Compile | Execute |
| --- | --- | --- |
| 0 | Control words, messages, diagnostic log | Control words and messages |
| 1–15 | Trusted fixed blocks | Reserved |
| 16–17 | Compiler state and request | Separate stdout and stderr |
| 18–19 | Editor source and UTF-8 input | Original source and stdin |
| 20–31 | Guest Wasm output | Start of guest arena |
| 32–95 | Analysis tables | Rest of arena, initialization flags, frames, live records and lookup slots |

The host accepts up to 16 KiB of ASCII source and the usual 917,504-byte
fixed arena. It provides `host.read` on descriptor 0, `host.write` on 1 and 2,
and `host.exit`. UTF-8 input and combined output each have a 64 KiB limit.
The guide works without scripts. The editor requires Workers and WebAssembly.

See [the measured comparison](COMPARISON.md) for the previous JavaScript
adapter, current runtime, source counts and measurement boundaries.

## Check a build

```sh
./dist/gaut build tools/learn /tmp/gaut-learn
/tmp/gaut-learn /tmp/gaut-guide-a.html
/tmp/gaut-learn /tmp/gaut-guide-b.html
cmp /tmp/gaut-guide-a.html /tmp/gaut-guide-b.html
node tools/learn/test-play.mjs /tmp/gaut-guide-a.html
for name in return42 branch loop memory; do
  ./dist/gaut run "gaut/examples/$name.gaut"
  echo "$name $?"
done
```

The four expected exit codes in order are 42, 42, 55 and 42. Select each
example, open its answer and check the command help in the generated page.
Expand section 8 to check the lifetime rule and compare the inventories with
the two TSV files. Only the final HTML belongs on the published site.

The optional Node test inspects both trusted modules and the guest interface,
checks the editor at its limits, then runs the embedded worker and checks
full 64-bit values, standard streams and failure phases. On AArch64 macOS and Linux it
also compares exit status, streams and static rejection with the native
compiler. Native exit status covers only the low byte. Manually check the
editor, error navigation, cancellation and timeout in a browser.
