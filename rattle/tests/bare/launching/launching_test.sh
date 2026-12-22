#!/bin/bash
# SPDX-License-Identifier: Apache-2.0

set -euo pipefail

list=tests/bare/launching/launching.verdict.axioms
# The call that only such an image may make is in its table, so it is no axiom.
grep -q '^the program.s MIR for x86_64-metal, as an image that launches another, keeps .* assumes no axiom$' $list
if grep -q '^axiom' $list; then exit 1; fi
# Any other program's note names only the target.
grep -q '^the program.s MIR for x86_64-metal keeps ' tests/bare/idle/idle.verdict.axioms
