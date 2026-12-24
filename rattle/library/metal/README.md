# metal

What a program with nothing under it asks of the machine: I/O ports, the time-stamp counter, and halting. Each of these is a call of the platform, as Linux's system calls are, so it shows in the program's trace.

- **Each function has two contracts.** The plain one is for a caller that keeps no log. The one named `io` says that the function makes just that one call, with those arguments, so a `main` can claim which ports it reads and writes, with what and in which order.
- **All but `halt` are total.** On Linux a call may wait for ever. Here [the table](../../logic/metal/calls/src/Calls.antt) says that these return.
- **A result is any value of its type.** A device may answer anything, and nothing says how fast the counter counts.
- **What a device does with a write is in no contract.** It may write memory that the program owns, which would break every guarantee. A program that drives such a device has to keep it from that.

`entry_words` isn't a call. It reads the two words that an `extern "win64" fn main` is entered with, which the start code has put in a static, so a trace doesn't show it. Only the loader of such a program has that static. The crate is `sliced`, so a program with any other `main` links without the function.

## Memory

[`memory`](src/memory.rt) is for the memory that the loader lets a program use beside its own.

- **`Unclaimed` is the account of it.** A contract sees which ranges there are, and every claim and release so far. `claim` takes bytes that lie in one range and that nobody has. It can't be refused: a wrong claim is a proof that fails.
- **`Claimed` is the bytes.** It has no size, so whoever holds one says where the bytes are at each use, and its contract checks that. `bytes_mut` lends them as slots, which are unset at first, and `bytes` gives them to read once all are set.
- **Neither can be dropped,** so no claim is lost by accident.
- **`memory()` gives the account to the first who asks,** and `None` to anyone after that. Its ranges are [what the launch value names](../../docs/BARE.md#a-value-from-the-loader), and nothing is claimed yet. A proof can't show that a call is the first, so a program has to handle `None`.
- **The image of a program that claims can be proved,** [as any other can](../../docs/BARE.md#what-is-proved-of-an-image). It stores only to its own memory, its stack and the memory that its value names. Its MIR stores only to what it has claimed of that, and nothing says so of the image. [`tests/bare/claiming`](../../tests/bare/claiming/src/main.rt) is an example.

`specs/Lib.antt` has the words of the contracts, and `specs/Lemmas/Steps.antt` what a proof by hand of another such call needs, as in [`launch`](../launch/README.md).
