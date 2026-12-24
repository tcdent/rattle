# An image on the processor itself

What a backend has to prove of a flat image that runs with no operating system, so that the contracts of its MIR hold of it too. The statements are in the form of [`../linux/specs`](../linux/specs), against the model of the whole machine and not of a process. The build gives images that are proved to meet them, of some programs: [`docs/BARE.md`](../../../../docs/BARE.md#what-is-proved-of-an-image) lists which it leaves out. [`tests/bare/total`](../../../../tests/bare/total) is the first, and [`Proved.antt`](../../build/metal/specs/Proved.antt) says what that means. Behind it:

- **A small image that is put together by hand meets them,** on every host and wherever a loader puts it ([`AtEveryLaunch.antt`](tests/lemmas/AtEveryLaunch.antt)). It has the start code of a built image and the runtime's three routines, and its program calls itself for ever.
- **The start code that the compiler writes** brings the processor, on every run and from any state that a loader may leave, to where compiled code may run: SSE on with its default settings, and the direction flag clear ([`FromLoader.antt`](lemmas/FromLoader.antt)).
- **Any instruction that the compiler writes,** or a row of them, does on every run what the tables behind Linux's proofs say of it ([`Compiled.antt`](lemmas/Compiled.antt)).
- **A linked image meets the statements if the link and its program's objects do their part** ([`Whole.antt`](../../runtime/metal/program/lemmas/Whole.antt)). The build shows that of a program as it builds it.

All of this holds with any number of processors, if the loader leaves the others stopped. [`tests`](tests) has machines that meet all of it: one processor with nothing cached, one that still remembers what ran before, and two processors. No entry of their page tables is marked as used yet.

## The theorem

Every fair run of the image corresponds to a fair run of its MIR. A read or a write of a port shows as a call, and so does a read of the time-stamp counter, in the same order, and both runs end the same way. A panic ends the run, and shows nothing else: MIR's trace has its text as a call to `report`, which does nothing on this platform, so the traces are compared apart from it.

The image also runs nothing but its own code, and never writes any of it (`KeepsCode`). On Linux the file shows that, since its segments say what can't be written. A flat image has no segments, and a loader maps all of it to be written, so here it is a part of what is proved of each run. `Image.code_end` says where the code ends. The first page, whose jump is the first instruction to run, and the constants lie before that.

And it stores only where it may (`WritesWithin`): to its own bytes that aren't code, its stack, and what its loader calls usable. On Linux the kernel holds a process to its memory, and here nothing does. Two things are left out. A processor marks the entries of the loader's page tables as it uses them, which is no store of the program's. And the statement sees only what is usable, not whether the program has claimed it. Its MIR never stores to memory that it hasn't claimed, but nothing here says that of the image.

It applies to a program whose MIR can't fault, with no foreign code, that a loader has left as `IsLoaded` says. A loader promises that the image's address is a multiple of 4,096, so no static may ask for more. The compiler refuses such a type in source.

[`Claim.antt`](specs/Claim.antt) says the same of a program's own contract: it holds of what the image shows, as on Linux. An image shows no panic's report, so reports are taken out of a claim that may panic, and a program that never panics makes none. [`lemmas/Claim.antt`](lemmas/Claim.antt) proves it from the program's verdict, for an image that is compiled as the theorem above says. [`Theorem.antt`](../../build/metal/lemmas/Theorem.antt) joins the two.

## Limits

- **A PE image isn't covered.** What starts it may leave interrupts on, and what it calls by Microsoft's convention is foreign code that the model doesn't follow. Its verdict stops at MIR, as for any program with foreign code, with each such import as an axiom. An image is covered only if it has no foreign code, such as a kernel that such an image loads.
- **A program that starts another image isn't covered.** It stops the other processors with `stop_others`, a call of the crate `launch`, so its verdict is against a larger table, `launching_calls`. `IsCompiledFrom` and `MeetsClaim` name `metal_calls`, which doesn't have that call. If it is a PE image, the limit above rules it out as well. The image that it starts is covered, if it leaves that one as `IsLoaded` says.
- **One processor runs the image.** The loader has to leave each other one halted, with interrupts off and no NMI waiting, or waiting for a startup signal, as after an INIT that it has taken. No INIT or startup signal may be waiting for it, its timer has to be silent, and its stores have to have landed. One that waits in MWAIT isn't covered, since the model lets such a wait end at any time. So a loader that finds processors waiting that way has to stop them first, as with an INIT. A stopped processor whose paging is on may still mark the entries of its own page tables.
- **No device sends an interrupt, and none is not maskable.** A program that takes interrupts needs more than these statements have.
- **Memory is given once, at launch.** What the loader calls usable is what the program's verdict says that it may claim. Memory that the loader keeps for a while, such as what its page tables take, can't be added later: MIR has no operation for that which a program could name.

## What is assumed

- **The model of x86-64 is right.** That takes the conditions of its `CLAIM.md`: it is tested and not proved, and it covers Intel's processors from Haswell and AMD's from Zen, bare or in a virtual machine. It doesn't cover an emulator. It follows FRED, the newer way to deliver interrupts, on Intel's processors only. So FRED has to be off on AMD's when the image begins. No processor is ruled out for having it.
- **The processor is x86-64-v3 with an x2APIC**, which is the only interrupt controller. A machine without one isn't covered. CPUID has to say so too: it reports XSAVE, and lists the state of x87, SSE and AVX. That is no further limit on hardware, since x86-64-v3 has AVX and so XSAVE. A virtual machine that hides them from its guest isn't one.
- **No device writes memory or sends an interrupt,** which is what the model calls a closed machine. No NMI or machine check comes either. A port may give any value.
- **Every device answers a port access,** as [the table of calls](../../../../logic/metal/README.md) says. In the model, a system with one that never answers has no fair run.
- **The loader did what `IsLoaded` says:** the file is in ordinary memory, mapped where it is; the processor is in 64-bit mode and ring 0, with no breakpoint, single step or other setting that makes an instruction trap or fault; the image lies below 2^47; caches are on; every table that the loader's tables lead to is in ordinary memory, and none is in the image or its stack; and nothing can interrupt the processor before its first instruction.
- **Nothing is in the first page of memory or in the last one below 2^47,** which the rules for compiled code leave out: not the stack, the value that a loader passes, or usable memory. The image isn't at address 0.
- **The stack has its room, apart from the image.** Without a stack of its own, an image takes the bytes below its loader's pointer. A loader that puts the stack right above the image has to leave room for both.
- **Usable memory is mapped, and holds no page table that is in use.** The image runs on the tables that its loader left. The memory of those tables can stand as free in the map that a loader was given itself, so one that passes that map on as it is breaks this. A program that claimed such a table would keep to its MIR, and change what its own addresses mean.
- **Usable ranges are apart** (`are_usable`, the logic's own)**.** None is empty, starts at address 0 or overlaps another. They may touch, and stand in any order. MIR has no start with any other list.
- **An INIT that a loader sent has been taken.** A loader can stop the other processors with one. Nothing tells it when they have taken it: the x2APIC has no sign of that, neither vendor's manual bounds the time, and a processor that is in system management mode puts it off. So a loader waits, and that this was enough is assumed: when the image starts, no message is on its way and the others' stores have landed.
- **What processors remember** when the image starts is `StartsClean`, one definition, since no program can read it. A look-up that a processor holds and could use has to be one that its page tables give, but for the flags for used and written to. What it copied or read early of the image, of a value that is passed or of usable memory has to be what is in memory. Every store has to have landed, and no interrupt of a processor's own timer may still be on its way. So a loader drops what it has cached after it last changes its page tables, and runs a serializing instruction after it has written the image. On each processor it masks the timer, and then reads the timer's register, the one that has the mask, until bit 12 is clear: that bit is set while an interrupt is on its way. Then the interrupt has arrived and stands requested, or none was on its way. A request may stay: with interrupts off it wakes nothing and ends no halt. A program that turns interrupts on gets it.

## Reading order

These definitions are trusted, with [the model's](../model/README.md) that they cite.

| File | Contents |
|---|---|
| [`Loaded.antt`](specs/Loaded.antt) | `IsLoaded`, what a loader leaves |
| [`Observe.antt`](specs/Observe.antt) | What shows of a run, in MIR's terms |
| [`Subset.antt`](specs/Subset.antt) | The instructions that an image may run in ring 0 |
| [`Passed.antt`](specs/Passed.antt) | What the bytes that a loader passes say to the program |
| [`Executable.antt`](specs/Executable.antt) | `RunsAs` and `IsCompiledFrom` |
| [`Claim.antt`](specs/Claim.antt) | `MeetsClaim`, what an image keeps of its program's contract |
| [`Standing.antt`](specs/Standing.antt) | `StandsFor`, when an image of one program is one of another, as after pruning |
| [`Built.antt`](specs/Built.antt) | `IsFlatImageOf`, the same of the bytes that the compiler writes |
| [`Calls.antt`](../../../../logic/metal/calls/src/Calls.antt) | The calls that a program may make |
| [`Launch.antt`](../../../../logic/metal/inputs/src/Launch.antt) | How a program sees what the loader passes |
