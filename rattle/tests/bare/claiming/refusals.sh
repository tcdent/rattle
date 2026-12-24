#!/bin/bash
# SPDX-License-Identifier: Apache-2.0

# refusals.sh SCRIPT SOURCE: what makes the verdict of this kernel worth something. Each edit breaks a rule for claimed
# memory, and is refused where it does.
set -eu
script=$1 source=$2
export RATTLE_DEV_STATE=$TEST_TMPDIR/state

# The script reads its source from the runfiles, so edit a copy of those.
cp -r "$TEST_SRCDIR" "$TEST_TMPDIR/runfiles"
cd "$TEST_TMPDIR/runfiles/$TEST_WORKSPACE"
original=$(cat "$source")

run_with() {
  rm -f "$source"
  sed "$1" <<< "$original" > "$source"
  "./$script" > "$TEST_TMPDIR/log" 2>&1
}

# refuses WHAT EDIT MESSAGE
refuses() {
  if run_with "$2" || ! grep -qF -- "$3" "$TEST_TMPDIR/log"; then
    cat "$TEST_TMPDIR/log"
    echo "not refused with '$3': $1"
    exit 1
  fi
  [ "$(cat "$source")" != "$original" ] || { echo "this edit changes nothing: $1"; exit 1; }
}

run_with '' || { cat "$TEST_TMPDIR/log"; echo 'refused: the kernel as it is'; exit 1; }
refuses 'a page past the end of what the loader names' \
  's/board.start() as usize;/board.start() as usize + PAGE;/' \
  'goal claim-page-requires'
refuses 'a page that is claimed already' \
  '/^    let page = account.claim/a let more = account.claim(address, PAGE); account.release(more, address, PAGE);' \
  'goal claim-more-requires'
refuses 'a read of a byte that is unset' \
  "s/\[5\].put(b'!');/[4].put(b'!');/" \
  'goal get-byte-requires'
refuses 'a page that is never given back' \
  '0,/^    account.release(page/{/^    account.release(page/d}' \
  "a value that can't be dropped is lost here"
