# Local settings release

## Selected target and operating limits

The deployment target is the single-core Cortex-A53 QEMU `virt` machine on
Apple Silicon macOS, with 128 MiB of guest RAM, a 64 MiB writable CFI flash
and a local PL011 control port. QEMU runs with `-nic none` and the bounded
settings service profile. The operator owns the private deployment directory
and the UART. Anyone given that port can install Gaut code or stop the guest.
The approval cell evaluates setting changes inside this trust boundary.

The first local deployment has the following acceptance limits on an idle host.

| Operation or resource | Limit and measurement |
| --- | --- |
| Healthy request | At most 250 ms from sending a complete local frame to its verdict and next ready marker. Measure reads, new approved writes and retries separately. |
| Cold restart | At most 2 s from starting the installed service to reading the previously acknowledged setting. Include compiler startup, flash recovery and the read verdict. |
| Memory | 128 MiB guest RAM and at most 256 MiB peak resident memory for the host emulator process during the measured boots. |

These limits apply to this machine and workload. The guest's one-second cell
and two-second partial-frame deadlines also apply. [Service contract](OS.md#settings-service-availability-contract)

## Supported releases

Each package contains a native `gaut-tools` driver, a freestanding
`dist/gaut-os.img`, four serial requests and a standard `SHA256SUMS` listing
the six files. The release ID is the SHA-256 of the exact manifest bytes.
Use the pin for the operator's host. Both packages for a revision have the
same guest image and request bytes.

| Source revision | Host | Trusted release ID | Artifact hashes |
| --- | --- | --- | --- |
| Previous `5749572` | macOS | `cfc393011717df82721eaa215beaf71d40fd8290b992c294a0eb1aa83988a856` | [Manifest](../releases/settings/5749572-macos.sha256) |
| Upgrade `2a46fbd` | macOS | `f3d9112574347c9d74e21299cca07022772ba25925d6c84f918b0498eecb3d13` | [Manifest](../releases/settings/2a46fbd-macos.sha256) |
| Previous `5749572` | Linux | `a823967df75d35b477682f0aeabe2f9f95bab4bd874b41c633c51c7ff86e37a4` | [Manifest](../releases/settings/5749572-linux.sha256) |
| Upgrade `2a46fbd` | Linux | `16e4c518dbee408d33f63c7ea5a0a29cbd5aa438892222bc6ed2d6969869649f` | [Manifest](../releases/settings/2a46fbd-linux.sha256) |

Both releases use profile 3 named-unit serial frames, the 48-byte exchange
ABI version 2 and settings record format `GST1`. The request commands are
16 to install the owner, 11 to install the approver, 17 to write and 18 to
read. Logical setting 1 and its latest receipt occupy alternating sectors
64 and 65. This upgrade and rollback pair shares the same state layout.
[Wire format](OS.md#current-compile-and-run-flow) · [Storage and retry rules](OS.md#durable-settings-contract)

## Reproduce the packages

Build the operator from this checkout at revision `702eb18` or the same
operator sources. On AArch64 Linux use
`./dist/gaut-linux` in each compiler command. The operator itself is a
native Gaut executable. Set up `qemu-system-aarch64` on the operator's
executable search path for verification and service boots. Verify the
operator binary against the hash for its host when copying it to the target.
[Qualified operator hashes](../releases/settings/operator.sha256)

```text
./dist/gaut build tools/settings-release /tmp/gaut-settings
```

Use separate clean checkouts of the two source revisions listed below.
Run `./dist/gaut run . verify` at the root of each. It reproduces the four
retained artifacts and runs the reference tests, including the resident
compiler's fixed point. Run these packaging commands from their respective
roots, with new output directories.

Previous release, `5749572099d049a4fe51fd4574450cb65954eb5f`

```text
/tmp/gaut-settings pack /tmp/settings-previous os/examples/settings/owner.gaut os/examples/counter/limit.gaut os/examples/settings/set_seven.gaut os/examples/settings/read.gaut
```

Upgrade, `2a46fbdd5253ab410593fc6791e69d3d4cb0f551`

```text
/tmp/gaut-settings pack /tmp/settings-upgrade os/examples/settings/owner os/examples/settings/approver os/examples/settings/client os/examples/settings/read.gaut
```

`pack` builds the OS compiler, checks it against the retained image,
builds the revision's native driver and uses it to encode the application
sources. Compare its printed ID against the trusted release table. The
installed guest compiles those sources when it receives the requests.

## Install, upgrade and roll back

Choose a private local directory whose parent exists. Below,
`/tmp/settings-target` is a disposable example. For an installation that
must survive host restarts, choose a permanent path on persistent storage.
Replace `PREVIOUS_PIN` and `UPGRADE_PIN` with the full hashes for the host.
Transfer both release packages and the operator to that host.

```text
/tmp/gaut-settings init /tmp/settings-target
/tmp/gaut-settings install /tmp/settings-target /tmp/settings-previous PREVIOUS_PIN
/tmp/gaut-settings apply /tmp/settings-target
/tmp/gaut-settings install /tmp/settings-target /tmp/settings-upgrade UPGRADE_PIN
/tmp/gaut-settings active /tmp/settings-target
/tmp/gaut-settings read /tmp/settings-target
/tmp/gaut-settings use /tmp/settings-target PREVIOUS_PIN
/tmp/gaut-settings active /tmp/settings-target
/tmp/gaut-settings read /tmp/settings-target
```

`init` creates the 64 MiB `settings.flash` once. `install` verifies the
supplied pin, copies and checks the release under `releases/<pin>`, then
atomically replaces `current`. `use` checks a previously installed release
and switches that same pointer. Both boots open the original flash in place.
`apply` installs the packaged owner and approver in that boot, runs the
packaged write for ID 1 and reads back the result. `read` cold-boots the
selected release and reads the setting before either cell is present.
Both commands check the guest transcript and wait for it to shut down.

For a persistent UART session run `gaut-settings serve TARGET`. The operator
with local directory and serial access controls installation and shutdown.
Wait for `gaut-os: ready`, send one complete request at a time and wait for
the next ready marker. To change releases, send sixteen zero bytes and wait
for the process to exit. A second operator attempting to switch an active
target receives `target is in use`.

### Recovery

- If a package fails verification, read `active` and continue using the
  selected release. Obtain the package whose bytes match the trusted pin.
- After an interrupted install, repeat the same verified `install`. It can
  finish a partial staging directory. If the selected release or `current`
  is damaged, use `use TARGET PREVIOUS_PIN` to select an intact installed
  slot, then `read TARGET`. When repairing a damaged slot, first stop the
  service and move only that slot aside, then install its verified package.
- A missing or incorrectly sized flash stops the operator. Restore the
  original flash, or an offline backup from a known checkpoint, before
  starting the service. Create backups after the guest has shut down. An
  upgrade or rollback requires no restore, format or copy of settings.
- If a write reply was lost, retry the same ID and payload. The latest
  receipt survives switching releases. A new change uses the next ID and
  needs both the owner and the approver.

## Acceptance on 2026-11-29

The operator installed both packages outside the compiler checkout on Apple
Silicon macOS 26.5.2 with QEMU 11.1.0. The first read on each boot used the
installed client. No write or cell installation preceded either recovery read.

| Operation on the same deployment | Active source | Setting version | Value |
| --- | --- | ---: | ---: |
| First read on new flash | `5749572` | 1 | 0 |
| Acknowledge ID 1 | `5749572` | 2 | 7 |
| First cold read after upgrade | `2a46fbd` | 2 | 7 |
| Retry ID 1 after upgrade | `2a46fbd` | 2 | 7 |
| First cold read after rollback | `5749572` | 2 | 7 |

The same flash file kept SHA-256
`d5cb0b69d801e84145cc4ecd2460e86e2f96f13ae76236905874427e3fbade25`
from the acknowledgment through rollback. On a second deployment the
upgrade acknowledged ID 2 with value 9. The previous release read value 9
at version 3 and replayed that receipt at version 3. To exercise both
directions from this checkout, run the following with both packages available.
The check creates its own fresh target.

```text
./dist/gaut run . request settings-write tests/fixtures/settings/set_nine.gaut /tmp/next-setting.req
/tmp/gaut-settings check /tmp/settings-previous PREVIOUS_PIN /tmp/settings-upgrade UPGRADE_PIN /tmp/next-setting.req
```

The same check passed inside a networkless AArch64 Linux 6.12.115 guest with
its own native operator, independently packaged releases and QEMU 10.0.0.
Separate macOS tests rejected a changed package byte, a switch during a live
session and missing or truncated flash. Retrying a partial staging directory
and selecting a known release after a damaged `current` recovered version 2,
value 7.

### Operating measurements

Twenty cold boots of each release used its own initialized deployment on the
selected macOS host. Each boot read the last value, installed the cells,
wrote the next ID, replayed the same frame, read back the resulting version
and value, then requested shutdown. Values alternated between 9 and 7.
Wall-clock latency uses a monotonic clock from the start of each frame write
to receipt of the complete verdict and ready marker. Restart includes
starting `serve`, release verification, guest boot and the first recovered
read. The nearest-rank p95 is sample 19 of 20. Peak RSS comes from macOS
`/usr/bin/time -l` around the emulator process.

| Measurement | Previous p95 / max | Upgrade p95 / max | Limit per observation |
| --- | ---: | ---: | ---: |
| Read | 37.71 / 50.71 ms | 32.11 / 48.27 ms | 250 ms |
| Approved write | 21.44 / 60.12 ms | 22.47 / 24.54 ms | 250 ms |
| Retry | 19.24 / 29.77 ms | 22.69 / 24.18 ms | 250 ms |
| Cold start through recovered read | 83.40 / 103.64 ms | 94.29 / 99.33 ms | 2,000 ms |
| Host emulator RSS | 47.86 / 47.97 MiB | 47.86 / 48.00 MiB | 256 MiB |

Guest RAM was fixed at 128 MiB throughout. All forty measured guests
requested shutdown and exited with status zero.
