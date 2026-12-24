#!/bin/bash
# SPDX-License-Identifier: Apache-2.0

# What the crate `launch` reads of the processor is what QEMU's monitor shows, or what QEMU is told that the processor
# is, and its check finds what isn't as docs/BARE.md asks. This needs KVM: QEMU's own processor has no x2APIC.
#
# Three things are left out. Interrupts are off in every program, few processors have CR4.FRED, and without XSAVE the
# start code faults before `main` could say so.

set -euo pipefail

if [ ! -r /dev/kvm ] || [ ! -w /dev/kvm ]; then
  echo "SKIPPED: this needs KVM, and /dev/kvm can't be used here"
  exit 0
fi

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

# boot NAME PROCESSOR [STATE]: STATE is for the loader, as boot.sh says.
boot() {
  PROCESSOR_STATE=${3:-} QEMU_PROCESSOR="-enable-kvm -cpu $2" tests/bare/boot.sh tests/bare/reads/reads 3 "$work/$1" > "$work/$1.output"
}

failed=0
# expect NAME WHAT EXPECTED FOUND
expect() {
  [ "$3" = "$4" ] || { echo "$1: $2 is '$4', and has to be '$3'" >&2; failed=1; }
}

says() {
  expect "$1" "the check" "$2" "$(tail -1 "$work/$1.output")"
}

read_as() {
  sed -n "s/^$2 //p" "$work/$1.output"
}

known=vendor=AuthenticAMD,family=25,model=33,stepping=5,model-id=ABCDEFGHIJKLMNOP
boot whole "host,$known" &
boot intel "host,vendor=GenuineIntel" &
boot lzcnt host,-abm &
boot bmi2 host,-bmi2 &
boot x2apic host,-x2apic &
boot fma host,-fma &
boot caches host "-DSET_CR0=0x40000000" &
boot breakpoint host "-DSET_DR7=1" &
boot virtual host "-DSET_EFER=0x1000" &
# `wait` alone forgets whether one failed, but then its output isn't there.
wait

for register in CR0 CR4 EFER DR7; do
  shown=$(tr -d '\r' < "$work/whole.monitor" | grep -oE "\b$register=[0-9a-f]+" | head -1 | sed 's/.*=//')
  expect whole "$register" "$(printf %016x "0x$shown")" "$(read_as whole $register)"
done
expect whole "bits 8 to 10 of the flags" 0 $((0x$(read_as whole RFL) >> 8 & 7))

# The vendor's name is in `ebx`, `edx` and `ecx`, and the first bytes are the lowest.
expect whole "the vendor" "68747541 444d4163 69746e65" "$(read_as whole 0 | cut -d ' ' -f 2-)"
expect intel "the vendor" "756e6547 6c65746e 49656e69" "$(read_as intel 0 | cut -d ' ' -f 2-)"
expect whole "the model" 00a20f15 "$(read_as whole 1 | cut -d ' ' -f 1)"
expect whole "the model in the other leaf" 00a20f15 "$(read_as whole 80000001 | cut -d ' ' -f 1)"
expect whole "the name" "44434241 48474645 4c4b4a49 504f4e4d" "$(read_as whole 80000002)"
expect whole "AVX's state" "00000100 00000240 00000000 00000000" "$(read_as whole d,2)"
expect whole "the state of x87, SSE and AVX" 7 $((0x$(read_as whole d | cut -d ' ' -f 1) & 7))
expect bmi2 "the bit of BMI2" 0 $((0x$(read_as bmi2 7 | cut -d ' ' -f 2) >> 8 & 1))
expect whole "the bit of BMI2" 1 $((0x$(read_as whole 7 | cut -d ' ' -f 2) >> 8 & 1))

says whole ready
says intel ready
for name in lzcnt bmi2 x2apic fma; do
  says $name "lacks a feature"
done
says caches "caches are off"
says breakpoint "may trap"
# A machine whose KVM offers no virtual machines within one can't set the bit.
if grep -qw svm /proc/cpuinfo; then
  says virtual "virtual machines are on"
fi
exit $failed
