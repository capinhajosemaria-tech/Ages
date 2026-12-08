---
name: godot-test
description: Run the Ages headless checks (import + tests) and get a short PASS/FAIL summary. Use after any change to game/ and before a release.
---
1. Hand the run to the `tester` agent: "Run sh tools/check_godot.sh and report."
2. If it reports failures, read only the files and lines it names, fix, and ask it to run again.
3. Writing a new test: add `game/tests/test_<topic>.gd` that `extends TestCase`, with methods named `test_*` using `check(cond, msg)` and `check_eq(actual, expected, msg)`. The runner picks them up automatically.
4. Tests cover `sim/` and `data/`. Visual checks are screenshots on José's PC, not tests.
