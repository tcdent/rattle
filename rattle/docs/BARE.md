# Programs with nothing under them

A program for the target `x86_64-metal` runs on the processor itself, with no operating system, such as a kernel. The link writes it as a flat image. What such a program asks of the machine is [a call of the platform](#calls-of-the-platform), such as a write to an I/O port. What it assumes beside that, it imports as [routines](#routines), each with a contract. Its verdict is about the program's MIR, and lists each of those contracts as an axiom. No theorem covers the image, its start code or the routines.

```starlark
rattle_binary(name = "kernel", target = "x86_64-metal", own_stack = True, stack_size = 1 << 20, deps = ["@rattle//library/metal"])
```

```rattle
#![targets("x86_64-metal")]

/// Its processor halts when it returns.
#[unconfined]
fn main() -> u8 {
    metal::port_out8(0x3f8, b'!');
    0
}
```

Each crate of the program has to list the target in `#![targets(..)]`, down to `core`. One that also runs on Linux lists both.

Building it prints the axioms, or that there is none, and writes that to `kernel.verdict.axioms` beside the image. So the target has two files, and a rule that wants the image has to pick it. With `proved = False` it is built with no proofs and no list. By hand, the steps are `rattle verdict --target x86_64-metal`, with `--axiom` for each crate or function whose imports it may assume, or `rattle build --unproved --target x86_64-metal`, or `rattle link --unproved --target x86_64-metal` over the crates' objects. `build` takes no `-O3` for this target yet. [`tests/bare`](../tests/bare) boots such programs under QEMU.

With `format = "pe"`, or `--format pe` by hand, the same program is [a PE32+ image](#a-pe-image).

## What the loader does

The image is position independent, and fills in its own pointers.

1. Copy the file to any address that is a multiple of 4,096.
2. Leave the memory after it free, up to the size that the first page gives. The start code clears that, so it may hold anything.
3. Be in long mode and ring 0, with those pages mapped at the same addresses, writable and executable. What the control registers hold has to be something that the processor can hold, which hardware sees to by itself. On AMD's processors, FRED has to be off. That is a limit of [the processor's model](../compiler/backend/refinement/metal/README.md), and rules out no processor for having it.
4. Set `rsp` to the top of a stack. The program takes the `--stack-size` bytes below it, 64 KiB by default, and nothing checks that they are free or mapped. With `--own-stack` the program takes none of them, since its stack is then a block of the image's own memory. Either way the link refuses a size of 4 GiB or more, and one below 4,176 bytes: the runtime keeps 4,112 of them, or `--foreign-stack` if that is more, and the start code may leave out 64.
5. Leave 0 in `rsi`, unless the program takes [a value](#a-value-from-the-loader), whose size goes there. The start code reads it only for a value, but [the theorem about images](../compiler/backend/refinement/metal/README.md) is of loaders that say in every case how much they pass.
6. Jump or call to the first byte.

**Nothing that it gives the program lies in the first page of memory, or in the last one below 2^47**: not the image, the stack, [a value](#a-value-from-the-loader) or [usable memory](#memory-for-the-program-to-claim). Compiled code uses neither page.

**What the processor reads has to be what is in memory**, of the image, a value and usable memory alike. It may have fetched or read some of that early, before the loader's last write. One serializing instruction after that write drops all of it, whichever memory it was: `cpuid`, or a write of `CR4` that changes `PGE`, which drops the cached translations too. The routine [`jump`](#routines) ends with that write, so a loader that leaves by it has nothing more to do.

| Offset | In the first page |
|---|---|
| 0 | A jump to the start code |
| 8 | `RATTLEFL` |
| 16 | The size of the file, as a `u64` |
| 24 | The size of the image in memory, as a `u64` |
| 32 | Where [the block](#why-it-ended) is that says why the program ended, from the load address, as a `u64` |

`--table-space` is part of that memory, and is 64 KiB by default. All of it counts, where Linux gives a page only once it is used.

### Memory for the program to claim

A program claims memory at an address with [`metal::memory`](../library/metal/README.md#memory). [The loader's value](#a-value-from-the-loader) says which ranges are usable, and has to keep to this:

- **None of it is the program's own**: not the image, up to the size in the first page, and not the stack below `rsp`. A map that calls all free memory usable has to leave those out.
- No range is empty, and no two overlap.
- All of it is ordinary memory, mapped at the same addresses, readable and writable, and holds no page table that a processor uses.

**Nothing checks this, and nothing fails if it is wrong.** The verdict is then not false of that start, but says nothing about it.

The GDT and the IDT that the processor has loaded may lie in it. The start code loads neither, and a proved program never has the processor read them, since interrupts are off and it has no fault. But if the program claims that memory and writes to it, then:

- A machine check or an NMI, which the verdict assumes away, finds no handler. A loader that wants its own handler to say something leaves both tables out.
- A program that launches another image leaves it a GDT that may be gone, so that image has to load its own before it loads a segment register or returns from an interrupt.

## What the start code does

It turns interrupts off, turns on SSE and AVX, clears the memory after the file, keeps the loader's registers for the routine `entry_register`, fills in the pointers in statics, and calls `main`. The processor needs AVX2, as every Rattle program does, and nothing checks for it.

When `main` returns, the processor halts. A panic and a stack overflow do the same. Neither shows anything, since what a panic shows and where is the program's business. They leave [why](#why-it-ended) in memory.

## Why it ended

A debugger can read why a halted program stopped. The first page says where the block is that has it:

| Offset | In the block |
|---|---|
| 0 | The length of a panic's message, as a `u64` |
| 8 | The message, in 1,024 bytes, which is the most that `core` sends |
| 1,032 | As a `u32`: 1 for a panic, 2 if the program ran out of something, such as stack, 3 if its loader passed [a value](#a-value-from-the-loader) of another size, and otherwise 0 |

`rax` holds the 1, 2 or 3 then too. If `main` returned or the program halted itself, the block and `rax` have a 0, and `rdx` has the status, from 0 to 255.

The block lies in the memory after the file, which the start code clears. So an image that starts again loses it, and nothing here says that memory survives a reset. The runtime writes it, which no theorem covers.

## The stack

A frame that doesn't fit below the stack's limit ends the program, so the size matters, and a dev build's frames differ from a baseline build's. [`tools/stack-depth`](../tools/stack-depth/README.md) bounds the deepest chain of calls of a proved program with `baseline = True`, and works on these. A loader's stack is seldom large enough for that bound, so give the image its own, with `own_stack = True` and a `stack_size` that the tool accepts. It takes off what the runtime and the start code keep of that size. The block is part of the image's memory, after the file.

## Interrupts

Compiled code keeps nothing below `rsp`, so an interrupt that arrives on the program's stack overwrites nothing of the program's. But the link leaves no room for one, which could run past the stack's limit. So interrupts are off while a program runs, and no routine turns them on. A program that turns them on by other means has to give every vector a stack of its own first, by a nonzero index into the interrupt stack table in each gate of its IDT.

## A value from the loader

What starts a flat image can hand it one value, such as a description of the machine. Its type is a library's:

```rattle
#[repr(C)]
#[derive(Launch)]
pub struct Machine {
    pages: u64,
    ghost has_some: { 0 < pages },
}

pub static SMALLEST: Machine = Machine { pages: 1 };
```

`main` takes a reference to it, and names an example:

```rattle
use machine::{Machine, SMALLEST};

#[example(SMALLEST)]
fn main(machine: &'static Machine) -> u8 { .. }
```

- **The loader passes the value's address in `rdi` and its size in `rsi`.** The start code copies it into the image before `main` runs. If the size isn't the type's, the program ends before `main`, with a 3 at byte 1,032 of [the block](#why-it-ended).
- **The type has `#[derive(Launch)]`,** and so does each type in its fields, but for integers, `bool` and arrays. No impl can be written by hand. A type with a pointer or a reference can't have it, since the value comes from another image.
- **A program with a verdict has that type from another crate.** The type's own crate proves how it is read, and `main`'s crate can assume that only of others.
- **The loader has to keep the type's layout and its invariants.** Nothing checks the invariants when the program starts. The program and its proofs rely on them.
- **The example shows that the program can start at all.** It is a static of the type, and the program never sees it.
- **The type can say which memory the program may claim,** as a list of ranges of the logic's:

  ```rattle
  ghost usable: { specs.pages_from start pages },
  ```

  In a struct that derives `Launch` this is no invariant. The list has to leave out [the program's own memory](#memory-for-the-program-to-claim), or the program could never start, and for the example the link checks that. `main`'s proof knows as `launched.names_memory` that the ranges are its value's. A type without this line names no memory, even if the type of one of its fields has it. In one crate that is an error at the field. In any other type, `usable` is an invariant like the rest.
- **A PE image has no such value,** so the link refuses this `main` there.

## A PE image

`--format pe` writes the same contents as a PE32+ image. Its loader may put it anywhere, and calls it by Microsoft's convention for x86-64, so its first two arguments are in `rcx` and `rdx`. A `main` takes them if it says that it is called so, and its crate depends on [`metal`](../library/metal):

```rattle
extern "win64" fn main(first: usize, second: usize) -> u8 { .. }
```

Its verdict then holds for any two words, and its clauses can name them. A flat image has none, so the link refuses such a `main` there. `entry_register` gives them too, with nothing said of their values. The program runs on its caller's stack, and takes the `--stack-size` bytes below. With `--own-stack`, the program and what it calls run on the image's block instead.

- **An `extern "win64"` block declares functions that follow that convention.** Each is called by its address, which is its first parameter, a `usize`, and then come the function's own. The link writes [an adapter](../compiler/backend/abi/ffi/README.md#microsofts-convention) for each, as it does for an `extern "C"` block. The callee may turn interrupts on while it runs, and they are off again when the call returns.

  ```rattle
  unsafe extern "win64" {
      /// Assumed: `function` writes the time to `into`, and nothing else of the program's.
      unsafe fn read_time(function: usize, into: &mut u64) -> usize
          requires { specs.IsReadTime function };
  }
  ```

- **Such a callee can count on `--foreign-stack` bytes,** `foreign_stack` in a rule. It runs on the program's stack and checks no limit, so the link keeps that much room below the limit that compiled code checks. The room comes out of `--stack-size`. There is no default: the link refuses a program that has such an import and names no size.
- **The routine `call_win64` does the same for up to five words,** and is older. It has no place for a float, a struct or a sixth argument, and nothing asks for a `--foreign-stack` on its account, so leave the callee room.
- **[Why it ended](#why-it-ended) is found in the same way.** The first page is a PE header there, and its bytes 8 to 39 hold what they do in a flat image, in a part that no loader reads. The loader picks the address, so a debugger has to ask it for that.
- **`main` can't return to its caller.** The processor halts if it does.
- **The routine `jump` leaves for other code,** such as a kernel that the program has put in memory, with a new stack and two arguments, such as the address and the size of what it hands over.
- **The header's subsystem is 10,** and the file's one section is writable and executable. A loader that forbids that won't take it. [`tests/bare/pe`](../tests/bare/pe) runs one.

## Calls of the platform

What a program asks of the machine is a call of the platform, as a system call is on Linux. So it shows in the program's trace, and a claim can name it. [`tests/bare/total`](../tests/bare/total/src/main.rt) claims which port it writes, and with what.

| Crate | Calls |
|---|---|
| [`metal`](../library/metal/src/lib.rt) | `port_in8`, `port_in16`, `port_in32`, `port_out8`, `port_out16` and `port_out32` read and write I/O ports, `read_tsc` reads the time-stamp counter, and `halt` stops the processor for good |
| [`launch`](../library/launch/src/lib.rt) | `stop_others` stops the other processors, for an image that starts another one |

- **They return, all but `halt`,** so total code can make them.
- **A function that makes one says what it does,** with `io` clauses, or it is `#[unconfined]`, as with Linux's calls.
- **A port of 2 or 4 bytes has to be a multiple of that,** which is a `requires` of those functions.
- **A program with the crate `launch` gets its verdict against a larger table of calls,** and a note says so. No other program's proof accepts `stop_others`. [The theorem about images](../compiler/backend/refinement/metal/README.md#limits) is stated for the smaller table, so it won't cover a program that starts another image, and a PE image isn't covered in any case.
- **[The table](../logic/metal/calls/src/Calls.antt) says what each may answer.** What a device does with a write, such as with memory, is in no contract.

## Routines

A routine is machine code in [the runtime](../compiler/backend/runtime/src/bare.rt), for what compiled code can't do. A program reaches one as it would a C function: an `extern "C"` block declares it, and the link binds it by its `link_name`. So [the rules for C](../compiler/backend/abi/ffi/README.md) say which types it can take, how a contract is read, and what a verdict refuses.

| `link_name` | As a C function | What it does |
|---|---|---|
| `interrupts_off` | `fn()` | `cli` |
| `entry_register` | `fn(index: usize) -> usize` | What the loader left in `rdi`, `rsi`, `rdx`, `rcx`, `r8`, `r9` or `rsp`, for 0 to 6 |
| `identity` | `fn(first: usize, second: usize) -> (usize, usize)` | Returns its arguments, in `rax` and `rdx` |
| `copy_from` | `fn(address: usize, into: *mut u8, count: usize)` | Copies bytes from an address |
| `call_win64` | `fn(function: usize, ..) -> usize` | Calls an address with up to five words, by Microsoft's convention |
| `jump` | `fn(entry: usize, stack: usize, argument: usize, size: usize) -> !` | Leaves for other code, with a new `rsp`, and with `argument` in `rdi` and `size` in `rsi` |

[`bare`](../library/bare/src/lib.rt) imports `interrupts_off` and `entry_register` as safe functions. For the rest, a contract depends on the program, so write the import yourself. Any crate can, under any name, with the types and the clauses that fit one use:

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

## What is proved of an image

A verdict is about the program's MIR. Some images are made by a link with a theorem of its own, about what the image does on [a model of the processor](../compiler/backend/refinement/metal/README.md). No theorem joins the two for a whole program yet. The build tries that link for a program whose verdict assumes nothing, on just the crates that antt accepted, and the list beside the image says which it was: `The proved link made the image`, or `No theorem covers the image, because` with the reason. The image is built either way. These are the reasons, and so what the theorem leaves out:

| Reason | |
|---|---|
| only a `--baseline` build is proved | The default build runs an optimizer. `baseline = True` in a rule leaves it out. |
| it is a PE image | Only a flat image is proved. |
| the program calls foreign code, or a routine of the runtime by its symbol | Nothing proves those. |
| its `main` takes what its loader passes | A value, or the two words. |
| the program can start another image | It uses the crate `launch`. |
| the program calls `NAME`, and only port calls are proved | Such as `read_tsc` or `halt`. |
| a static of the program has a symbol that the runtime keeps for itself | |
| its stack leaves room for foreign code | As `--foreign-stack` asks. |

An image that another link made also rests on the backend, the link, the start code, the routines and the code that keeps why a program ended.

## What is missing

- [A theorem about most images](#what-is-proved-of-an-image).
- Interrupt handlers, control registers and model-specific registers.
- A way for a PE image to return to its caller.
- A way for a program to show a panic's message. `core` gives it to the call `report`, which only keeps it for a debugger here.
- Formatting. `fmt` and `derive(Debug)` are in `std`.
