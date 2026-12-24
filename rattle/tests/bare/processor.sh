#!/bin/bash
# SPDX-License-Identifier: Apache-2.0

# No step makes or checks code with AVX-512 for a target whose start code doesn't turn it on.
set -euo pipefail

rattle=$(realpath -s "$RATTLE")
wide=x86-64-v4+vbmi2+vnni+vpopcntdq
want="error: a program for \`--target x86_64-metal\` can't have the AVX-512 of this \`--processor\`, since nothing turns that on"

for step in theorem verdict; do
  got=$("$rattle" $step --target x86_64-metal --processor $wide --crate-name app --output app app.rt 2>&1) && exit 1
  [ "$got" = "$want" ] || { echo "$step: $got"; exit 1; }
  # Linux has it, so there only the missing file is wrong.
  got=$("$rattle" $step --processor $wide --crate-name app --output app app.rt 2>&1) && exit 1
  [[ $got != *AVX-512* ]] || { echo "$step for Linux: $got"; exit 1; }
done
