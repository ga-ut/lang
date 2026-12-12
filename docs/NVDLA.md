# INT8 convolution on the NVDLA virtual platform

NVIDIA QBox boots Gaut OS on its virtual Cortex-A57. The nvdlav1 model
performs the convolution. Linux on the simulator host runs QBox. The
board has two bootable Gaut projects.

| Image | What runs on the virtual ARM CPU |
| --- | --- |
| [Resident Gaut OS](../os/boards/nvdla-vp/resident/gaut.project) | The resident compiler, serial console and EL1 driver. The OS compiles applications on the board and runs them at EL0. |
| [Dedicated serial service](../os/boards/nvdla-vp/gaut.project) | A single privileged program accepts binary inference requests over UART. |

Both projects use the same driver. The request contains a row-major 4×4 signed INT8
plane, one 3×3 signed INT8 filter and a signed byte bias. The layer uses unit
stride, zero padding width, unit scales and zero points. It adds the bias after
accumulation and clamps the result to 0 through 127. It returns four bytes in
row-major order. [NVIDIA virtual platform](https://nvdla.org/vp.html) ·
[nvdlav1 programming guide](https://nvdla.org/hw/v1/ias/programming_guide.html)

## Device path

1. The board supplies a CSB base of `0x10200000`, a private DMA window at
   `0xc0000000` and the PL031 clock. The driver uses physical addresses with
   translation and data caches off. The resident OS enables translation for
   each EL0 entry. QBox connects both NVDLA memory ports to the DMA window.
2. Gaut packs 16 input samples into 512 bytes and nine filter weights into
   128 bytes. It queues two BDMA descriptors in group 0 from MC staging
   memory to separate CV addresses and waits for BDMA to finish.
3. The driver selects the current hardware register group, configures the
   direct convolution, enables its consumers, then starts CDMA. CDMA fetches
   features and weights, CMAC and CACC compute and accumulate, and SDP adds
   the bias, applies ReLU and writes signed INT8 to MC memory.
4. Gaut waits for the active group's data, weight, accumulation and writeback
   completion bits. Only then does it read the four output atoms, copy their
   first bytes to the caller and acknowledge completion.

The caller supplies an eight-byte state initialized once after board reset.
`driver.run(state, input, weights, bias, result, seconds)` returns 1 after
publishing all four result bytes. A deadline expires when the PL031 counter
has advanced by the requested number of ticks. Its resolution is one second.
A timeout returns 0 and leaves the caller's buffer intact. The driver retains
ownership of an in-flight transfer or pipeline until it receives the old
completion. The next request uses its own deadline to drain that work before
reusing the buffers. A permanently stalled device keeps its buffers and can
cause later requests to time out as well. Physical-board reset and cache
maintenance require a board-specific implementation.
[Board map](../os/boards/nvdla-vp/board.gaut) ·
[BDMA](../os/drivers/nvdla-v1/bdma.gaut) ·
[Convolution registers](../os/drivers/nvdla-v1/convolution.gaut) ·
[Submission and recovery](../os/drivers/nvdla-v1/driver.gaut)

## Resident application interface

A trusted local operator sends a `cell-request-v2` over the development
UART. The resident compiler builds the app, gives it a private arena and
enters its `main()`. The app prepares a packet in its own fixed storage,
calls `nvdla.submit(packet)` and returns zero. The CPU then runs the
supervisor, which validates the packet and starts the device. The OS
enters the same app again with a reply, preserving the app's data between
entries. The example applies a center-tap filter to samples 0 through 15
with bias −3 and prints `02 03 06 07` from the reply. [Example app](../os/examples/nvdla-cell/app.gaut)

| Byte offsets in the app's packet | Contents |
| --- | --- |
| 0 | PL031 deadline in ticks, 0–8 inclusive |
| 1–16 | 16 signed input samples in row order |
| 17–25 | Nine signed filter weights in row order |
| 26 | Signed bias |

The client selects target `0x414c44564e` and interface version 1. Its
payload is an unsigned byte offset from the sender's exchange record. The
supervisor accepts the complete 27-byte span only at offsets 48 through
917477 inclusive. The board excludes its exchange prefix and calls
`span.contains` with the cell extent, the supplied offset and the packet
size. It checks the version, span and deadline before staging
any bytes. On return, `exchange.status()` is 1 for success, 2 for a
rejected request or failed probe, or 4 for a timeout. `exchange.value()`
contains four row-major bytes packed least significant byte first on
success and zero on error. The reply reports interface version 1.
[Client adapter](../os/boards/nvdla-vp/client.gaut) · [Supervisor handler](../os/boards/nvdla-vp/resident/devices.gaut)

The supervisor retains the driver phase, register group and probe state in
16 private bytes at `0x47808200`. It owns the NVDLA registers and DMA
buffers. Any v2 sender admitted through this board's private development
console can use the accelerator. Regular cell owner handles still go
through the existing versioned exchange. The default QEMU `virt` image
binds a device module that leaves all requests to that route.
[Cell exchange contract](OS.md#bounded-cell-requests)

## Private UART service

The service emits one ASCII `R` after probing the chip. All other integers on
this wire are single bytes.

| Request | Reply |
| --- | --- |
| `N`, deadline in seconds, 16 samples, 9 weights, 1 bias | `O` and four raw output bytes on success, or `T` on deadline expiry |
| `Q` | `Q` after draining the device, followed by guest-requested PSCI shutdown |

A zero deadline returns `T` before staging a new request. A failed probe or
invalid command emits `E` and shuts down. The dedicated image links the
board, driver and serial service. The verification image links the same driver
with the Gaut CPU reference and can hold the producer or delay collection.
[Service source](../os/boards/nvdla-vp/main.gaut) ·
[Example wire requests](../tests/fixtures/nvdla-v1/service-requests.hex) ·
[Expected wire replies](../tests/fixtures/nvdla-v1/service-replies.hex)

## Reproduce the board acceptance

From the repository root on Apple Silicon, build a fresh freestanding image
with the retained Gaut OS compiler. The AArch64 Linux host uses
`./dist/gaut-linux` for the same repository command. Run the simulator from
the temporary directory so its kernel and exact UART log are local to the run.

```sh
fixture="$(pwd -P)/tests/fixtures/nvdla-v1"
work=$(mktemp -d)
./dist/gaut run . build dist/gaut-os.img gaut-os "$fixture" "$work/guest.img"
cp "$fixture/platform.lua" "$work/platform.lua"
xxd -r -p "$fixture/requests.hex" > "$work/input.bin"
vp=nvdla/vp@sha256:3c6e810dcc0ebf3321c01c47828a8bbf51cf12c515618d9176130f8f93d5d874
```

On an x86-64 Linux Docker engine, launch the official simulator directly.

```sh
docker run --rm -i --platform linux/amd64 --network none \
  --mount "type=bind,src=$work,dst=/work" -w /work \
  -e SC_SIGNAL_WRITE_CHECK=DISABLE --entrypoint /usr/bin/aarch64_toplevel \
  "$vp" -c platform.lua < "$work/input.bin" &&
  cmp "$fixture/expected.txt" "$work/guest.uart"
```

On the tested Apple Silicon host, a Linux/arm64 Docker engine ran the same
simulator through a static x86-64 QEMU user-mode interpreter. Its binfmt
entry convention takes the executable path followed by the guest program name.

```sh
translator=tonistiigi/binfmt@sha256:400a4873b838d1b89194d982c45e5fb3cda4593fbfd7e08a02e76b03b21166f0
export_id=$(docker create --platform linux/arm64 "$translator")
docker cp "${export_id}:/usr/bin/qemu-x86_64" "$work/qemu-x86_64"
docker rm "$export_id"
docker run --rm -i --platform linux/amd64 --network none \
  --mount "type=bind,src=$work,dst=/work" -w /work \
  -e SC_SIGNAL_WRITE_CHECK=DISABLE --entrypoint /work/qemu-x86_64 \
  "$vp" /usr/bin/aarch64_toplevel aarch64_toplevel -c platform.lua \
  < "$work/input.bin" && cmp "$fixture/expected.txt" "$work/guest.uart"
```

To exercise the dedicated service, build `os/boards/nvdla-vp` as `guest.img`,
decode `service-requests.hex` as the input and `service-replies.hex` as the
expected binary output using `xxd -r -p`, then use the same launch command
and compare the UART bytes. The NVIDIA model and the host interpreter are
verification tools. All guest code, including the CPU oracle, is Gaut.

One 32-request run under user-mode translation emitted every expected byte
but failed during simulator exit. The same workload completed with exit
status zero on a full x86-64 Linux guest running the official simulator.
During the AArch64 address-selection tests a service run in a full
guest also exited with status 139 after emitting the expected reply.
Two subsequent boots with the same images passed all four scenarios.
The acceptance includes both the UART comparison and the simulator status.
[Recorded build and execution results](../os/VERIFIED)

## Reproduce the resident OS boots

From the repository root, assemble the application session. The same Gaut
compiler and repository tools run on AArch64 Linux using `dist/gaut-linux`.

```sh
work=$(mktemp -d)
fixture="$(pwd -P)/tests/fixtures/nvdla-resident"
board=os/boards/nvdla-vp/resident
./dist/gaut run . build dist/gaut-os.img gaut-os "$board" "$work/guest.img"
./dist/gaut build . "$work/tools"
cp tests/fixtures/nvdla-v1/platform.lua "$work/platform.lua"
while read -r mode source; do
  "$work/tools" request "$mode" "$source" "$work/frame" || exit 1
  cat "$work/frame"
done < "$fixture/session.tsv" > "$work/input.bin"
dd if=/dev/zero bs=16 count=1 >> "$work/input.bin" 2>/dev/null
vp=nvdla/vp@sha256:3c6e810dcc0ebf3321c01c47828a8bbf51cf12c515618d9176130f8f93d5d874
```

Run the x86-64 Linux Docker command above, which compares the exact UART
bytes with `$fixture/expected.txt`. The expected session includes a
compiler diagnostic, three successful center-tap runs, one signed filter
compared byte by byte to the Gaut CPU implementation at the last legal
packet offset, two rejected offsets, a zero-deadline timeout, two EL0
device-access faults and a successful ordinary counter request.
[Session inputs](../tests/fixtures/nvdla-resident/session.tsv) ·
[Expected UART](../tests/fixtures/nvdla-resident/expected.txt) ·
[CPU comparison in the app](../tests/fixtures/nvdla-resident/boundary/app.gaut)

For the compiler fixed point, give a fresh boot the following input. The
first request stream stores all 21 modules and selects them in manifest
order. The 24-byte second request selects the same catalog in storage
order. The generated compiler builds and compares the next image inside
Gaut OS. It then compiles and runs the accelerator app.

```sh
./dist/gaut workspace "$board" gaut-os selfhost > "$work/input.bin"
"$work/tools" request workspace-fixed-point - "$work/next"
"$work/tools" request cell-request-v2 os/examples/nvdla-cell "$work/app"
cat "$work/next" "$work/app" >> "$work/input.bin"
dd if=/dev/zero bs=16 count=1 >> "$work/input.bin" 2>/dev/null
docker run --rm -i --platform linux/amd64 --network none \
  --mount "type=bind,src=$work,dst=/work" -w /work \
  -e SC_SIGNAL_WRITE_CHECK=DISABLE --entrypoint /usr/bin/aarch64_toplevel \
  "$vp" -c platform.lua < "$work/input.bin" &&
  cmp "$fixture/selfhost.txt" "$work/guest.uart"
```

## What the acceptance checks

- Seven normal requests cover an asymmetric gradient, signed data with bias,
  positive and negative saturation, the signed lower bound, zero weights and
  an unsaturated negative bias. The guest checks all 640 bytes at the BDMA
  destinations against the original request and compares all four device
  bytes against the existing Gaut CPU convolution.
- For `T`, both BDMA transfers have finished and SDP is running. The fixture
  withholds the last CDMA enable until the deadline passes. The caller's four
  sentinel bytes survive the timeout and a zero-budget retry. The next
  ordinary request drains the old group and computes a different output.
- For `L`, the fixture submits the entire layer and observes all four real
  completion flags, then delays collection past the deadline. The caller's
  buffer still holds its sentinel. The next ordinary request acknowledges
  the old group and returns its own result.
- All requests run in one boot. Acceptance requires the exact guest UART
  transcript including the final `Q`, exit status zero and emulator shutdown.
  [Guest checks](../tests/fixtures/nvdla-v1/main.gaut) ·
  [Inputs](../tests/fixtures/nvdla-v1/requests.hex) ·
  [Expected transcript](../tests/fixtures/nvdla-v1/expected.txt)
