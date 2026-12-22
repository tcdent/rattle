#!/bin/bash
# SPDX-License-Identifier: Apache-2.0

set -euo pipefail

found=$(tests/bare/boot_pe.sh tests/bare/entered/entered)
if [ "$found" != "hello, two words" ]; then
  echo "the image wrote: $found" >&2
  exit 1
fi
