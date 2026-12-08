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

"$GODOT" --headless --path game -s res://tests/run_tests.gd >"$LOG" 2>&1
rc=$?
grep -E '^(PASS|FAIL)' "$LOG"
if [ $rc -ne 0 ] || ! grep -q '^TESTS OK' "$LOG" || grep -qE "$ERR" "$LOG"; then
  echo "FAIL tests (exit code $rc):"; grep -E -A2 "$ERR|^TESTS FAILED" "$LOG" | head -20; fail=1
fi
rm -f "$LOG"

if [ $fail = 0 ]; then echo "ALL PASS"; else echo "SOME CHECKS FAILED"; exit 1; fi
