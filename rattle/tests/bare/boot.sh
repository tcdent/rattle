#!/bin/bash
# SPDX-License-Identifier: Apache-2.0

# boot.sh IMAGE [SECONDS [FILE]]: boots a flat image under QEMU, and prints what it writes to the first serial
# port. FILE gets the block that says why the program ended, as a debugger would read it, and FILE.registers gets
# rax and rdx, and FILE.monitor all that QEMU's monitor says. With LAUNCH_SIZE set,
# the loader passes a value, and says that it has that size. LAUNCH_VALUE names a file with the value, whose own
# size it then says if LAUNCH_SIZE isn't set. With INTERRUPTED set, an interrupt arrives after each
# of the image's instructions, and this says on stderr how many did. With CALLED set, the loader's stack ends that
# many bytes lower, and this says on stderr what the program took as its stack's limit, and what is in the bytes
# from the multiple of 16 below that end up to it, which are zeros if nobody wrote there. BOOT_SECONDS is another way to give the time.
# QEMU_PROCESSOR has QEMU's options for the processor, which is `-cpu max` without it. PROCESSOR_STATE has bits that
# the loader sets in its registers, as -DSET_CR0=BITS, -DSET_DR7=BITS and -DSET_EFER=BITS.
#
# After that time it asks QEMU's monitor about the processor, and fails unless that has halted with interrupts
# off, as every image here does in the end. With -no-reboot QEMU exits when the machine resets, as a fault with
# no handler makes it do. Then the monitor answers nothing, and this fails too.

set -euo pipefail

here=$(cd "$(dirname "$0")" && pwd)
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

cp "$1" "$work/image.bin"
if [ -n "${LAUNCH_VALUE:-}" ]; then
  cp "$LAUNCH_VALUE" "$work/value.bin"
  LAUNCH_SIZE=${LAUNCH_SIZE:-$(stat -c %s "$LAUNCH_VALUE")}
fi
gcc -m32 -c ${PROCESSOR_STATE:-} ${INTERRUPTED:+-DINTERRUPTED} ${LAUNCH_SIZE:+"-DLAUNCH_SIZE=$LAUNCH_SIZE"} ${LAUNCH_VALUE:+-DLAUNCH_VALUE} ${CALLED:+"-DCALLED=$CALLED"} -I "$work" -Wa,-I,"$work" "$here/loader/stub.S" -o "$work/stub.o"
ld -m elf_i386 -Ttext=0x100000 -o "$work/stub.elf" "$work/stub.o"

# The loader puts the image at 2 MiB, and byte 32 of its first page has the block's offset.
ending=$((0x200000 + $(od -An -tu8 -j32 -N8 "$1")))

# `quit` can overtake the answers to what comes before it.
seconds=${2:-${BOOT_SECONDS:-3}}
end=$((0x400000 - ${CALLED:-0}))
{ sleep "$seconds"; echo 'info registers'; [ $((end % 16)) = 0 ] || echo "xp /$((end % 16))xb $((end / 16 * 16))"; echo "xp /1gx 0x$(nm "$work/stub.elf" | sed -n 's/ [bB] taken$//p')"; echo "pmemsave $ending 1040 \"$work/ending\""; sleep 0.5; echo quit; } |
  timeout "$((seconds + 20))" qemu-system-x86_64 -kernel "$work/stub.elf" ${QEMU_PROCESSOR:--cpu max} -m 64 -display none \
    -no-reboot -monitor stdio -serial "file:$work/serial" > "$work/monitor" 2> "$work/errors" || true
cat "$work/serial"
if [ -n "${INTERRUPTED:-}" ]; then
  taken=$(grep -aoE '^[0-9a-f]+: 0x[0-9a-f]+' "$work/monitor" | sed 's/.*: //' || true)
  echo "interrupts: $((${taken:-0}))" >&2
fi

if [ -n "${CALLED:-}" ]; then
  echo "limit: $((0x$(sed -n 's/.*R15=\([0-9a-f]*\).*/\1/p' "$work/monitor")))" >&2
  echo "above: $(grep -aE '^0*3ffff[0-9a-f]:' "$work/monitor" | sed 's/^[^:]*://' | tr -d '\r\n')" >&2
fi

# Bit 9 of the flags is whether interrupts are on.
flags=$(sed -n 's/.*RFL=\([0-9a-f]*\).*/\1/p' "$work/monitor")
if ! grep -q 'HLT=1' "$work/monitor" || (( 0x${flags:-200} & 0x200 )); then
  cat "$work/errors" "$work/monitor" >&2
  echo "error: the machine reset or QEMU failed, or the processor hasn't halted with interrupts off" >&2
  exit 1
fi
if [ -n "${3:-}" ]; then
  cp "$work/ending" "$3"
  sed -n 's/.*RAX=\([0-9a-f]*\).*RDX=\([0-9a-f]*\).*/\1 \2/p' "$work/monitor" > "$3.registers"
  cp "$work/monitor" "$3.monitor"
fi
