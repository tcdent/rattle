#!/bin/bash
# SPDX-License-Identifier: Apache-2.0

# A platform is a file of its own and its rows in the lists of targets, and nothing else in the compiler knows of it:
# add_toy.py adds one to a copy, and a program over that copy finds it. names.sh shows that no other code could ask.
set -euo pipefail

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
while read -r path; do install -D -m 644 "$path" "$work/$path"; done < {paths}
install -D -m 644 compiler/resolve/specs/Formats/CollectOptionsBuildTarget.antt -t "$work/compiler/resolve/specs/Formats"
python3 tests/platforms/add_toy.py "$work"

cat > "$work/app.rt" << END
use resolve::BuildTarget;

fn main() -> u8 {
    let Some(target) = BuildTarget::named("x86_64-toy") else {
        return 1;
    };
    let platform = targets::platform_of(target);
    if platform.name.name() != "x86_64-toy" || platform.sizes.stack != 131072 {
        return 2;
    }
    if !BuildTarget::has_as_own("toy") || platform.format_with(targets::File::Pe).is_some() {
        return 3;
    }
    7
}
END

crates=$PWD/{crates}
rattle=$(realpath -s {rattle})
cd "$work"
"$rattle" build --unproved --baseline --crate-name app --output app --library-crates core,os,access,heap,global,alloc,std \
  $(cat "$crates") app=app.rt,core,std,resolve,targets
status=0
./app || status=$?
[ $status = 7 ] || { echo "the program found $status"; exit 1; }
