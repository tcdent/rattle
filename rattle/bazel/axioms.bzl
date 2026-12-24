# SPDX-License-Identifier: Apache-2.0

"""A test that a program's verdict assumes what somebody has read, and nothing else."""

def _axioms_test_impl(ctx):
    listed = [file for file in ctx.files.program if file.basename.endswith(".verdict.axioms")]
    if not listed:
        fail("%s writes no list of axioms, so there is nothing to review" % ctx.attr.program.label)
    paths = [ctx.file._script.short_path, ctx.file.reviewed.short_path, listed[0].short_path, ctx.file.reviewed.path, listed[0].path]
    script = ctx.actions.declare_file(ctx.label.name + ".sh")
    ctx.actions.write(script, "#!/bin/sh\nexec " + " ".join(["'%s'" % path for path in paths]) + "\n", is_executable = True)
    return [DefaultInfo(executable = script, runfiles = ctx.runfiles([ctx.file._script, ctx.file.reviewed, listed[0]]))]

axioms_test = rule(
    doc = """Compares each axiom of a program's verdict with a copy that is checked in: its name, its contract and what is said of its types.

    What the list says around them can change with the compiler, and isn't compared. To accept a change, copy the new list over the old one, as the test says.""",
    implementation = _axioms_test_impl,
    attrs = {
        "program": attr.label(doc = "A proved `rattle_binary` that writes NAME.verdict.axioms.", mandatory = True),
        "reviewed": attr.label(doc = "The list as somebody has read it.", allow_single_file = True, mandatory = True),
        "_script": attr.label(default = "//bazel:compare_axioms.sh", allow_single_file = True),
    },
    test = True,
)
