#!/bin/bash
# SPDX-License-Identifier: Apache-2.0

# How many instructions of each image keep a value below `rsp`. Compiled code and the tables' runtime
# do so on Linux, where a signal's handler spares 128 bytes there. An image with nothing under it
# can't, once it takes interrupts.

set -euo pipefail

check() {
  local found
  found=$(tests/bare/below_rsp.sh "tests/bare/$1/$1")
  if [ "$found" != "$2" ]; then
    echo "$1 has $found such instructions, and not $2" >&2
    exit 1
  fi
}

check hello 2783
check kernel 2785
check panics 2780
check overflows 2780
