# Check editor behavior on Linux and Anomalous

Bibliotaph uses [one Ny module](../code/guest/routes.ny) when it validates
the desktop's card connections, decides how to save a text file and runs
the Anomalous console check. The routing policy accepts two deliveries
from the editor.

| View | Editor output | Media type | Destination |
| --- | --- | --- | --- |
| Write | None | — | None |
| Neuron (`connect`) | `links` | `text/plain` | `neuron.links` |
| Proof | `draft` | `text/plain` | `preview.content` |

The [shared checks](../tests/guest/checks.ny) reject mismatched outputs,
HTML and unknown views. They also exercise the editor's save decisions.
Hivemind as either source or destination blocks text saves. LF and CRLF
files retain their line endings. A file with mixed endings requires a
separate destination, where the editor writes LF. Unknown line-ending
formats are refused.

Both programs call `text_save_policy` with an `i32` flag. Zero means Save and
one means Save As. A Ny Boolean parameter requires `nyrt_bool_i64`, which
the pinned freestanding runtime does not provide.

The guest writes the decisions through Dimension's `anomalous.rite`
console API. The graphical editor, file operations, inter-card transport
and Atoma integration remain hosted.

## Compile both targets

Start with the [LLVM-enabled SDK and pinned dependencies](development.md).
On x86-64 Linux, run these commands from the Bibliotaph checkout.

```sh
./bibliotaph deps
./bibliotaph targets
```

The script runs the same tests under the NIL VM and a native Linux
executable, compares their output against the expected bytes and uses
`dimension build` to compile the freestanding guest. It leaves
`routes-linux` and `routes-anomalous.o` under `.execute/djinn-void/build/`.
This step needs no OS checkout and does not boot the guest.

## Link and boot the Anomalous console task

We tested [Anomalous e3b0e64](https://github.com/exec-software/exec-anomalous/tree/e3b0e64b6f4c682c688a007e9667862237d03198)
with its [Ny vessel 5c64ec0](https://github.com/exec-software/exec-anomalous-vessels-ny-vessel/tree/5c64ec041aa8e7bae878f9b207f40f59a0f746a3).
For linking, point `ANOMALOUS_ROOT` at a trusted checkout with that
vessel initialized. Install GNU binutils. From Bibliotaph, run

```sh
export ANOMALOUS_ROOT=/absolute/path/to/exec-anomalous
./bibliotaph targets --elf
```

Dimension verifies the binding and linker script against its supported
profiles. The build keeps the compiler's `__ny_entry` and publishes the
Ny user main as the global `anomalous_main` required by the console ABI.
This adaptation depends on the pinned compiler's `__ny_user_main` symbol.
The linked file is `.execute/djinn-void/build/routes-anomalous.elf`.

For a boot, first complete the OS project's
[public workspace and image build](https://github.com/exec-software/exec-anomalous/blob/e3b0e64b6f4c682c688a007e9667862237d03198/readme.md#boot-in-qemu)
at that revision. This prepares the pinned Rust nightly, target and Cargo
cache. Install GNU tar and `qemu-system-x86_64`. Back in Bibliotaph, run

```sh
./bibliotaph targets --boot
```

This rebuilds both targets, stages the OS sources in a temporary directory
and runs Cargo offline. Allow about 1 GiB of temporary disk space. Dimension
uses the linked ELF's SHA-256 to build and verify a boot image, then boots
it under QEMU with networking disabled. It checks the guest's console
records, exit and resource release. The script compares the output with
Linux byte for byte. The first two lines identify the card destinations.
The last two show the Save and Save As decisions for a mixed-ending note.

```text
neuron.links
preview.content
separate
LF
```

## Test budget

The pinned toolchain produces an executable guest segment of 8,152 bytes
under an 8,192-byte limit. If a new case exceeds that limit, split the
suite into additional console tasks or qualify a different guest profile.
Keep the linker bounds in force.
