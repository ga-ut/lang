# Repository host tools

The repository scripts assemble serial requests, launch QEMU, compare its
output, exercise compiler and OS regressions, and count source bytes in Git.
Move these operations to readable Gaut. The first host is an Apple Silicon Mac.
Git supplies its file inventory and QEMU supplies the reference machine.

Preserve the request wire format, public command arguments, rejection
behavior, idle serial test, flash reboot tests and guest-judged fixed point.
Keep the existing drivers available for side-by-side verification while the
ports are being qualified. A release from a clean checkout must reproduce
the retained artifacts and exercise every regression with the repository
shell scripts unavailable. A change in the GitHub language chart is not an
acceptance test.
