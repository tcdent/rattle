#!/bin/bash
# SPDX-License-Identifier: Apache-2.0

set -euo pipefail

list=tests/bare/launching/launching.verdict.axioms
grep -q '^this verdict is conditional: the program.s MIR for x86_64-metal, as an image that launches another, keeps ' $list
grep -q '^axiom launch::stop_others, of the symbol `stop_others`$' $list
# Any other program's note names only the target.
grep -q '^the program.s MIR for x86_64-metal keeps ' tests/bare/idle/idle.verdict.axioms
