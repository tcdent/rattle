#!/bin/bash
# SPDX-License-Identifier: Apache-2.0

# No instruction of an image with nothing under it may keep a value below `rsp`, where an interrupt would
# overwrite it. interrupted_test.sh has the interrupts.

set -euo pipefail

check() {
  local found
  found=$(tests/bare/below_rsp.sh "tests/bare/$1/$1")
  if [ "$found" != "$2" ]; then
    echo "$1 has $found such instructions, and not $2" >&2
    exit 1
  fi
}

check hello 0
check kernel 0
check panics 0
check overflows 0
