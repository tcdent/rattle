#!/bin/bash
# SPDX-License-Identifier: Apache-2.0

# reads_test.sh READS_IMAGE: each routine that reads the processor's state answers what is known in another way. For
# the control registers, EFER and DR7 that is what QEMU's monitor shows in the end, for `cpuid` a name that QEMU is told
# to give the processor, and for the flags what the image has just set.

set -euo pipefail

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
"$1" "$work/image"

# Sixteen bytes for each of three leaves, in `eax`, `ebx`, `ecx` and `edx`, and the last one is a zero. No two parts
# are alike.
name=0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijk

fail() {
  echo "$1" >&2
  exit 1
}

# numbers OFFSET COUNT: that many numbers of eight bytes of the output, each on a line.
numbers() {
  od -An -v -tx8 -w8 -j"$1" -N$((8 * $2)) "$work/output" | tr -d ' '
}

# monitor NAME: a register, as a number of 16 digits.
monitor() {
  printf '%016x\n' "0x$(tr -d '\r' < "$work/ending.monitor" | grep -oE "\b$1=[0-9a-f]+" | head -1 | sed 's/.*=//')"
}

check() {
  local text=
  QEMU_PROCESSOR="$*" tests/bare/boot.sh "$work/image" 3 "$work/ending" > "$work/output"
  [ "$(stat -c %s "$work/output")" = $((8 * 22)) ] || fail "$*: it sent $(stat -c %s "$work/output") bytes"

  # Each half of a leaf, and `rbx` after it.
  [ "$(numbers 0 16 | sed -n 'n;p' | sort -u)" = 000000005a3c7e12 ] || fail "$*: cpuid changed rbx"
  for half in 0 1 2 3 4 5; do
    text+=$(tail -c +$((16 * half + 1)) "$work/output" | head -c 8 | tr -d '\0')
  done
  [ "$text" = "$name" ] || fail "$*: cpuid gives the name '$text'"
  # The state of AVX takes 256 bytes, from byte 576 on, in every processor that has it.
  [ "$(numbers 96 1) $(numbers 112 1)" = "0000024000000100 0000000000000000" ] || fail "$*: the leaf 0xd, 2 is $(numbers 96 3)"

  [ "$(numbers 128 4)" = "$(for it in CR0 CR4 EFER DR7; do monitor $it; done)" ] ||
    fail "$*: CR0, CR4, EFER and DR7 are read as $(numbers 128 4), and are $(for it in CR0 CR4 EFER DR7; do monitor $it; done)"
  [ "$(monitor DR7)" = 0000000000000700 ] || fail "$*: DR7 isn't what the image set"
  [ "$(numbers 160 2)" = "$(printf '%016x\n' 0x647 0x402)" ] || fail "$*: the flags are read as $(numbers 160 2)"
}

check -cpu "max,model-id=$name"
if [ -r /dev/kvm ] && [ -w /dev/kvm ]; then
  check -enable-kvm -cpu "host,model-id=$name"
else
  echo "SKIPPED the machine's own processor: /dev/kvm can't be used here"
fi
