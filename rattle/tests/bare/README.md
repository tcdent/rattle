# Programs with nothing under them

[`hello`](hello/src/main.rt) is [a flat image](../../docs/BARE.md) built with no proofs, and [`kernel`](kernel/src/main.rt) is one with a verdict, whose assumptions are imports of the runtime's routines. `boot.sh` runs one under QEMU with [a loader](loader/stub.S) that does what such an image asks of it. [`firmware`](firmware/src/main.rt) is an application for UEFI, which `boot_efi.sh` starts under OVMF. The tests are manual, since they need `qemu-system-x86_64`, and a gcc that assembles for i386 or OVMF:

```sh
bazel test //tests/bare:hello_test //tests/bare:kernel_test //tests/bare:firmware_test
tests/bare/boot.sh bazel-bin/tests/bare/hello/hello
tests/bare/boot_efi.sh bazel-bin/tests/bare/firmware/firmware
```
