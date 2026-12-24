#!/bin/bash
# SPDX-License-Identifier: Apache-2.0

# A root `main` with a parameter is a library's own function, on any target. Only a program can't have it, and on
# x86_64-metal the message says how a `main` takes a value from its loader.
set -euo pipefail

rattle=$(realpath -s "$RATTLE")
core=$(realpath -s "$(dirname "$0")/../../library/core/src/lib.rt")
source=$(realpath -s "$(dirname "$0")/no_example.rt")
mkdir -p "$1"
cd "$1"

build() {
  "$rattle" build --unproved --baseline --target $1 --output app --crate-name app --library-crates core \
    "core=$core" "app=$source,core" 2>&1 | grep '^error' || true
}

# As a library it compiles.
"$rattle" interface --library-crates core --crate-name core --output core.interface "$core"
"$rattle" interface --target x86_64-metal --crate-name app --output app.interface --interface core.interface "$source"

upstream="error: \`app::main\` must be defined in the crate's root, with no parameters and no \`async\`"
[ "$(build x86_64-linux)" = "$upstream" ]
[ "$(build x86_64-metal)" = "$upstream; one that takes a value from its loader needs an \`#[example(..)]\` that names a static of that type" ]

# With one it is a flat image, and no PE image, whose loader passes no value.
{ sed 's/^fn main/#[example(SMALLEST)]\nfn main/; s/"x86_64-linux", //' "$source"; } > given.rt
source=given.rt
[ -z "$(build x86_64-metal)" ]
[ "$(build "x86_64-metal --format pe")" = "error: this program's \`main\` takes a value from its loader, so it needs \`--format flat\`; in Bazel, \`format = \"flat\"\`" ]
