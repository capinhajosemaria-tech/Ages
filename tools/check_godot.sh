#!/bin/sh
# Ages quick check.
# Imports the project in game/, fails on script or parse errors, runs the headless tests.
# Usage (from the repo root):  sh tools/check_godot.sh      (GODOT=/path/to/godot to choose the binary)
cd "$(dirname "$0")/.." || exit 1
if [ -z "$GODOT" ]; then
  GODOT=$(command -v godot || command -v godot4 || ls $HOME/godot-dl/Godot_v*_linux.x86_64 2>/dev/null | head -1)
fi
if [ -z "$GODOT" ] || [ ! -x "$GODOT" ]; then
  echo "FAIL no Godot binary found (set GODOT=...)"; echo "SOME CHECKS FAILED"; exit 1
fi
LOG=$(mktemp)
ERR='SCRIPT ERROR|Parse Error|Compile Error|^ERROR:'
fail=0

"$GODOT" --headless --path game --import >"$LOG" 2>&1
if grep -qE "$ERR" "$LOG"; then
  echo "FAIL import:"; grep -E -A2 "$ERR" "$LOG" | head -20; fail=1
else
  echo "PASS import (no script or parse errors)"
fi

# The tests run in parts side by side (PARTS=1 for one after the other; ONLY=text for some of them).
PARTS=${PARTS:-4}
[ -n "$ONLY" ] && PARTS=1
run_parts() {
i=1
pids=""
while [ $i -le $PARTS ]; do
  if [ -n "$ONLY" ]; then arg="only=$ONLY"; else arg="shard=$i/$PARTS"; fi
  "$GODOT" --headless --path game -s res://tests/run_tests.gd -- "$arg" >"$LOG.$i" 2>&1 &
  pids="$pids $!"
  i=$((i + 1))
done
i=1
for pid in $pids; do
  wait "$pid"; rc=$?
  grep -E '^(PASS|FAIL|INFO)' "$LOG.$i"
  if [ $rc -ne 0 ] || ! grep -q '^TESTS OK' "$LOG.$i" || grep -qE "$ERR" "$LOG.$i"; then
    echo "FAIL tests, part $i (exit code $rc):"; grep -E -A2 "$ERR|^TESTS FAILED" "$LOG.$i" | head -20; fail=1
  fi
  rm -f "$LOG.$i"
  i=$((i + 1))
done
}
run_parts
# The speed budget last, alone, so the parts above don't slow it down.
if [ -z "$ONLY" ]; then PARTS=1; ONLY=test_perf; run_parts; fi
rm -f "$LOG"

if [ $fail = 0 ]; then echo "ALL PASS"; else echo "SOME CHECKS FAILED"; exit 1; fi
