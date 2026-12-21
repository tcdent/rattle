#!/bin/bash
# SPDX-License-Identifier: Apache-2.0

# below_rsp.sh IMAGE: prints how many instructions of a flat image address memory below `rsp`.
#
# An interrupt that arrives on the program's stack overwrites what lies there. A `lea` only computes
# an address, so it doesn't count. The image has no list of its code, so this reads its data as
# instructions too, and a count that isn't zero may come from a static.

set -euo pipefail

objdump -D -b binary -mi386:x86-64 "$1" | grep -E -- '-0x[0-9a-f]+\(%rsp' | grep -vc -E '\slea\s' || true
