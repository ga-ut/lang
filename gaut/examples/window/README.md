# A native macOS window from Gaut

Build on Apple Silicon and run in a graphical macOS 12 or newer session.
From the repository root, open the window with the first command below.
Click the button, use the red close control or press Command-W to exit.

```sh
./dist/gaut run gaut/examples/window
./dist/gaut build gaut/examples/window /tmp/gaut-window macos
/tmp/gaut-window --smoke
```

The smoke test checks that AppKit assigned a positive window number and
reports the window as visible. After three seconds it invokes the button
through AppKit's `performClick:`. A close that leaves the window visible
fails the test. A successful run prints two lines like these.

```text
window visible id=1234
window closed
```

The number is assigned by macOS. The headless test
`./dist/gaut run . test macos-imports` checks external calls and compiler
diagnostics without opening the window.

## How the example works

- [gaut.project](gaut.project) selects ordinary Gaut modules, text resources
  and a [tab-separated import table](imports.tsv). The loader brings in
  AppKit and resolves three Objective-C runtime functions. Each method
  signature selects the appropriate argument and result registers for
  `objc_msgSend`. Different signatures share one bound symbol.
- [main.gaut](main.gaut) owns the window content and lifetime.
  [strings.tsv](strings.tsv) contains UTF-8 labels and selector names.
- [appkit.gaut](../../adapters/macos/appkit.gaut) starts the application
  on its main thread, creates the window, sets up native controls and
  dispatches events. The close button targets the window's own
  `performClose:` method. An autorelease pool is drained on each event.
  The window stays owned until the loop observes that it has closed.

The compiler directly emits and signs the executable. Apple supplies the
loader, Objective-C runtime, drawing and controls. The example has no
Swift or C shim, external linker or runtime compilation. This first example
uses a fixed layout and no native callbacks into Gaut. See the
[calling conventions and limits](../../../docs/HOST-TOOLS.md#macos-function-imports).
