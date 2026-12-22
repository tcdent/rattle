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
again
hello from nothing
rdi 0000000000000077
rsp 0000000000400000
zeroed
relocated
frame 000000000000005a
clock moves
rsi 0000000000000088
halting'

found=$(tests/bare/boot.sh tests/bare/hello/hello)
if [ "$found" != "$expected" ]; then
  echo "the image wrote:" >&2
  echo "$found" >&2
  exit 1
fi
