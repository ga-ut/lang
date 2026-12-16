# Gaut Disk Map

A read-only macOS viewer for [Gaut Disk](../README.md). The application,
layout, reader and event loop are written in Gaut. It uses AppKit for
drawing, native controls and the folder picker. There is no Swift code,
external CLI subprocess, JSON transport or persistent index.

## Run

Use an Apple Silicon Mac with macOS 12 or newer and a graphical login.
The native compiler and AppKit adapter must include the macOS imports
from `de7d1d1` (`agree/macos-window`). The viewer uses the shared scanner. From a combined tree, run the following commands.

```sh
./dist/gaut run tools/disk/map
./dist/gaut run tools/disk/map gaut
./dist/gaut build tools/disk/map /tmp/gaut-disk-map macos
/tmp/gaut-disk-map "$HOME/Downloads"
```

The local Git Agree branches share the earlier scanner base. Reproduce
the optimized viewer in an empty directory without switching branches.
The scanner changes are independent of the window changes. Use the
original viewer and scanner from `agree/disk-map` as the baseline.

```sh
demo=$(mktemp -d)
git archive de7d1d1 | tar -x -C "$demo"
git archive agree/disk-rebalance tools/disk | tar -x -C "$demo"
git archive agree/map-responsive tools/disk/map tools/disk/README.md | tar -x -C "$demo"
(cd "$demo" && ./dist/gaut run tools/disk/map gaut)
```

## Navigate

| Action | Result |
| --- | --- |
| 폴더 선택 or ⌘O | Set a new root using the native folder picker. Cancel keeps the existing map. |
| Click a folder tile or row | Scan that directory and display its children. |
| Click a file | Display its allocated and logical sizes in the footer. |
| 상위 폴더 or ⌘↑ | Move up one level inside the selected root. |
| Home icon | Return to the selected root from deeper levels. |
| 다시 읽기 or ⌘R | Read the current folder again. |
| 단일 · 자동 비교 | Run once serially and once with automatic workers. Compare totals and ranked rows. |
| ⌘W or ⌘Q | Close the window and stop any active request. |

The five main fields show allocated bytes, logical bytes, recursive file
and folder counts, and scan time. Units are decimal. Timings cover the
scanner inside the reader, excluding window creation, layout and display.
Single-run times vary with system load and cache state.

The map and the scrollable list use the same 200 highest-ranked immediate
children. Additional items share one non-interactive remainder. Select
a smaller folder directly in the picker if it falls outside the top 200.
Zero-byte folders can be opened in the list. Icons and chevrons mark
folders. The fixed 1080 × 674 point content area uses the allocation
share for tile size. A very small item may lack a visible tile.

## Implementation

- [Reader](worker.gaut) runs the [scanner](../scan.gaut) in a separate
  process. It uses the existing range runner and raw Gaut host operations.
  No child calls AppKit. The parent reads the shared result only after
  reaping the reader and retains the previous snapshot on failure.
- [Layout](layout.gaut) uses integer proportional cuts, longest side first.
  [View](view.gaut) reuses the window content, header, metrics, tiles
  and controls. A 16 KiB table stores handles borrowed from the view
  hierarchy. New snapshots replace all visible data and hide unused tiles.
  The list keeps a full-height native scroll document. Its 357 point
  viewport intersects at most eleven 38 point rows. As the clip moves,
  only incoming rows need new labels, colors and action tags. Reading
  order follows the viewport even when the cell indices wrap around.
- [Event loop](main.gaut) dispatches to AppKit and reads the sender tag
  from one native action target. During a scan, queued input takes priority.
  A Darwin kqueue process-exit notification wakes the parent when the reader
  finishes. The maximum wait is 8 ms so input stays responsive. If registration
  fails the parent checks for exit periodically. The idle loop still handles
  accessibility presses delivered without a mouse event. [AppKit helpers](ui.gaut)
  and [fixed signatures](imports.tsv) live in this project.
- The scanner skips symlinks and other devices. Hard-linked names share
  one allocation per scan. Partial results display the read error count.
  Comparison requires two complete scans. A navigation request rereads
  the tree and can reflect changes since the previous view.

## Verify

```sh
./dist/gaut run tools/disk/map/check
./dist/gaut run tools/disk/map/check/ui
./dist/gaut run tools/disk/map/check/reader tools/disk/check/sample tools/disk/README.md
```

The geometry check includes fractional and overscrolled list offsets.
The UI check uses an offscreen AppKit window and synthetic rows. It checks
the first and last actions, the remainder, empty and zero-byte views,
return to the top and reuse of controls. The reader check exercises both
notification and fallback, then passes a regular file as the directory
to confirm failed requests. An expected diagnostic names that file.
All three commands exit with status zero on success.

For a local Finder bundle, copy the executable built above and add the
property list. The bundle is signed locally. The single executable already
carries a signature from Gaut.

```sh
folder=$(mktemp -d)
app="$folder/Gaut Disk Map.app"
mkdir -p "$app/Contents/MacOS"
cp tools/disk/map/Info.plist "$app/Contents/"
cp /tmp/gaut-disk-map "$app/Contents/MacOS/GautDiskMap"
codesign --force --sign - "$app"
open "$app"
```
