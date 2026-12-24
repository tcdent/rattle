#!/bin/bash
# SPDX-License-Identifier: Apache-2.0

set -euo pipefail

expected='hello from nothing
rdi 000000001234abcd
rsp 0000000000400000
zeroed
relocated
frame 000000000000005a
clock moves
selected 0000000080000000
bridge 0000000012378086
vendor 0000000000008086
cursor 000000000000005a
again
hello from nothing
rdi 0000000000000077
rsp 0000000000400000
zeroed
relocated
frame 000000000000005a
clock moves
selected 0000000080000000
bridge 0000000012378086
vendor 0000000000008086
cursor 000000000000005a
rsi 0000000000000088
halting'

found=$(tests/bare/boot.sh tests/bare/hello/hello)
if [ "$found" != "$expected" ]; then
  echo "the image wrote:" >&2
  echo "$found" >&2
  exit 1
fi

# `entry_register` gives the loader's own stack pointer, though the start code aligns the stack.
found=$(CALLED=3 tests/bare/boot.sh tests/bare/hello/hello 2> /dev/null | grep -m 1 '^rsp')
if [ "$found" != 'rsp 00000000003ffffd' ]; then
  echo "with a stack that ends 3 bytes lower the image wrote: $found" >&2
  exit 1
fi
