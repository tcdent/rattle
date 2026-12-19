# bare

What a program can do on x86-64 with nothing under it: read and write I/O ports, halt, read the registers that its loader set, call UEFI's firmware, and leave for other code. See [the guide to such programs](../../docs/BARE.md).

Each function is a routine of [the runtime](../../compiler/backend/runtime/src/bare.rt) that only `rattle link --bare` provides, so a Linux program that calls one doesn't link. The crate is unproved, and its functions have no contracts yet.
