# launch

What an image can do that starts another one, such as a boot program that starts a kernel. Such an image has a table of calls of its own, with what no other program may do. So a kernel that reaches one of these isn't linked with a proof.

- **`stop_others` tells the other processors to stop,** and gives a token that says so. `launch` takes that token, so no program can launch without it. That they have stopped isn't shown: a caller has to wait.
- **`launch` leaves for the other image,** with a stack, the value for its `main` and the root of new page tables. `launch_alone` is the same for a `main` that takes nothing. A claim about the program can say which bytes it launches, since the call shows them.
- **`runs_on_new_tables` gives the first and the last byte of this image that run after the switch.** The new tables have to map their pages too, which is easy to forget, and nothing checks it.
- **`Processor::read` and `Processor::check` tell a loader whether its processor is as [the image needs it](../../docs/BARE.md#what-the-loader-does),** as far as a read can show that. The check gives the first thing that isn't right, and its contract says which bits it compared. That the processor has what it answers is trusted.

`launch` is `unsafe`: its contract asks for what numbers can show, and its text lists the rest.

These are calls of the platform, like those of [`metal`](../metal/README.md). Only an image that makes one has the code for it.
