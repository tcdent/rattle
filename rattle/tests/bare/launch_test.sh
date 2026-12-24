#!/bin/bash
# SPDX-License-Identifier: Apache-2.0

# Whether `launch` starts a kernel on page tables of its own, under real firmware. It stops the other processors first,
# so this needs KVM and OVMF, as stops_test.sh does, and is skipped without KVM.
#
# The kernel ends with 9 if it sees, at an address that only its tables lead to memory, what the boot program put there.
# The second boot program leaves the end of `launch` out of the tables. Then the processor faults with no handler that
# it can reach, and resets.

set -euo pipefail

if [ ! -r /dev/kvm ] || [ ! -w /dev/kvm ]; then
  echo "SKIPPED: this needs KVM, and /dev/kvm can't be used here"
  exit 0
fi

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

# Until this line is on the serial port, or QEMU has ended. Firmware takes a few seconds, and more on a busy machine.
wait_for() {
  for _ in $(seq 180); do
    ! grep -aq "$1" "$2" 2> /dev/null || return 0
    sleep 1
  done
}

# run NAME LINE: boots the image, and leaves what it wrote, and what the monitor says of the first processor.
run() {
  local out=$work/$1
  mkdir -p "$out/EFI/BOOT"
  cp "tests/bare/launched/$1/$1" "$out/EFI/BOOT/BOOTX64.EFI"
  { wait_for "$2" "$out.serial"; sleep 2; echo 'info status'; echo 'info registers'; sleep 1; echo quit; } |
    timeout 200 qemu-system-x86_64 -bios "${OVMF_CODE:-/usr/share/ovmf/OVMF.fd}" -enable-kvm -cpu host -smp 4 -m 512 \
      -display none -no-reboot -no-shutdown -net none -drive "format=raw,file=fat:rw:$out" -serial "file:$out.serial" -monitor stdio \
      > "$out.monitor" 2> "$out.errors" || true
}

fail() {
  echo "$1" >&2
  cat "$work"/*.serial "$work"/*.monitor "$work"/*.errors | tr -d '\r' | tail -60 >&2
  exit 1
}

# register NAME: what it holds in the end, after the kernel.
register() {
  tr -d '\r' < "$work/whole.monitor" | grep -oE "(^| )$1=[0-9a-f]+" | head -1 | sed 's/.*=//'
}

run whole '^the kernel runs' &
run partial '^root ' &
wait

root=$(tr -d '\r' < "$work/whole.serial" | sed -n 's/^.*root \([0-9a-f]\{16\}\)$/\1/p')
grep -aq '^the kernel runs' "$work/whole.serial" || fail "the kernel didn't run"
[ $((0x$(register RAX))) = 0 ] && [ $((0x$(register RDX))) = 9 ] || fail "the kernel ended with $(register RAX) and $(register RDX)"
[ -n "$root" ] && [ $((0x$(register CR3))) = $((0x$root)) ] || fail "CR3 is $(register CR3), and the root is $root"
grep -q 'HLT=1' "$work/whole.monitor" || fail "the processor hasn't halted"

# With -no-shutdown QEMU stops where the machine would reset, and says so.
grep -aq '^.*root ' "$work/partial.serial" || fail "the second boot program didn't come to its launch"
! grep -aq 'the kernel runs' "$work/partial.serial" || fail "a kernel ran whose tables leave out the end of launch"
grep -q 'VM status: paused (shutdown)' "$work/partial.monitor" || fail "the machine didn't reset, with tables that leave out the end of launch"
