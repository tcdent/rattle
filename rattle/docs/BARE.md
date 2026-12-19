# Programs with nothing under them

`rattle link --bare` writes a flat image for x86-64 that runs with no operating system, such as a kernel. No theorem covers one: it is an unproved build, its start code and routines are trusted, and the logic knows nothing of the machine outside a Linux process. Its crates can still be proved one by one, as libraries.

```starlark
rattle_binary(name = "kernel", bare = True, proved = False, stack_size = 65536, deps = ["@rattle//library/bare"])
```

```rattle
fn main() -> u8 {
    unsafe { bare::port_out8(0x3f8, b'!') };
    bare::halt()
}
```

By hand, that is `rattle build --unproved --bare`, or `rattle link --unproved --bare` over the crates' objects. `build --bare` takes no `-O3` yet. [`tests/bare`](../tests/bare) boots one under QEMU.

With `efi = True` too, or `--efi` by hand, the same program is [an application for UEFI](#under-uefi).

## What the loader does

The image is position independent, and fills in its own pointers.

1. Copy the file to any address that is a multiple of 4,096.
2. Leave the memory after it free, up to the size that the first page gives. The start code clears that, so it may hold anything.
3. Be in long mode and ring 0, with those pages mapped at the same addresses, writable and executable.
4. Set `rsp` to the top of a stack. The program takes the `--stack-size` bytes below it, 64 KiB by default, and nothing checks that they are free or mapped.
5. Jump or call to the first byte.

| Offset | In the first page |
|---|---|
| 0 | A jump to the start code |
| 8 | `RATTLEFL` |
| 16 | The size of the file, as a `u64` |
| 24 | The size of the image in memory, as a `u64` |

`--table-space` is part of that memory, and is 64 KiB by default. All of it counts, where Linux gives a page only once it is used.

## What the start code does

It turns interrupts off, clears the memory after the file, keeps the loader's registers for [`bare::entry_register`](../library/bare/src/lib.rt), turns on SSE and AVX, fills in the pointers in statics, and calls `main`. The processor needs AVX2, as every Rattle program does, and nothing checks for it.

When `main` returns, the processor halts. A panic and a stack overflow do the same, and a panic's message goes nowhere.

## Interrupts

Compiled code keeps values in the 128 bytes below `rsp`, and an interrupt that arrives on the same stack overwrites them. So interrupts are off while a program runs. One that turns them on has to give every vector a stack of its own first, by a nonzero index into the interrupt stack table in each gate of its IDT. `bare` has no function that turns them on.

## Under UEFI

`--efi` writes a PE32+ application with the same contents. Firmware loads it anywhere and calls it with its image handle in `rcx` and its system table in `rdx`, which `entry_register` gives. The program runs on firmware's stack, and takes `--stack-size` bytes below where firmware's stack pointer was. UEFI promises 128 KiB there.

- **`bare::call_win64` calls firmware,** by Microsoft's convention, with up to five arguments. The callee runs on the same stack, below the limit that compiled code checks, so leave it room. Firmware may turn interrupts on while it runs, and they are off again when the call returns.
- **`main` can't return to firmware.** The processor halts if it does.
- **`bare::jump` leaves for other code,** such as a kernel that the program has put in memory, with a new stack and one argument.
- **The file's one section is writable and executable,** and firmware that forbids that won't load it. It has been run only on OVMF, in [`tests/bare/firmware`](../tests/bare/firmware).

## What a program has

- **`core`, and crates that need no more.** There are no pages to map, no threads and no futex, so a program that reaches those through `alloc`, `os` or `std` doesn't link.
- **[`bare`](../library/bare/src/lib.rt),** for what only machine code can do: I/O ports, halting, the loader's registers, calls into firmware, and leaving for other code. Its functions are routines of [the runtime](../compiler/backend/runtime/src/bare.rt), declared as Linux's system calls are. To add one, give its bytes there and its declaration in `bare`.
- **Memory at any address,** through raw pointers, as in `core::slice::from_raw_parts_mut(0x50_0000 as *mut u8, 4096)`. A proof of such code needs a contract that owns those bytes, and nothing yet says where the first such claim comes from.

## What is missing

- A verdict, and so any theorem about the image.
- Contracts on `bare`'s functions. The crate is unproved, so a proved crate can't call it yet.
- Interrupt handlers, control registers and model-specific registers.
- A way to return to firmware, and an ELF file.
- Formatting. `fmt` and `derive(Debug)` are in `std`.
