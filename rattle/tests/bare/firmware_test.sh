#!/bin/bash
# SPDX-License-Identifier: Apache-2.0

set -euo pipefail

expected="hello from firmware's console
the memory map has a size
the image has its protocol
halting"

found=$(tests/bare/boot_efi.sh tests/bare/firmware/firmware)
if [ "$found" != "$expected" ]; then
  echo "the application wrote:" >&2
  echo "$found" >&2
  exit 1
fi
