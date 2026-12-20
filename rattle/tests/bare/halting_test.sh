#!/bin/bash
# SPDX-License-Identifier: Apache-2.0

# What a panic and a stack overflow write to the port that their link names, before they halt.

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

check panics "panicked: the loader's word wasn't zero"
check overflows "stack overflow"
