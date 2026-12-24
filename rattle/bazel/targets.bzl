# SPDX-License-Identifier: Apache-2.0

"""What the build rules have to know of each target. The compiler's own description is compiler/targets."""

# The logic that a verdict is checked with, which adds the proofs about the target's platform to ours.
PLATFORM_LOGIC = {
    "x86_64-linux": Label("//bazel:checked_linux_logic"),
    "x86_64-metal": Label("//bazel:checked_metal_logic"),
}

# With nothing under the program. No theorem covers its image, so its verdict is conditional.
UNCOVERED_TARGETS = ["x86_64-metal"]

DEFAULT_TARGET = "x86_64-linux"

# The library's crates whose source lists one target alone. What depends on one can't be for another either.
OWN_CRATES = {
    "x86_64-metal": ["bare", "launch", "metal"],
}

TARGET_ATTRIBUTES = {
    "target": attr.string(doc = "What the program runs on, if not Linux. The crate has to list it in `#![targets(..)]`. A library that depends on a crate for one target alone, such as `metal`, needs no line for it.", values = [""] + PLATFORM_LOGIC.keys()),
}
