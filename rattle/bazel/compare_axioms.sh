#!/bin/bash
# SPDX-License-Identifier: Apache-2.0

# compare_axioms.sh REVIEWED NEW PATH_OF_REVIEWED PATH_OF_NEW: see axioms.bzl. An axiom, or what is assumed of a loader,
# starts at the margin, and all that belongs to it is indented below. The sentences around them are neither.
set -euo pipefail

axioms() {
  grep -E '^(axiom|assumption)\b|^    ' "$1" || true
}

if ! diff -u --label "$3" --label "$4" <(axioms "$1") <(axioms "$2"); then
  echo "error: the program's verdict assumes something else than was reviewed; to accept this once you have read it:" >&2
  echo "  cp $4 $3" >&2
  exit 1
fi
