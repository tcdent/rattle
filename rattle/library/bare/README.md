# bare

Imports of [the routines](../../docs/BARE.md#routines) that a program with nothing under it can call: I/O ports, halting, turning interrupts off, and the registers that its loader set. Each is a safe function whose contract says nothing of a device, and a verdict lists it as an axiom.

`jump` and `call_win64` are here too, with contracts that say nothing of the code that they reach. A program that wants a verdict to say more imports those routines itself.

Only `rattle link --bare` provides the routines, so a Linux program that calls one doesn't link.
