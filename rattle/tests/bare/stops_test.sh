#!/bin/bash
# SPDX-License-Identifier: Apache-2.0

# Whether `stop_others` takes the other processors out of the loop that firmware parks them in. That needs an x2APIC,
# which QEMU's own processor lacks, so this runs only with KVM and is skipped without it. It needs OVMF too. The
# image starts its own processor's timer before that, which has to be masked afterwards.

set -euo pipefail

if [ ! -r /dev/kvm ] || [ ! -w /dev/kvm ]; then
  echo "SKIPPED: this needs KVM, and /dev/kvm can't be used here"
  exit 0
fi

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
mkdir -p "$work/disk/EFI/BOOT"
cp tests/bare/stops/stops "$work/disk/EFI/BOOT/BOOTX64.EFI"

# Firmware takes a few seconds to start the image, and on a busy machine more than thirty.
answered() {
  for _ in $(seq 180); do
    ! grep -aq 'stop_others answers [0-9].*$' "$1" 2> /dev/null || return 0
    sleep 1
  done
}

# check NAME ANSWER STATE TIMER QEMU-OPTIONS..: STATE is what each other processor's `CR0` has to be at the end, and
# TIMER what the first one's entry for its timer has to be.
check() {
  local name=$1 answer=$2 state=$3 timer=$4 out=$work/$1 found
  shift 4
  { answered "$out.serial"; sleep 2; echo 'info registers -a'; echo 'info lapic 0'; sleep 1; echo quit; } |
    timeout 200 qemu-system-x86_64 -bios "${OVMF_CODE:-/usr/share/ovmf/OVMF.fd}" -enable-kvm -smp 4 -m 512 -display none \
      -no-reboot -net none -drive "format=raw,file=fat:rw:$work/disk" -serial "file:$out.serial" -monitor stdio "$@" \
      > "$out.monitor" 2> "$out.errors" || true
  # After the first, which made the call. A processor that was reset is at 0xfff0.
  states=$(tr -d '\r' < "$out.monitor" | sed -n '/^CPU#1/,$p' | grep -oE '^CR0=[0-9a-f]+' | sort | uniq -c | tr -s ' ')
  if ! grep -aq "stop_others answers $answer" "$out.serial" || [ "$states" != " 3 CR0=$state" ]; then
    echo "$name: $(tr -d '\r' < "$out.serial" | grep -a 'stop_others' || echo no answer), and the others have$states" >&2
    cat "$out.errors" >&2
    exit 1
  fi
  found=$(tr -d '\r' < "$out.monitor" | sed -n 's/^LVTT[[:space:]]*\(0x[0-9a-f]*\).*/\1/p')
  if [ "$found" != "$timer" ]; then
    echo "$name: the timer's entry is ${found:-unknown}, and has to be $timer" >&2
    exit 1
  fi
}

# Firmware parks them in MWAIT only if the processor offers it, and in HLT otherwise. An INIT leaves 0x10 in CR0.
check mwait 1 00000010 0x00030040 -cpu host -overcommit cpu-pm=on
check hlt 1 00000010 0x00030040 -cpu host
# Without an x2APIC it can't send. They stay in firmware's loop, and the timer runs on.
check none 0 00010033 0x00020040 -cpu host,-x2apic
