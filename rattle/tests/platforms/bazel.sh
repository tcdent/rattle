#!/bin/bash
# SPDX-License-Identifier: Apache-2.0

# The rules' own list of targets is the compiler's, and that of the library's crates for one alone is what those say.
set -euo pipefail

quoted() { grep -oE '"x86_64-[a-z0-9_]+"' | sort -u; }
compiler=$(sed -n '/pub fn name(self)/,/^    }/p' compiler/resolve/src/collect/options.rt | quoted)
rules=$(sed -n '/^PLATFORM_LOGIC = {/,/^}/p' bazel/targets.bzl | quoted)
[ "$(wc -l <<< "$compiler")" -gt 1 ]
diff <(echo "$compiler") <(echo "$rules")

# The library's crates that list one target alone, as their sources say it: TARGET CRATE, one on a line.
listed=$(for file in library/*/src/lib.rt; do
  target=$(sed -nE 's|^#!\[targets\(("[^",]*")\)\]$|\1|p' "$file")
  [ -z "$target" ] || echo "$target ${file#library/}"
done | sed 's|/src/lib.rt$||' | sort)
rules=$(sed -n '/^OWN_CRATES = {/,/^}/p' bazel/targets.bzl | sed -nE 's/^ *("[^"]*"): \[(.*)\],$/\1 \2/p' |
  while read -r target crates; do for crate in $(tr -d '",' <<< "$crates"); do echo "$target $crate"; done; done | sort)
[ "$(ls library/*/src/lib.rt | wc -l)" -gt 9 ] && [ -n "$listed" ]
diff <(echo "$listed") <(echo "$rules")
