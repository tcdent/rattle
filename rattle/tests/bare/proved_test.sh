#!/bin/bash
# SPDX-License-Identifier: Apache-2.0

# The list beside an image says whether that is proved to do what its MIR says, and if not, why.
set -euo pipefail

covered='^If its loader and the machine are as docs/BARE.md asks, the image does what that MIR says, '
for program in total halts clock unreached refuses claiming; do
  grep -q "$covered" tests/bare/$program/$program.verdict.axioms || { cat tests/bare/$program/$program.verdict.axioms; exit 1; }
done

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

# An axiom of the logic comes first, and the image is proved all the same.
list=tests/bare/classical/classical.verdict.axioms
if ! head -1 "$list" | grep -q 'keeps `main`.s contract if the axioms of the logic below hold$' ||
  grep -q 'assumes no axiom' "$list" || ! grep -q 'Prim.Axiom.lem' "$list" || ! grep -q "$covered" "$list"; then
  cat "$list"
  exit 1
fi

# assumes NAME END: its `main` has a `requires`, which its list gives as an assumption, and the first line ends so.
assumes() {
  local list=tests/bare/$1.verdict.axioms
  if ! head -1 "$list" | grep -q "that its .requires. allows, keeps .main..s contract$2\$" ||
    ! grep -q 'says nothing of any run' "$list" || ! grep -q '^    *requires {' "$list" ||
    grep -q 'assumes no axiom' "$list" || grep -q "$covered" "$list"; then
    echo "$1:"
    cat "$list"
    exit 1
  fi
}

assumes assuming/assuming ''
assumes assuming/calling/calling ' if these axioms hold'
