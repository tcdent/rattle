# Programs with nothing under them

[`hello`](hello/src/main.rt) is [a flat image](../../docs/BARE.md) built with no proofs, and [`kernel`](kernel/src/main.rt) is one with a verdict, whose assumptions are imports of the runtime's routines. [`total`](total/src/main.rt) has a verdict that is stated of the target `x86_64-metal`, for a `main` that always ends. [`launching`](launching/src/main.rt) has one that is stated of an image that launches another, since it uses [`launch`](../../library/launch). [`words`](words/src/main.rt) has one that holds for any two words that its `extern "win64" fn main` is called with, and [`entered`](entered/src/main.rt) prints whether it got them. [`panics`](panics/src/main.rt) and [`overflows`](overflows/src/main.rt) halt where a panic or an overflow stops them, and [`returns`](returns/src/main.rt) where `main` does. Each leaves why in [the image](../../docs/BARE.md#why-it-ended). `boot.sh` runs one under QEMU with [a loader](loader/stub.S) that does what such an image asks of it, and checks that the processor halts in the end. [`pe`](pe/src/main.rt) is a PE32+ image, which `boot_pe.sh` starts under QEMU with OVMF. It calls its loader's functions through an `extern "win64"` block, and [`conventions`](conventions/src/main.rt) calls its own machine code that way, with the kinds of value that such functions seldom take. All but the tests of `total` and [`idle`](idle/src/main.rt) are manual, since they need `qemu-system-x86_64`, and a gcc that assembles for i386 or OVMF:

```sh
bazel test //tests/bare:hello_test //tests/bare:kernel_test //tests/bare:halting_test //tests/bare:pe_test //tests/bare:conventions_test //tests/bare:entered_test
tests/bare/boot.sh bazel-bin/tests/bare/hello/hello
tests/bare/boot_pe.sh bazel-bin/tests/bare/pe/pe
```
