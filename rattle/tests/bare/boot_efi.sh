#!/bin/bash
# SPDX-License-Identifier: Apache-2.0

# boot_efi.sh APPLICATION [SECONDS]: starts an application for UEFI under QEMU with OVMF, and prints what
# firmware's console shows of it. OVMF_CODE names the firmware, if it isn't where Debian puts it.
#
# As in boot.sh, this waits for the time to pass, and fails if the machine reset first.

set -euo pipefail

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

mkdir -p "$work/disk/EFI/BOOT"
cp "$1" "$work/disk/EFI/BOOT/BOOTX64.EFI"

status=0
timeout "${2:-20}" qemu-system-x86_64 -bios "${OVMF_CODE:-/usr/share/ovmf/OVMF.fd}" -cpu max -m 256 -display none \
  -no-reboot -net none -drive "format=raw,file=fat:rw:$work/disk" -serial stdio > "$work/console" 2> "$work/errors" || status=$?

# Firmware draws its own screens with escape sequences, and ends lines as a terminal wants.
sed 's/\x1b\[[0-9;=?]*[a-zA-Z]//g; s/\r//g' "$work/console" | grep -a -A 1000 -m 1 '^hello' || true
if [ $status != 124 ]; then
  cat "$work/errors" >&2
  echo "error: the machine reset or QEMU failed, with status $status" >&2
  exit 1
fi
