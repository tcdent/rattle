#!/bin/bash
# SPDX-License-Identifier: Apache-2.0

# A kernel writes to memory that its loader says is free, away from the example's, and sends what it reads there.

set -euo pipefail

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
image=tests/bare/claiming/claiming

# 16 pages from 40 MiB on, as two words of eight bytes, the least first.
printf '\x00\x00\x80\x02\0\0\0\0\x10\0\0\0\0\0\0\0' > "$work/value"
output=$(LAUNCH_VALUE=$work/value tests/bare/boot.sh $image 3 "$work/ending")
[ "$output" = '!' ] || { echo "it sent '$output'" >&2; exit 1; }
read -r _ status < "$work/ending.registers"
[ $((0x$status)) = 0 ] || { echo "it returned $((0x$status))" >&2; exit 1; }
