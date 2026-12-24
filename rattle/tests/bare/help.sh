#!/bin/bash
# SPDX-License-Identifier: Apache-2.0

# `--help` lists each target with what its own description says.
set -euo pipefail

help=$("$RATTLE" --help 2>&1 || true)
grep -q '^  --target NAME ' <<< "$help"
grep -q '^ *x86_64-linux (the default), a process' <<< "$help"
grep -q '^ *x86_64-metal, the processor itself' <<< "$help"
grep -q '^  --format NAME ' <<< "$help"
