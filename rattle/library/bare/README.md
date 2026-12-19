# bare

Imports of [the routines](../../docs/BARE.md#routines) that any program with nothing under it can call: I/O ports, halting, turning interrupts off, and the registers that its loader set. Each is a safe function whose contract says nothing of a device, and a verdict lists it as an axiom.

The other routines have no import here, since what one assumes depends on its use. A program imports those itself, with a contract for each use.

Only `rattle link --bare` provides the routines, so a Linux program that calls one doesn't link.
