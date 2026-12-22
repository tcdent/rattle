# Programs with nothing under them

[`hello`](hello/src/main.rt) is [a flat image](../../docs/BARE.md) built with no proofs, and [`kernel`](kernel/src/main.rt) is one with a verdict, whose assumptions are imports of the runtime's routines. [`total`](total/src/main.rt) has a verdict that is stated of the target `x86_64-metal`, for a `main` that always ends. [`panics`](panics/src/main.rt) and [`overflows`](overflows/src/main.rt) halt where a panic or an overflow stops them, and [`returns`](returns/src/main.rt) where `main` does. Each leaves why in [the image](../../docs/BARE.md#why-it-ended). `boot.sh` runs one under QEMU with [a loader](loader/stub.S) that does what such an image asks of it, and checks that the processor halts in the end. [`firmware`](firmware/src/main.rt) is an application for UEFI, which `boot_efi.sh` starts under OVMF. It calls firmware through an `extern "efiapi"` block, and [`conventions`](conventions/src/main.rt) calls its own machine code that way, with the values that firmware's functions seldom take. All but `total_test` and `same_image_test` are manual, since they need `qemu-system-x86_64`, and a gcc that assembles for i386 or OVMF:

```sh
bazel test //tests/bare:hello_test //tests/bare:kernel_test //tests/bare:halting_test //tests/bare:firmware_test //tests/bare:conventions_test
tests/bare/boot.sh bazel-bin/tests/bare/hello/hello
tests/bare/boot_efi.sh bazel-bin/tests/bare/firmware/firmware
```
