#!/bin/bash
# SPDX-License-Identifier: Apache-2.0

# boot.sh IMAGE [SECONDS]: boots a flat image under QEMU, and prints what it writes to the first serial port.
#
# QEMU has no way to say that the processor halted, so this waits for the time to pass. With -no-reboot QEMU
# exits when the machine resets, as a fault with no handler makes it do, and then this fails.

set -euo pipefail

here=$(cd "$(dirname "$0")" && pwd)
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

cp "$1" "$work/image.bin"
gcc -m32 -c -I "$work" -Wa,-I,"$work" "$here/loader/stub.S" -o "$work/stub.o"
ld -m elf_i386 -Ttext=0x100000 -o "$work/stub.elf" "$work/stub.o"

status=0
timeout "${2:-3}" qemu-system-x86_64 -kernel "$work/stub.elf" -cpu max -m 64 -display none -no-reboot \
  -serial stdio 2> "$work/errors" || status=$?
if [ $status != 124 ]; then
  cat "$work/errors" >&2
  echo "error: the machine reset or QEMU failed, with status $status" >&2
  exit 1
fi
