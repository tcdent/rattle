# metal

What a program with nothing under it asks of the machine: I/O ports, the time-stamp counter, and halting. Each of these is a call of the platform, as Linux's system calls are, so it shows in the program's trace.

- **Each function has two contracts.** The plain one is for a caller that keeps no log. The one named `io` says that the function makes just that one call, with those arguments, so a `main` can claim which ports it reads and writes, with what and in which order.
- **All but `halt` are total.** On Linux a call may wait for ever. Here [the table](../../logic/metal/calls/src/Calls.antt) says that these return.
- **A result is any value of its type.** A device may answer anything, and nothing says how fast the counter counts.
- **What a device does with a write is in no contract.** It may write memory that the program owns, which would break every guarantee. A program that drives such a device has to keep it from that.

`entry_words` isn't a call. It reads the two words that an `extern "win64" fn main` is entered with, which the start code has put in a static, so a trace doesn't show it. Only the loader of such a program has that static. The crate is `sliced`, so a program with any other `main` links without the function.

`specs/Lib.antt` has the words of the contracts, and `specs/Lemmas/Steps.antt` what a proof by hand of another such call needs, as in [`launch`](../launch/README.md).
