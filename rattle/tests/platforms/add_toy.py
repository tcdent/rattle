#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""add_toy.py RATTLE: adds the toy platform to a copy of this folder. These are all the edits that a new platform
needs in the compiler: a file of its own, its line in targets, and its rows in the one list of targets."""

import pathlib
import shutil
import sys

root = pathlib.Path(sys.argv[1])


def add(path, *edits):
    text = (root / path).read_text()
    for old, new in edits:
        if text.count(old) != 1:
            sys.exit(f"{path}: expected one `{old}`, and found {text.count(old)}")
        text = text.replace(old, new)
    (root / path).write_text(text)


shutil.copy(pathlib.Path(__file__).parent / "toy.rt", root / "compiler/targets/src/toy.rt")
add(
    "compiler/targets/src/lib.rt",
    ("mod metal;\n", "mod metal;\nmod toy;\n"),
    ("BuildTarget::X64Metal => metal::described(),\n", "BuildTarget::X64Metal => metal::described(),\n        BuildTarget::X64Toy => toy::described(),\n"),
)
row = "            BuildTarget::X64Metal => "
add(
    "compiler/resolve/src/collect/options.rt",
    ("    X64Metal,\n}", "    X64Metal,\n    X64Toy,\n}"),
    ("ALL: [BuildTarget; 2] = [BuildTarget::X64Linux, BuildTarget::X64Metal]", "ALL: [BuildTarget; 3] = [BuildTarget::X64Linux, BuildTarget::X64Metal, BuildTarget::X64Toy]"),
    ('"x86_64-metal" => Some(BuildTarget::X64Metal),\n', '"x86_64-metal" => Some(BuildTarget::X64Metal),\n            "x86_64-toy" => Some(BuildTarget::X64Toy),\n'),
    (row + '"x86_64-metal",\n', row + '"x86_64-metal",\n            BuildTarget::X64Toy => "x86_64-toy",\n'),
    (row + '&["launch", "metal"],\n', row + '&["launch", "metal"],\n            BuildTarget::X64Toy => &["toy"],\n'),
    (row + "1u8.encode(out),\n", row + "1u8.encode(out),\n            BuildTarget::X64Toy => 2u8.encode(out),\n"),
    ("1 => Ok(BuildTarget::X64Metal),\n", "1 => Ok(BuildTarget::X64Metal),\n            2 => Ok(BuildTarget::X64Toy),\n"),
)
add(
    "compiler/resolve/specs/Formats/CollectOptionsBuildTarget.antt",
    ("return BuildTarget.X64Metal ]", "return BuildTarget.X64Metal, return BuildTarget.X64Toy ]"),
)
