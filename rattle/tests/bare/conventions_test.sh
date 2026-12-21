#!/bin/bash
# SPDX-License-Identifier: Apache-2.0

set -euo pipefail

expected="hello: ok
hello: ok
hello: ok
hello: ok"

found=$(tests/bare/boot_efi.sh tests/bare/conventions/conventions)
if [ "$found" != "$expected" ]; then
  echo "the application wrote:" >&2
  echo "$found" >&2
  exit 1
fi
