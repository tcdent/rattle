#!/bin/bash
# SPDX-License-Identifier: Apache-2.0

# A program sees the value that its loader passed, which differs from its example in every field, and one
# whose loader passed another size never runs.

set -euo pipefail

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
image=tests/bare/taken/printed/printed

# word NUMBER..: as eight bytes each, the least first.
word() {
  local number shift
  for number; do
    for shift in 0 8 16 24 32 40 48 56; do
      printf "\\x$(printf %02x $((number >> shift & 255)))"
    done
  done
}

{
  word 0x1000 0x5000000 0 0  0x4000000 0x6000000 0 0  2
  word 0x4000000 0 0 0  0x4001000 0 0 0  1
  word 0xf5a10
} > "$work/value"
LAUNCH_VALUE=$work/value tests/bare/boot.sh $image 3 "$work/ending" > "$work/output"
diff - "$work/output" <<'END'
ram 0000000000001000 0000000004000000
ram 0000000005000000 0000000006000000
reserved 0000000004000000 0000000004001000
00000000000f5a10
END

output=$(LAUNCH_VALUE=$work/value LAUNCH_SIZE=151 tests/bare/boot.sh $image 3 "$work/ending")
reason=$(od -An -tu4 -j1032 -N4 "$work/ending" | tr -d ' ')
[ -z "$output" ] && [ "$reason" = 3 ] || { echo "with one byte less it wrote '$output', and left the reason $reason" >&2; exit 1; }
