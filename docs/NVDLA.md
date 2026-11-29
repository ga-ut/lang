# INT8 convolution on the NVDLA virtual platform

The [Gaut OS board project](../os/boards/nvdla-vp/gaut.project) boots a
privileged AArch64 service on NVIDIA's QBox/SystemC virtual platform. It owns
one nvdlav1 device from reset. The request contains a row-major 4×4 signed INT8
plane, one 3×3 signed INT8 filter and a signed byte bias. The layer uses unit
stride, zero padding width, unit scales and zero points. It adds the bias after
accumulation and clamps the result to 0 through 127. It returns four bytes in
row-major order. [NVIDIA virtual platform](https://nvdla.org/vp.html) ·
[nvdlav1 programming guide](https://nvdla.org/hw/v1/ias/programming_guide.html)

## Device path

1. The board supplies a CSB base of `0x10200000`, a private DMA window at
   `0xc0000000` and the PL031 clock. The boot image keeps the MMU and data
   caches off. QBox connects the NVDLA MC and CV memory ports to this window.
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

## Private UART service

The service emits one ASCII `R` after probing the chip. All other integers on
this wire are single bytes.

| Request | Reply |
| --- | --- |
| `N`, deadline in seconds, 16 samples, 9 weights, 1 bias | `O` and four raw output bytes on success, or `T` on deadline expiry |
| `Q` | `Q` after draining the device, followed by guest-requested PSCI shutdown |

A zero deadline returns `T` before staging a new request. A failed probe or
invalid command emits `E` and shuts down. The public image includes only the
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

To exercise the public service, build `os/boards/nvdla-vp` as `guest.img`,
decode `service-requests.hex` as the input and `service-replies.hex` as the
expected binary output using `xxd -r -p`, then use the same launch command
and compare the UART bytes. The NVIDIA model and the host interpreter are
verification tools. All guest code, including the CPU oracle, is Gaut.

One 32-request run under user-mode translation emitted every expected byte
but failed during simulator exit. The same workload completed with exit
status zero on a full x86-64 Linux guest running the official simulator.
The acceptance includes both the UART comparison and the simulator status.
[Recorded build and execution results](../os/VERIFIED)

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
