# bare

Imports of [the routines](../../docs/BARE.md#routines) that any program with nothing under it can call: turning interrupts off, and the registers that its loader set. Each is a safe function, and a verdict lists it as an axiom. I/O ports, the time-stamp counter and halting are calls of the platform, in [`metal`](../metal/README.md).

The other routines have no import here, since what one assumes depends on its use. A program imports those itself, with a contract for each use.

Only a link for `x86_64-metal` provides the routines, so that is the one target that this crate lists.
