#!/bin/sh
# Ages quick check.
# Imports the project in game/, fails on script or parse errors, runs the headless tests, then opens every
# screen of the game (tests/run_screens.gd). About five minutes. ONLY=text: some tests; ONLY=screens: only the screens.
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

# The very first import of a fresh copy complains about pictures it has not made yet: that one doesn't count.
[ -d game/.godot/imported ] || "$GODOT" --headless --path game --import >/dev/null 2>&1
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
run_screens() {
  # Saves and settings go to a folder of their own, never to the player's.
  HOMES=$(mktemp -d)
  pids=""; i=0
  for part in "menus" "battles 1/2" "battles 2/2" "village"; do
    i=$((i + 1)); mkdir -p "$HOMES/strata-test$i"
    XDG_DATA_HOME="$HOMES/strata-test$i" "$GODOT" --headless --path game -s res://tests/run_screens.gd -- $part >"$LOG.s$i" 2>&1 &
    pids="$pids $!"
  done
  i=0
  for pid in $pids; do
    i=$((i + 1)); wait "$pid"; rc=$?
    grep -E '^(PASS|FAIL)' "$LOG.s$i"
    if [ $rc -ne 0 ] || ! grep -q '^TESTS OK' "$LOG.s$i" || grep -qE "$ERR" "$LOG.s$i"; then
      echo "FAIL screens, part $i (exit code $rc):"; grep -E -A2 "$ERR|^TESTS FAILED" "$LOG.s$i" | head -20; fail=1
    fi
    rm -f "$LOG.s$i"
  done
  rm -rf "$HOMES"
}
[ "$ONLY" = "screens" ] || run_parts
if [ -z "$ONLY" ] || [ "$ONLY" = "screens" ]; then run_screens; fi
# The speed budget last, alone, so the parts above don't slow it down.
if [ -z "$ONLY" ]; then PARTS=1; ONLY=test_perf; run_parts; fi
rm -f "$LOG"

if [ $fail = 0 ]; then echo "ALL PASS"; else echo "SOME CHECKS FAILED"; exit 1; fi
