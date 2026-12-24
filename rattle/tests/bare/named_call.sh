#!/bin/bash
# SPDX-License-Identifier: Apache-2.0

# Only the platform's own library declares its calls. Even there, a name that the platform doesn't have is refused where
# a program is linked, and so is the routine that only an import's adapter calls, by whatever name.
set -euo pipefail

rattle=$(realpath -s "$RATTLE")
core=$(realpath -s "$(dirname "$0")/../../library/core/src/lib.rt")
mkdir -p "$1"
cd "$1"

# declare NAME: a crate with a call of this name.
declare_call() {
  cat << END
#![targets("x86_64-metal")]

#[system_call = "$1"]
pub unsafe fn call(port: u32) -> isize;
END
}

build() {
  "$rattle" build --unproved --baseline --target x86_64-metal --output app --crate-name app --library-crates core,metal \
    "core=$core" "$@" 2>&1 | grep '^error' || true
}

{ declare_call port_in8; echo 'fn main() -> u8 { 0 }'; } > own.rt
said=$(build app=own.rt,core)
[[ "$said" == *"can declare a system call"* ]] || { echo "a program's own call gave '$said'" >&2; exit 1; }

# asking NAME: the errors of a program that makes the call of this name, which the library declares.
printf '#![targets("x86_64-metal")]\nfn main() -> u8 { unsafe { metal::call(0) as u8 } }\n' > app.rt
asking() {
  declare_call "$1" > metal.rt
  build metal=metal.rt,core app=app.rt,core,metal
}

[ -z "$(asking port_in8)" ]
for name in nothing after_win64 adapters::after_win64 adapters.after_win64 adapters-after_win64 adapters/after_win64; do
  said=$(asking "$name")
  [[ "$said" == *"makes a system call that the program's target doesn't have" ]] || { echo "asking for \`$name\` gave '$said'" >&2; exit 1; }
done
