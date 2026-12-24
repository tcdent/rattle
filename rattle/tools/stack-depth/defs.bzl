# Copyright 2026 Anthropic PBC
# SPDX-License-Identifier: Apache-2.0

"""A test that a program's stack is bounded."""

load("//bazel:rules.bzl", "CrateInfo")

_LevelInfo = provider(doc = "How a program is built.", fields = {
    "is_all_baseline": "Whether all of its code is baseline code.",
    "kept_stack": "How many bytes of its `stack_size` its frames can't have.",
    "stack_size": "The one in its rule, or 0.",
})

# On x86_64-metal the runtime's reserve comes out of the stack's size, and so does `foreign_stack` if that is
# more. The start code may leave out 64 bytes besides, for its rounding and `main`'s return address. On Linux
# all that a program's frames can't have lies outside the size.
_RESERVE = 4112
_MOST_ROUNDED = 64

def _kept_stack(attributes):
    if getattr(attributes, "target", "") != "x86_64-metal":
        return 0
    return max(_RESERVE, int(getattr(attributes, "foreign_stack", None) or "0")) + _MOST_ROUNDED

def _level_impl(_target, ctx):
    # An unproved baseline build links the library's code at O3.
    attributes = ctx.rule.attr
    return [_LevelInfo(
        is_all_baseline = getattr(attributes, "baseline", False) and getattr(attributes, "proved", False),
        kept_stack = _kept_stack(attributes),
        stack_size = int(getattr(attributes, "stack_size", None) or "0"),
    )]

_level = aspect(implementation = _level_impl)

def _stack_test_impl(ctx):
    if not ctx.attr.program[_LevelInfo].is_all_baseline and not ctx.attr.as_baseline:
        fail("%s isn't proved with `baseline = True`, so its frames may be larger than those that this measures; set `as_baseline` to accept that" % ctx.attr.program.label)

    crate = ctx.attr.program[CrateInfo]
    mir, objects = crate.mir.to_list(), crate.unoptimized_objects.to_list()
    size = ctx.attr.stack_size or ctx.attr.program[_LevelInfo].stack_size
    if not size:
        fail("%s has no `stack_size` in its rule, so this test needs one" % ctx.attr.program.label)
    left = max(size - ctx.attr.program[_LevelInfo].kept_stack, 0)
    words = [ctx.executable._tool.short_path, ctx.attr.program.label.name, str(left)]
    words += [file.short_path for file in [ctx.file.recursion] + mir] + ["--"] + [file.short_path for file in objects]

    command = " ".join(words)
    if ctx.attr.error:
        command = "! %s 2> $TEST_TMPDIR/errors && grep -F 'error: %s' $TEST_TMPDIR/errors" % (command, ctx.attr.error)

    script = ctx.actions.declare_file(ctx.label.name + ".sh")
    ctx.actions.write(script, "#!/bin/sh\n%s\n" % command, is_executable = True)
    files = [ctx.executable._tool, ctx.file.recursion] + mir + objects
    return [DefaultInfo(executable = script, runfiles = ctx.runfiles(files))]

_stack_test = rule(
    implementation = _stack_test_impl,
    attrs = {
        "as_baseline": attr.bool(doc = "Whether to measure a program that is built otherwise as if it had only baseline code."),
        "error": attr.string(doc = "If set, the check has to fail with an error that starts with this text."),
        "program": attr.label(providers = [CrateInfo], aspects = [_level], mandatory = True),
        "recursion": attr.label(doc = "The list of its cycles.", allow_single_file = True, mandatory = True),
        "stack_size": attr.int(doc = "In bytes. Without it, the size in the program's own rule."),
        "_tool": attr.label(default = "//tools/stack-depth:stack_depth", executable = True, cfg = "target"),
    },
    test = True,
)

def stack_test(**kwargs):
    """Checks that the program has only the listed cycles of calls, and that its frames fit its stack."""
    _stack_test(**dict(kwargs, size = "medium"))
