#!/bin/bash
# SPDX-License-Identifier: Apache-2.0

# The list beside an image says whether that is proved to do what its MIR says, and if not, why.
set -euo pipefail

covered='^If its loader and the machine are as docs/BARE.md asks, the image does what that MIR says, '
grep -q "$covered" tests/bare/total/total.verdict.axioms

# says NAME REASON: this program's image isn't, for that reason.
says() {
  local list=tests/bare/$1.verdict.axioms
  if grep -q "$covered" "$list" || ! grep -qF "No theorem covers the image, because $2" "$list"; then
    echo "$1:"
    cat "$list"
    exit 1
  fi
}

says total/total.default 'only a `--baseline` build is proved'
says taken/taken 'only a `--baseline` build is proved'
