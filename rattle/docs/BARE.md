# Programs with nothing under them

A program for the target `x86_64-metal` runs on the processor itself, with no operating system, such as a kernel. The link writes it as a flat image. What such a program asks of the machine is [a call of the platform](#calls-of-the-platform), such as a write to an I/O port. What it assumes beside that, it imports as [routines](#routines), each with a contract. Its verdict is about the program's MIR, and lists each of those contracts as an axiom. No theorem covers the routines. The image of a program that imports none [can be proved too](#what-is-proved-of-an-image).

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

Each crate of the program has to list the target in `#![targets(..)]`, down to `core`. One that also runs on Linux lists both. A program's rule needs the `target`. So does the rule of a library that lists only this one, unless it depends on `metal`, `bare` or `launch`, or on a library that does: then the rule knows.

Building it prints the axioms, or that there is none, and writes that to `kernel.verdict.axioms` beside the image. So the target has two files. A rule that wants only the image takes it from the output group `executable`:

```starlark
filegroup(name = "kernel.image", srcs = [":kernel"], output_group = "executable")
```

With `proved = False` it is built with no proofs and no list. By hand, the steps are `rattle verdict --target x86_64-metal`, with `--axiom` for each crate or function whose imports it may assume, or `rattle build --unproved --target x86_64-metal`, or `rattle link --unproved --target x86_64-metal` over the crates' objects. `build` takes no `-O3` for this target yet. [`tests/bare`](../tests/bare) boots such programs under QEMU.

With `format = "pe"`, or `--format pe` by hand, the same program is [a PE32+ image](#a-pe-image).

## What the loader does

The image is position independent, and fills in its own pointers. To run it, a loader copies it to a page, leaves the memory behind it free, sets up a stack and jumps to the first byte. [What is proved of an image](#what-is-proved-of-an-image) needs more, and nothing in the image checks any of it: a loader that misses a step may still see the image run, but then nothing is proved of that run.

These are all the steps, in the order in which a loader meets them that firmware or another loader started. **T** marks what only the theorem asks. [`IsLoaded`](../compiler/backend/refinement/metal/specs/Loaded.antt) has the loader's part exactly. Two routines do much of it: [`stop_others`](../library/launch/src/lib.rt) and [`jump`](#routines).

**A loader that is written in Rattle can ask its processor** about 1, 4 and 15 to 18, with `Processor::read().check()` from [the crate `launch`](../library/launch/README.md). The check gives the first step that isn't so, and mends nothing. What it reads is of the processor that asks, at that moment, so ask right before you leave. Its contract says which bits it compared. That the processor has what it answered is trusted. Two things it can't tell: a processor without XSAVE or AVX never gets to `main`, since the start code of the loader's own image faults there, and one that lacks something else of 1 may fault before the check, as the loader is compiled code too. 14 needs no check, since a read of `CR0` faults outside ring 0.

**Some of it nothing shows, whatever a loader reads:** 2 and 3; in 5, that no device is left; in 7, that the other processors have taken their INIT and that their last stores have landed; in 17, that no debug trap is pending; in 18, the global interrupt flag; and 20. These stay assumptions, and so does the rest of 5 unless the loader sees to it. No verdict lists them, so write them down.

**The machine.**

1. **The processor has x2APIC and what compiled code uses.** In `cpuid`'s leaf 1, that is `ecx` bits 0, 9, 12, 19, 20, 21, 23, 26 and 28 (SSE3, SSSE3, FMA, SSE4.1, SSE4.2, x2APIC, POPCNT, XSAVE and AVX). In leaf 7, `ebx` bits 3, 5 and 8 (BMI1, AVX2 and BMI2). In leaf 0x80000001, `ecx` bit 5 (LZCNT). And in leaf 0xD, `eax` bits 0 to 2, the state that XSAVE can keep, which a virtual machine could hide from its guest. The start code turns on what has to be on.
2. **T: each device answers when the program reads or writes a port,** without which nothing is proved of whether the program ends. **And no NMI or machine check comes.** A loader can do nothing for either, and nothing shows them.

**What came before.**

3. **T: whatever started the loader is finished.** It runs on no processor, and needs none of the memory below. For firmware that serves a loader, that is once it has ended its services. The memory map that the loader goes by is the last one before that. **And no processor has run a virtual machine since it was reset.** A processor remembers its guests, and an INIT doesn't make it forget them. A loader can't see this, so it is a statement about what came before.
4. **T: interrupts are off on this processor,** by `cli`. The start code turns them off too, but one could come before it does. One that is requested already may stay so.
5. **T: no device writes memory or sends an interrupt,** whoever started it. For a PCI device it is enough that bit 2 of its command register, the bus master's, is clear. Nothing shows that none is left.
6. **T: this processor's own timer is masked, and no interrupt of it is on its way.** `stop_others` does this, also on a machine with one processor. By hand: set bit 16 of the timer's entry, the register 0x832, then read it until bit 12 is clear.
7. **T: no other processor runs, or can be woken but by a device.** Each has taken an INIT and waits for a startup signal, or is halted with interrupts off. None waits in `mwait`.
   - `stop_others` sends the INIT to all of them. Its answer 1 says that it was sent. Nothing shows that they have taken it, and one that firmware left in VMX operation holds it back. So wait then: Intel's sequence for starting processors waits 10 milliseconds after the same message. A processor that has taken it has its paging off and its timer masked.
   - For one that is halted instead, no NMI, INIT or startup signal waits, and its timer is masked. If its paging is on, it is in long mode, 13 holds of its page tables, and it holds no translation that differs from them. `CR4.VMXE` and `EFER.SVME` are clear, and on AMD's processors the global interrupt flag is set.
   - In both cases its last stores have reached memory by then, and no interrupt of its timer is on its way. Nothing shows the first. A processor that was idle before it was stopped has no such stores.

**The memory.** All of it is ordinary memory: RAM that is cached as write-back. Firmware sets the processor up so for RAM. A page-table entry keeps it if bits 3 and 4 are clear, and in the last entry bit 7 too, or bit 12 for a page of 2 MiB or 1 GiB, unless somebody has changed what those bits mean, in the PAT. All of it lies below 2^47, and none of it in the last page there or in the first page of memory, since compiled code uses neither.

8. **Copy the file to an address that is a multiple of 4,096,** and leave the memory after it free, up to the size that the first page gives. The start code clears that, so it may hold anything.
9. **Find a stack.** The program takes the `--stack-size` bytes below the first `rsp`, 64 KiB by default, and they are apart from the image. The link refuses a size of 4 GiB or more, and one below 4,176 bytes: the runtime keeps 4,112 of them, or `--foreign-stack` if that is more, and the start code may leave out 64. **With `--own-stack` there is nothing to find:** the stack is a block of the image's own memory, and the first `rsp` may be any number.
10. **Put [the value](#a-value-from-the-loader), if the program takes one, outside the image and its stack.** It may lie in memory that it calls [usable](#memory-for-the-program-to-claim), since the start code copies it before the program can claim any.
11. **Keep what is usable apart from the image and its stack.**
12. **Map all of this at its own addresses,** for ring 0: the image to read, write and run, its stack and usable memory to read and write, and a value to read. The stack and usable memory need not be mapped to run, and it is safer if they aren't. Four things to know:
    - These are supervisor pages: bit 2, the user's, is clear in the last entry. With `CR4.SMEP` or `CR4.SMAP` on, ring 0 can't run a user's page, or can't touch it.
    - With `CR4.PKS`, bit 24, on, a page's key can shut ring 0 out as well. It is enough that the bit is clear.
    - Bit 63 keeps a page from being run only if `EFER.NXE` is on. Otherwise it is reserved, and any use of the page faults.
    - Pages of any size will do that the processor has, and global ones too.
13. **T: keep the page tables in ordinary memory, and apart from everything in 8 to 11.** That is each table that the processor can get to from `CR3`, for any address, also where the image never goes. The processor marks their entries as it uses them, which would change those bytes. A loader knows this if it built the tables itself. One that runs on its firmware's has to walk them. Tables whose entries have the accessed and dirty bits set already aren't written to, but the theorem asks this of them too.

**This processor's state.** Its segment registers, its GDT and IDT, its flags for arithmetic and its other registers may hold anything. The start code clears the direction flag and aligns the stack.

14. **It is in 64-bit mode and ring 0.** What the control registers hold has to be something that the processor can hold, which hardware sees to by itself.
15. **On AMD's processors, `CR4.FRED`, bit 32, is clear.** On Intel's it may be set. This is a limit of [the processor's model](../compiler/backend/refinement/metal/README.md), which follows FRED on Intel's only, and rules out no processor for having it.
16. **T: caches are on:** `CR0.CD`, bit 30, is clear.
17. **T: nothing makes an instruction trap or fault.** The low 8 bits of `DR7` are 0, `TF` in `rflags` is clear, and no debug trap is pending. `CR4.LASS`, bit 27, is clear, since it keeps ring 0 from the lower half of the addresses. No shadow stack or branch tracking is in use in ring 0, for which it is enough that `CR4.CET`, bit 23, is clear. On AMD's processors, `EFER.UAIE`, bit 20, is clear.
18. **T: no processor runs a virtual machine.** On this one `CR4.VMXE`, bit 13, and `EFER.SVME`, bit 12, are clear, and on AMD's the global interrupt flag is set, as it is unless a `clgi` cleared it. To run in a virtual machine is fine.

**Leaving.** Nothing is written to any of the memory in 8 to 13 after this.

19. **Each store has reached memory, and nothing that the processor holds is out of date.** It may have fetched or read some of the image, a value or usable memory early, before the last write, and it may hold translations from before the page tables last changed. A write of `CR4` that changes `PGE` sees to all of this at once. `cpuid` does but for the translations.
20. **T: nothing is on its way to a processor:** no interrupt, whoever sent it, and no request to drop a translation. After the wait in 7 no other processor is left to send one. A device may have sent an interrupt before 5 stopped it, and nothing shows that it has arrived. This processor sends none itself, and ends an `invlpgb` of its own with `tlbsync`.
21. **`rsp` is the top of the stack,** or any number with `--own-stack`.
22. **`rdi` and `rsi` are [the value's](#a-value-from-the-loader) address and size.** Without a value, `rsi` is 0. The start code reads neither then, so that is for the theorem only.
23. **Jump or call to the first byte.** Not from the instruction after an `sti` or a `mov ss`.

[`jump`](#routines) does 19 and 21 to 23. So a loader that is written in Rattle ends its own work with 13, sees that 20 holds, and then calls it, with 0 as the size if it passes nothing.

**A loader can leave on page tables of its own,** with `launch` from [the crate `launch`](../library/launch/README.md). It does what `jump` does, and takes the root of the new tables too. Then 12 and 13 are about those. That includes the value, at its present address: if it is a local variable of the loader's `main`, it lies on the loader's own stack, which is easy to leave out. Three things more:

- **The new tables also have to map the end of `launch` itself,** at the address where it is in the loader's own image, for ring 0 to run. The processor fetches the last few instructions by the new tables, after it has left the old ones. `runs_on_new_tables` gives the first address and the last, so that is one page or two neighbors. The new image doesn't need them.
- **They have as many levels as the present ones,** which `CR4.LA57`, bit 12, says: five if it is set, and four otherwise. It can't change in 64-bit mode.
- **The root and every table are in memory that the machine has.** The processor faults on a root above the addresses that it knows.

**Nothing refuses a call that gets one of these wrong,** neither the build, nor a verdict, nor `launch`. If the tables leave out its end, the processor faults on its next instruction. It looks for a handler by the new tables, which lead to none unless they map the old image's. So looking for one faults too, and then the processor shuts down and the machine resets. Nothing is written that says why, and the new image never ran. To a person it looks as if the loader had crashed at its last step. [`launch_test`](../tests/bare/launch_test.sh) shows both, a launch and this reset.

| Offset | In the first page |
|---|---|
| 0 | A jump to the start code |
| 8 | `RATTLEFL` |
| 16 | The size of the file, as a `u64` |
| 24 | The size of the image in memory, as a `u64` |
| 32 | Where [the block](#why-it-ended) is that says why the program ended, from the load address, as a `u64` |

[`--table-space`](#the-room-for-tables) is part of that memory, and is 64 KiB by default. All of it counts, where Linux gives a page only once it is used.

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

The block lies in the memory after the file, which the start code clears. So an image that starts again loses it, and nothing here says that memory survives a reset. The runtime writes it, and no theorem says what it holds.

## The stack

A frame that doesn't fit below the stack's limit ends the program, so the size matters, and a dev build's frames differ from a baseline build's. [`tools/stack-depth`](../tools/stack-depth/README.md) bounds the deepest chain of calls of a proved program with `baseline = True`, and works on these. A loader's stack is seldom large enough for that bound, so give the image its own, with `own_stack = True` and a `stack_size` that the tool accepts. It takes off what the runtime and the start code keep of that size. The block is part of the image's memory, after the file.

## The room for tables

Generic code [is compiled once](REFERENCE.md#generic-code-is-compiled-once), and finds its types' sizes and methods in [tables](../compiler/backend/abi/tables/README.md) that a program builds as it first needs them. There is one for each generic function, type or impl with the types that it is used at, and none is ever freed. So what fills the room is how many such combinations a run meets, and not how often it calls or how much memory it claims: a kernel that claims a million frames by the same code needs no more than for one. Two things can make many combinations: a recursion whose types grow, and [a function that keeps values of several hidden types](../compiler/backend/abi/tables/README.md#limits) from `dyn`s.

`table_space` in a rule sets the room, 64 KiB by default and at least a page. Too little ends the program with [a 2](#why-it-ended), as too little stack does. No tool bounds what a program needs, and nothing proves that it is enough. So run the image through all that it does, with a stack that `tools/stack-depth` accepts, and lower `table_space` until it ends with a 2, which is then for want of tables, or until it is a page. Then give it well more than that.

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
- **The type has `#[derive(Launch)]`,** which needs no import, and so does each type in its fields, but for integers, `bool` and arrays. No impl can be written by hand. A type with a pointer or a reference can't have it, since the value comes from another image.
- **A program with a verdict has that type from another crate.** The type's own crate proves how it is read, and `main`'s crate can assume that only of others.
- **The loader has to keep the type's layout and its invariants.** Nothing checks the invariants when the program starts. The program and its proofs rely on them.
- **The example shows that the program can start at all.** It is a static of the type, and the program never sees it. A function can build a larger one, and its crate's rule then needs `const_eval = True`. [`tests/bare/listed`](../tests/bare/listed/machine/src/lib.rt) has this one:

  ```rattle
  #[repr(C)]
  #[derive(Drop, Launch)]
  pub struct Machine {
      count: usize,
      starts: [u64; MOST],
      ends: [u64; MOST],
      ghost has_some: { 0 < count },
      ghost has_room: { count ≤ 64 },
  }

  pub static SMALLEST: Machine = Machine::of_one(0x10_0000, 0x4000_0000);

  impl Machine {
      #[total]
      const fn of_one(start: u64, end: u64) -> Machine {
          let (mut starts, mut ends) = ([0; MOST], [0; MOST]);
          starts[0] = start;
          ends[0] = end;
          Machine { count: 1, starts, ends }
      }
  }
  ```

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

- **Such a `main` can have a `requires` over its two words,** for what the program relies on, and its proof has that as any function's does. No other `main` can have one. The verdict is then about the words that meet the clause, and nothing checks that the loader's do. The list beside the image gives the clause as an assumption. If no words meet it, the verdict says nothing of any run.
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
| [`launch`](../library/launch/src/lib.rt) | `stop_others` stops the other processors, `launch` leaves for another image, and the rest read the processor's state, all for an image that starts another one |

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

A verdict is about the program's MIR. Some images are made by a link with a theorem of its own, about what the image does on [a model of the processor](../compiler/backend/refinement/metal/README.md). [A theorem joins the two](../compiler/backend/build/metal/specs/Proved.antt): what the verdict claims of `main` then holds of the image, if its loader and the machine are [as the steps above ask](#what-the-loader-does), and any axiom of its proofs that the list names holds. It also stores only to its own memory, its stack and the memory that [its value](#a-value-from-the-loader) names, claimed or not, on every run, and never to its code. The image may still run out of stack or of room for tables. The build tries that link for a program that calls no foreign code and isn't called with words, on just the crates that antt accepted, and the list beside the image says which it was: `If its loader and the machine are as docs/BARE.md asks, the image does what that MIR says`, or `No theorem covers the image, because` with the reason. The image is built either way. These are the reasons, and so what the theorem leaves out:

| Reason | |
|---|---|
| only a `--baseline` build is proved | The default build runs an optimizer. `baseline = True` in a rule leaves it out. |
| it is a PE image | Only a flat image is proved. |
| the program calls foreign code, or a routine of the runtime by its symbol | Nothing proves those. |
| its `main` takes what its loader passes | Two words, as an `extern "win64"` one does. [A value](#a-value-from-the-loader) is covered. |
| the program can start another image | It uses the crate `launch`. |
| the program calls `NAME`, which the theorem leaves out | It covers `halt`, `read_tsc`, the port calls and `report`, which a panic makes. |
| a static of the program has a symbol that the runtime keeps for itself | |
| its stack leaves room for foreign code | As `--foreign-stack` asks. |

An image that another link made also rests on the backend, the link, the start code, the routines and the code that keeps why a program ended.

## What is missing

- [A theorem about most images](#what-is-proved-of-an-image).
- Interrupt handlers, and calls that write a control register or a model-specific one.
- A way for a PE image to return to its caller.
- A way for a program to show a panic's message. `core` gives it to the call `report`, which only keeps it for a debugger here.
- Formatting. `fmt` and `derive(Debug)` are in `std`.
