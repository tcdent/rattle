#!/bin/bash
# SPDX-License-Identifier: Apache-2.0

# recheck.sh ANTT_CORE CACHE...: checks all that a program's verdict rests on, and that it has no axiom.

set -euo pipefail

core=$1 shown=$TEST_TMPDIR/shown
"$core" --kernel new -j 8 --step-limit 400000000000 --memory-limit 24GiB --allow-native-ext nat,char,string \
  --allow-axioms Prim.Axiom.lem,Prim.Axiom.ac --show Program.theorem "${@:2}" > "$shown" 2>&1 ||
  { tail -5 "$shown" >&2; exit 1; }

rests=$(grep -A1 '^"Program.theorem"' "$shown" | tail -1)
echo "$rests"
[[ $rests == *"axioms: none" ]]
