#!/bin/bash
# SPDX-License-Identifier: Apache-2.0

# The rules' own list of targets is the compiler's.
set -euo pipefail

quoted() { grep -oE '"x86_64-[a-z0-9_]+"' | sort -u; }
compiler=$(sed -n '/pub fn name(self)/,/^    }/p' compiler/resolve/src/collect/options.rt | quoted)
rules=$(sed -n '/^PLATFORM_LOGIC = {/,/^}/p' bazel/targets.bzl | quoted)
[ "$(wc -l <<< "$compiler")" -gt 1 ]
diff <(echo "$compiler") <(echo "$rules")
