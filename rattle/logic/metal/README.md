# Metal

An x86-64 processor with nothing under it, as a platform for a program's theorem. `../linux` is the other one, and each library here has the place and the form of its counterpart there.

| Library | What it holds | In `../linux` |
|---|---|---|
| `calls` | The target, and the table of calls | `calls` |
| `signatures` | How a crate describes each call | `signatures` |
| `inputs` | The loader: how a program gets its launch value | `inputs` |
| `host` | That the table has what crates ask of a host | `host` |

`../statements/tests/src/System/Ports.antt` has a total program on this host, whose claim is about a port.

## Big ideas

- **A port is reached by a system call.** A read or a write of an I/O port is a request and a reply in the trace, like any call. So a claim can say which ports a program wrote, with which bytes and in which order, and nothing here says what a device does with them.
- **A device may answer anything.** A read's row allows every byte, whatever the trace so far.
- **A port access returns.** On Linux a call may wait for ever, so the compiler's total claims assume that none returns. Here a call is an instruction or a few, and `calls` says which ones a total claim takes to return. A crate asks for that of each such call that it makes, as it asks for the call, so its total functions may make it.
- **The time-stamp counter is a call.** `read_tsc` answers any word, whatever the trace so far. So a loop that waits for it to move isn't total, and a program has to learn its rate elsewhere.
- **There are two tables.** `launching_calls` is `metal_calls` and `stop_others`, for an image that launches another. The verdict names the table, and the link refuses any other program that reaches that call. A crate names no table, so one proof of it links into both kinds of image.
- **`halt` is the exit.** It takes a status, since a call that ends a program has one, and nothing reads it.
- **The target has no mapping, threads or thread locals.** It has system calls, which the ports are.

## What is assumed of the platform

- Whatever starts an image gives it a value that `inputs/src/Launch.antt` allows. A program's claim takes that on trust, the invariant of the value's type included.
- Every device answers a port access. In the model of x86-64 a system with a device that never answers has no fair run.

## Limits

- `calls` is trusted, as `../linux/calls` is. Its rows are written by hand. Linux's are copied from a model of x86-64 and Linux, and the backend's theorem proves that Linux does no more. No model gives these rows, and nothing yet proves that the machine does no more.
- A verdict uses the loader that adds nothing, so no program has a launch value yet. `inputs/src/Launch.antt` has the one that will give it, and `Proofs` there shows that it judges a value as MIR's start does. `host/src/Loading.antt` shows that a program with no usable memory starts with every such value, and `Starting.antt` that its threads then share it as plain memory, as they share a read-only static. For that the crate of `main` has to export `launch_law`, and its `main` has to view the memory at the launch type. The compiler writes neither yet.
- An access of 2 or 4 bytes needs a port that is a multiple of that. The processor may split any other into smaller ones, which the trace would then show in their place.
- A signature that returns a number allows a negated error number, which no row here gives. So code that reads a port has a branch that never runs.
- `report` answers how many bytes it showed, which is at most what it was sent. The runtime keeps the text for a debugger, shows none and answers 0, and a program can't yet say otherwise.
- Interrupts are off, as `../semantics/README.md` says of a target without threads.
