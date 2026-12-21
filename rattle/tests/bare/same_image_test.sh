#!/bin/bash
# SPDX-License-Identifier: Apache-2.0

set -euo pipefail

cmp tests/bare/hello/hello tests/bare/hello/hello.metal
