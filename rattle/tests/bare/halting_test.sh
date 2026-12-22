#!/bin/bash
# SPDX-License-Identifier: Apache-2.0

# A panic and a stack overflow each stop the program where they happen. boot.sh checks that the
# processor halts there.

set -euo pipefail

check() {
  local found
  found=$(tests/bare/boot.sh "tests/bare/$1/$1")
  if [ "$found" != "$2" ]; then
    echo "$1 wrote:" >&2
    echo "$found" >&2
    exit 1
  fi
}

check panics a
check overflows a
