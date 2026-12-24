#!/bin/bash
# SPDX-License-Identifier: Apache-2.0

# No code of the compiler names a platform, but for the one list of them and what each says of itself. All else asks
# a platform's description, so that another platform needs no edit there. A comment may give one as an example.
set -euo pipefail

# The list; the descriptions; and the runtimes, each of which is a platform's own code.
own='^compiler/(resolve/src/collect/options\.rt|targets/|backend/runtime/)'
list=compiler/resolve/src/collect/options.rt
variants=$(sed -n '/^pub enum BuildTarget {/,/^}/s/^    \([A-Z][A-Za-z0-9]*\),$/\1/p' $list | paste -sd '|')
[[ $variants == *'|'* ]] || { echo "no list of targets in $list"; exit 1; }
name="\\b($variants)\\b"'|x86_64-[a-z]+|\b[Mm][Ee][Tt][Aa][Ll]\b|\bLINUX\b|\b(fn|mod|use) linux\b|\blinux::|::linux\b'

# leaks FILE..: the lines with such a name, without comments and without a crate's own list of its targets.
leaks() {
  grep -nHE "$name" "$@" | grep -vE '^[^:]+:[0-9]+:\s*//|#!\[targets\(' || true
}

files=$(find -L compiler -name '*.rt' | grep -v '/tests/' | grep -vE "$own")
[ "$(wc -l <<< "$files")" -gt 1000 ] || { echo "too few sources to have looked at"; exit 1; }
found=$(leaks $files)
[ -z "$found" ] || { echo "a platform is named outside its description:"; echo "$found"; exit 1; }

# The test sees such a line.
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
printf '%s\n' 'if target == BuildTarget::X64Linux {}' '    // On x86_64-metal, for instance.' '"for x86_64-metal"' 'Stack::linux()' '#![targets("x86_64-linux")]' > "$work/code.rt"
[ "$(leaks "$work/code.rt" | cut -d: -f2 | tr '\n' ' ')" = "1 3 4 " ]
