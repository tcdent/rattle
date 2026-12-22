# Programs with nothing under them

`rattle link --bare` writes a flat image for x86-64 that runs with no operating system, such as a kernel. What such a program assumes of the machine, it imports as [routines](#routines), each with a contract. Its verdict is conditional, like that of a program that calls C: it is about the program's MIR, and it lists each contract as an axiom. No theorem covers the image, its start code or the routines.

```starlark
rattle_binary(name = "kernel", bare = True, axioms = ["bare"], own_stack = True, stack_size = 1 << 20, deps = ["@rattle//library/bare"])
```

```rattle
fn main() -> u8 {
    bare::port_out8(0x3f8, b'!');
    bare::halt()
}
```

Building it prints the axioms, and writes them to `kernel.verdict.axioms` beside the image. So the target has two files, and a rule that wants the image has to pick it. With `proved = False` it is built with no proofs and no list. By hand, the steps are `rattle verdict --bare --axiom bare`, or `rattle build --unproved --bare`, or `rattle link --unproved --bare` over the crates' objects. `build --bare` takes no `-O3` yet. [`tests/bare`](../tests/bare) boots three such programs under QEMU.

With `efi = True` too, or `--efi` by hand, the same program is [an application for UEFI](#under-uefi).

A crate that is written for such a machine says so, with `#![targets("x86_64-metal")]` in its root, or with both targets if it also runs on Linux. A program of such crates is built with `target = "x86_64-metal"` in its rule, or `--target x86_64-metal` by hand, in place of `bare = True` and `--bare`. Each of its crates then has to list that target, down to `core`. The image is the same either way, but the verdict isn't: with the target, it is stated of a machine with nothing under the program, and not of Linux.

## What the loader does

The image is position independent, and fills in its own pointers.

1. Copy the file to any address that is a multiple of 4,096.
2. Leave the memory after it free, up to the size that the first page gives. The start code clears that, so it may hold anything.
3. Be in long mode and ring 0, with those pages mapped at the same addresses, writable and executable.
4. Set `rsp` to the top of a stack. The program takes the `--stack-size` bytes below it, 64 KiB by default, and nothing checks that they are free or mapped. With `--own-stack` it needs only enough for one call, since the program's stack is then a block of the image's own memory.
5. Jump or call to the first byte.

| Offset | In the first page |
|---|---|
| 0 | A jump to the start code |
| 8 | `RATTLEFL` |
| 16 | The size of the file, as a `u64` |
| 24 | The size of the image in memory, as a `u64` |
| 32 | Where [the block](#why-it-ended) is that says why the program ended, from the load address, as a `u64` |

`--table-space` is part of that memory, and is 64 KiB by default. All of it counts, where Linux gives a page only once it is used.

## What the start code does

It turns interrupts off, clears the memory after the file, keeps the loader's registers for the routine `entry_register`, turns on SSE and AVX, fills in the pointers in statics, and calls `main`. The processor needs AVX2, as every Rattle program does, and nothing checks for it.

When `main` returns, the processor halts. A panic and a stack overflow do the same. Neither shows anything, since what a panic shows and where is the program's business. They leave [why](#why-it-ended) in memory.

## Why it ended

A debugger can read why a halted program stopped. The first page says where the block is that has it:

| Offset | In the block |
|---|---|
| 0 | The length of a panic's message, as a `u64` |
| 8 | The message, in 1,024 bytes, which is the most that `core` sends |
| 1,032 | As a `u32`: 1 for a panic, 2 if the program ran out of something, such as stack, and otherwise 0 |

`rax` holds a 1 or a 2 then too. If `main` returned or the program halted itself, the block has a 0, and `rax` may hold anything.

The block lies in the memory after the file, which the start code clears. So an image that starts again loses it, and nothing here says that memory survives a reset. The runtime writes it, which no theorem covers.

## The stack

A frame that doesn't fit below the stack's limit ends the program, so the size matters, and a dev build's frames differ from a baseline build's. [`tools/stack-depth`](../tools/stack-depth/README.md) bounds the deepest chain of calls of a proved program with `baseline = True`, and works on these. A loader's stack is seldom large enough for that bound: UEFI promises 128 KiB. So give the image its own, with `own_stack = True` and a `stack_size` that the tool accepts. The block is part of the image's memory, after the file.

## Interrupts

Compiled code keeps values in the 128 bytes below `rsp`, and an interrupt that arrives on the same stack overwrites them. So interrupts are off while a program runs. One that turns them on has to give every vector a stack of its own first, by a nonzero index into the interrupt stack table in each gate of its IDT. No routine turns them on.

## Under UEFI

`--efi` writes a PE32+ application with the same contents. Firmware loads it anywhere and calls it with its image handle in `rcx` and its system table in `rdx`, which `entry_register` gives. The program runs on firmware's stack, and takes `--stack-size` bytes below where firmware's stack pointer was. UEFI promises 128 KiB there. With `--own-stack`, the program and the firmware that it calls run on the image's block instead.

- **An `extern "efiapi"` block declares firmware's functions.** Firmware has no symbols, so each function takes the address to call as its first parameter, a `usize`, and then the function's own. The link writes [an adapter](../compiler/backend/abi/ffi/README.md#firmware) to Microsoft's convention for each, as it does to C's for an `extern "C"` block. Firmware may turn interrupts on while it runs, and they are off again when the call returns.

  ```rattle
  unsafe extern "efiapi" {
      /// Assumed: `function` is firmware's, and writes only what it is given.
      unsafe fn exit_boot_services(function: usize, image: usize, key: usize) -> usize
          requires { specs.IsExitBootServices function };
  }
  ```

- **Firmware can count on `--foreign-stack` bytes,** `foreign_stack` in a rule. It runs on the program's stack and checks no limit, so the link keeps that much room below the limit that compiled code checks. The room comes out of `--stack-size`. There is no default: the link refuses a program that has such an import and names no size. UEFI promises an application 128 KiB, which is a fair measure of what its functions may use.
- **The routine `call_win64` does the same for up to five words,** and is older. It has no place for a float, a struct or a sixth argument, and nothing asks for a `--foreign-stack` on its account, so leave the callee room.
- **[Why it ended](#why-it-ended) is found in the same way.** The first page is a PE header there, and its bytes 8 to 39 hold what they do in a flat image, in a part that no loader reads. Firmware picks the load address, so a debugger has to ask it for that.
- **`main` can't return to firmware.** The processor halts if it does.
- **The routine `jump` leaves for other code,** such as a kernel that the program has put in memory, with a new stack and two arguments, such as the address and the size of what it hands over.
- **The file's one section is writable and executable,** and firmware that forbids that won't load it. It has been run only on OVMF, in [`tests/bare/firmware`](../tests/bare/firmware).

## Routines

A routine is machine code in [the runtime](../compiler/backend/runtime/src/bare.rt), for what compiled code can't do. A program reaches one as it would a C function: an `extern "C"` block declares it, and the link binds it by its `link_name`. So [the rules for C](../compiler/backend/abi/ffi/README.md) say which types it can take, how a contract is read, and what a verdict refuses.

| `link_name` | As a C function | What it does |
|---|---|---|
| `port_in8`, `port_in16`, `port_in32` | `fn(port: u16) -> u8` | Reads an I/O port |
| `port_out8`, `port_out16`, `port_out32` | `fn(port: u16, value: u8)` | Writes one |
| `halt` | `fn() -> !` | Stops the processor for good |
| `interrupts_off` | `fn()` | `cli` |
| `entry_register` | `fn(index: usize) -> usize` | What the loader left in `rdi`, `rsi`, `rdx`, `rcx`, `r8`, `r9` or `rsp`, for 0 to 6 |
| `identity` | `fn(first: usize, second: usize) -> (usize, usize)` | Returns its arguments, in `rax` and `rdx` |
| `copy_from` | `fn(address: usize, into: *mut u8, count: usize)` | Copies bytes from an address |
| `scratch` | `fn(size: usize) -> *mut u8` | The image's own block of `--scratch-space` zeroed bytes, the same each time. It halts if `size` is more |
| `call_win64` | `fn(function: usize, ..) -> usize` | Calls an address with up to five words, by Microsoft's convention |
| `jump` | `fn(entry: usize, stack: usize, argument: usize, size: usize) -> !` | Leaves for other code, with a new `rsp`, and with `argument` in `rdi` and `size` in `rsi` |

[`bare`](../library/bare/src/lib.rt) imports the first four rows and `entry_register` as safe functions, with contracts that say nothing of a device. For the rest, a contract depends on the program, so write the import yourself. Any crate can, under any name, with the types and the clauses that fit one use:

```rattle
#[repr(C)]
pub struct Ram {
    pub bytes: &'static mut [u8],
}

unsafe extern "C" {
    /// Assumed: the machine has memory there, which nothing else uses.
    #[link_name = "identity"]
    unsafe fn ram(address: usize, count: usize) -> Ram
        requires { specs.IsFree address count }
        ensures { length result.bytes.old ≡ count };

}
```

- **One routine can back many imports,** and each is an axiom of its own. The words that a routine passes get their meaning from the import's types, so `identity` gives a reference for an address, or a struct of a slice for an address and a length.
- **A `&mut` parameter says what the callee may write.** An import that takes a raw pointer, and has no starred clause, says that it touches nothing there.
- **An `unsafe` import needs a `requires`,** or a verdict refuses it. Let it name what the caller has to know of its arguments.
- **A result can't be a slice,** but it can be a `#[repr(C)]` struct that holds one, or a reference to an array.
- **A type with an invariant can cross,** if the import is in the crate that wrote the type. The verdict then lists each `ghost` field with the axiom, since the import promises it and nothing checks it. A type with a `Model` or an `Owns` can't, nor one whose fields another crate hides.
- **A ghost parameter gets its value from the caller's plain parameters,** so it can't be what a reference holds. Pass a reference as a real argument instead: a routine ignores the registers that it doesn't read.
- **In a clause, a parameter hides a spec of the same name,** so don't call one `length`.

A program can also use `core`, and crates that need no more. There are no pages to map, no threads and no futex, so one that reaches those through `alloc`, `os` or `std` doesn't link.

## What is missing

- A theorem about the image. The verdict stops at MIR, as it does for a program that calls C, and the start code, the routines, the code that keeps why a program ended, and the two link steps are trusted.
- Interrupt handlers, control registers and model-specific registers.
- A way to return to firmware, and an ELF file.
- A way for a program to show a panic's message. `core` gives it to the call `report`, which only keeps it for a debugger here.
- Formatting. `fmt` and `derive(Debug)` are in `std`.
