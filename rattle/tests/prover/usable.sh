#!/bin/bash
# SPDX-License-Identifier: Apache-2.0

# `ghost usable` in a type that derives `Launch` says which memory a program may claim. It is no claim about every
# value there, and it is one in any other type.
source "$(dirname "$0")/steps.sh"
library=lib

proving_step() {
  step "$@" "$work/lib.rt" "${logic[@]}" --checked-logic "$work/lib.logic" --untracked
}

# refused MESSAGE COMMAND...
refused() {
  if ! fails "${@:2}" || ! grep -qF -- "$1" "$work/errors"; then
    echo "expected the refusal: $1"
    cat "$work/errors"
    exit 1
  fi
}

cat > "$work/specs.antt" << END
from Prim.Native.Nat use ℕ
from RattleLanguage.Bytes use Range, range
from std.List use List, [], ◌∷◌
abbrev pub one_range : (start size : ℕ) → List Range
one_range start size = [ range start size ]
END

cat > "$work/proofs.antt" << END
from RattleGenerated.Prelude use ThisTarget
mod proofs ⦃this_target : ThisTarget⦄ where
use Rattle.lib.crate.needs as needs
pub stock-invariant_of-result {𝓁} : needs.stock-invariant_of-result-goal {𝓁}
stock-invariant_of-result known = grind_qf
pub tool-invariant_of-result {𝓁} : needs.tool-invariant_of-result-goal {𝓁}
tool-invariant_of-result known = grind_qf
END

# prove RANGES PAGES USES, of a value of each type.
prove() {
  cat > "$work/lib.rt" << END
#[lang = "prelude"] pub mod prelude {}
#[lang = "launch"] pub trait Launch {}
impl Launch for u64 {}
#[repr(C)]
#[derive(Launch)]
pub struct Stock { start: u64, pages: u64, ghost few: { pages ≤ 1024 }, ghost usable: { $1 } }
pub struct Tool { uses: u64, ghost usable: { 0 < uses } }
pub fn stock() -> Stock { Stock { start: 0, pages: $2 } }
pub fn tool() -> Tool { Tool { uses: $3 } }
END
  proving_step contracts lib --antt "Lib.antt=$work/specs.antt" &&
    proving_step theorem lib --contracts "$work/lib.contracts" --antt "Lib.antt=$work/proofs.antt"
}

prove_lost() {
  cat > "$work/lib.rt" << END
#[lang = "prelude"] pub mod prelude {}
#[lang = "launch"] pub trait Launch {}
impl Launch for u64 {}
#[repr(C)]
#[derive(Launch)]
pub struct Stock { start: u64, pages: u64, ghost usable: { $ranges } }
#[repr(C)]
#[derive(Launch)]
pub struct Shop { stock: Stock }
END
  proving_step contracts lib --antt "Lib.antt=$work/specs.antt" &&
    proving_step theorem lib --contracts "$work/lib.contracts"
}

step logic lib "${logic[@]}"
ranges='specs.one_range start pages'
prove "$ranges" 0 1
# The type around one that names memory has to say so too.
refused 'the type around it' prove_lost
refused 'expected type `List RattleLanguage.Bytes.Range`' prove '0 < pages' 0 1
refused 'asks for `2000 ≤ 1024`' prove "$ranges" 2000 1
refused 'asks for `0 < 0`' prove "$ranges" 0 0
