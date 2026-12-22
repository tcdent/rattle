#!/bin/bash
# SPDX-License-Identifier: Apache-2.0

set -euo pipefail

expected="hello, with a verdict
the loader's word
none
ok!"

found=$(tests/bare/boot.sh tests/bare/kernel/kernel)
if [ "$found" != "$expected" ]; then
  echo "the image wrote:" >&2
  echo "$found" >&2
  exit 1
fi
grep -q '^axiom kernel::ram, of the symbol `identity`$' tests/bare/kernel/kernel.verdict.axioms
grep -q 'each `kernel::Counted` keeps `ghost small: { count < 4 }`' tests/bare/kernel/kernel.verdict.axioms
head -1 tests/bare/kernel/kernel.verdict.axioms | grep -q 'MIR for x86_64-metal keeps'
