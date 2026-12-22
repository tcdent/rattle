# launch

What an image can do that starts another one, such as a boot program that starts a kernel. Such an image has a table of calls of its own, with what no other program may do. So a kernel that reaches one of these isn't linked with a proof.

`stop_others` is a call of the platform, like those of [`metal`](../metal/README.md). Only an image that makes it has the code for it.
