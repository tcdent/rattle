#!/bin/bash
# SPDX-License-Identifier: Apache-2.0

# launch_test.sh LAUNCH_IMAGE: a program sees the value that its loader passed, in memory of its own, and one
# whose loader passed another size never runs.

set -euo pipefail

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

# check LAUNCH_IMAGE START SIZE OUTPUT REASON [words]
check() {
  local output reason
  "$1" "$work/image" "$2" "${6:-}"
  # The loader has the value at 0x3e0001 and the image at 0x200000, and they have to be apart.
  [ "$(od -An -tu8 -j24 -N8 "$work/image")" -le $((0x1e0000)) ] || { echo "the image is too large" >&2; exit 1; }
  output=$(LAUNCH_SIZE=$3 tests/bare/boot.sh "$work/image" 3 "$work/ending")
  reason=$(od -An -tu4 -j1032 -N4 "$work/ending" | tr -d ' ')
  if [ "$output" != "$4" ] || [ "$reason" != "$5" ]; then
    echo "$2, $3 bytes: it wrote '$output', and left the reason $reason" >&2
    exit 1
  fi
}

check "$1" metal 13 "launch value!..." 0
check "$1" metal 12 "" 3
check "$1" metal 14 "" 3
# In two registers it has no size to be wrong.
check "$1" metal 12 "launch value!..." 0 words
check "$1" bare 13 "launch value!!dr" 0 words
# The start code of `--bare` sets none of this, which shows that the last three are real tests.
check "$1" bare 13 "launch value!!dr" 0
