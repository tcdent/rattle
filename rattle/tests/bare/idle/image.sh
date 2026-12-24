#!/bin/bash
# SPDX-License-Identifier: Apache-2.0

# image.sh FILE..: the group `executable` of a proved program is its image, and nothing beside it.
[ $# = 1 ] && [ "$(head -c 2 "$1")" = MZ ]
