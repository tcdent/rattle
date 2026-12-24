#!/bin/bash
# SPDX-License-Identifier: Apache-2.0

set -euo pipefail

reviewed=tests/bare/foreign/foreign.axioms changed=$TEST_TMPDIR/changed

# edited EDIT: what the comparison says of the list after this edit, which has to change it.
edited() {
  sed "$1" "$reviewed" > "$changed"
  ! cmp -s "$reviewed" "$changed" || { echo "this edit changes nothing: $1" >&2; exit 1; }
  bazel/compare_axioms.sh "$reviewed" "$changed" old new > "$TEST_TMPDIR/said" 2>&1
}

edited 's/^No theorem covers.*/Another sentence./' || { cat "$TEST_TMPDIR/said"; exit 1; }
for edit in 's/result ≡ 7/result ≡ 8/' 's/^axiom foreign::answer/axiom foreign::other/' '/Its type is/d' '/^axiom/,$d'; do
  if edited "$edit" || ! grep -qF 'cp new old' "$TEST_TMPDIR/said"; then
    echo "not noticed: $edit" >&2
    exit 1
  fi
done
