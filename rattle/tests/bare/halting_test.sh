#!/bin/bash
# SPDX-License-Identifier: Apache-2.0

# A panic and a stack overflow each stop the program where they happen, and leave why in the image. A program
# whose `main` returns leaves its status. boot.sh checks that the processor halts there.

set -euo pipefail

block=$(mktemp)
trap 'rm -f "$block" "$block.registers"' EXIT

# check [FOLDER/]PROGRAM OUTPUT REASON MESSAGE [STATUS]: rax has the reason too, and rdx the status of a program that ended well.
check() {
  local output reason length message rax rdx
  output=$(tests/bare/boot.sh "tests/bare/${1%/*}/${1#*/}" 3 "$block")
  length=$(od -An -tu8 -N8 "$block" | tr -d ' ')
  # `tail` reads all that `head` writes, so neither fails.
  message=$(head -c "$((8 + length))" "$block" | tail -c +9)
  reason=$(od -An -tu4 -j1032 -N4 "$block" | tr -d ' ')
  if [ "$output" != "$2" ] || [ "$reason" != "$3" ] || [ "$message" != "$4" ]; then
    echo "$1 wrote '$output', and left the reason $reason and the message '$message'" >&2
    exit 1
  fi
  read -r rax rdx < "$block.registers"
  if [ $((0x$rax)) != "$3" ] || [ $((0x$rdx)) != "${5:-$((0x$rdx))}" ]; then
    echo "$1 ended with $rax in rax and $rdx in rdx" >&2
    exit 1
  fi
}

check panics a 1 "panicked: the loader's word wasn't zero"
check overflows a 2 ""
check returns a 0 "" 1
check total ! 0 "" 3
# A routine that only an import's adapter calls is there too.
check foreign "" 0 "" 7
# `halt` leaves its status where a return from `main` does.
check halts ! 0 "" 5
check clock ! 0 "" 6
# One has a panic that it never reaches, and the other panics.
check unreached 7 0 "" 8
check refuses ! 1 "panicked: there is nothing to start"
check total/total.default ! 0 "" 3

# The program takes no more below its loader's stack pointer than its size of stack, wherever that pointer is. It
# aligns the stack before it writes there, so the few bytes above the aligned one stay as they were.
enter() {
  CALLED=$1 tests/bare/boot.sh tests/bare/returns/returns 2>&1 > /dev/null
}

aligned=$(enter 0 | sed -n 's/^limit: //p')
for lower in 8 3; do
  said=$(enter $lower)
  called=$(sed -n 's/^limit: //p' <<< "$said") above=$(sed -n 's/^above: //p' <<< "$said")
  if [ -z "$called" ] || [ "$called" -lt "$((aligned - lower))" ]; then
    echo "a stack that ends $lower bytes lower has the limit ${called:-unknown}, and an aligned one has $aligned" >&2
    exit 1
  fi
  if [ -z "$above" ] || [ -n "$(tr -d ' ' <<< "${above//0x00/}")" ]; then
    echo "a stack that ends $lower bytes lower was written before it was aligned: ${above:-unknown}" >&2
    exit 1
  fi
done
