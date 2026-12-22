#!/bin/bash
# SPDX-License-Identifier: Apache-2.0

# An interrupt may arrive on the program's stack after any instruction, and then takes all the memory below `rsp`.
# Here one arrives after each, and fills that memory. A program that keeps anything there goes wrong. This finds what
# below_rsp.sh can't see, such as a store through another register, but only in code that these programs run.

set -euo pipefail

errors=$(mktemp)
trap 'rm -f "$errors"' EXIT

# check SECONDS COMMAND..: the command boots one program, and fails if it writes something else than usual.
check() {
  local taken
  INTERRUPTED=1 BOOT_SECONDS=$1 "${@:2}" 2> "$errors" || { cat "$errors" >&2; exit 1; }
  taken=$(sed -n 's/^interrupts: //p' "$errors")
  # Clearing the image's zeros alone takes more than this.
  if [ "${taken:-0}" -lt 10000 ]; then
    echo "$2: only ${taken:-no} interrupts arrived" >&2
    exit 1
  fi
}

check 20 tests/bare/hello_test.sh
check 20 tests/bare/kernel_test.sh
