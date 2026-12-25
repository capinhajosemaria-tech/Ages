---
name: bug-hunting
description: Find the real cause of a bug in STRATA before changing code. Use for any bug José reports, a failing test, men stuck or miscounted, or a fix that did not hold.
---
Method from `systematic-debugging` in obra/superpowers (MIT, see `../SOURCES.md`), shortened, with STRATA's own tools.

**No fix before the cause is known.** A change that hides the symptom comes back later in another place.

1. **See it happen.** Read the whole error, not only its first line. Then make it repeatable:
   - rules: a small test in `game/tests/` with a fixed setup;
   - battle: `tools/bug_hunt.gd -- <first> <count> [map|all] [log]`, where a battle's number always plays the same;
   - a look: the photo tools, or `tools/battle_film.gd` frame by frame;
   - only in the .exe: remember that `DirAccess` finds nothing there, tests are not exported, and headless hides animation and drawing.
   If José's words can be read in two ways, ask him one question (which map, what he had clicked) instead of guessing.
2. **What changed?** `git log -p` on the files; the last version where it was right.
3. **Follow the wrong value back** to the first place it is wrong. The battle and the village are layers that only know the ones before them: find which layer makes it, not which one shows it.
4. **Compare with something similar that works** (another map, troop or sheet) and list the differences.
5. **One idea at a time.** Say it ("X, because Y"), try the smallest thing that would prove it wrong, and undo what did not help.
6. **Fix the cause once.** First the regression test, seen failing; then the fix; then the test passing. Every bug gets one (rule of the audit).
7. **After three fixes that failed, stop.** The design of that part is probably wrong: write down what is known and tell José before going on.

Before saying it is fixed: that test, `sim_hash.gd` if play should not have changed, ~100 battles of `bug_hunt.gd` after movement, orders or AI, and the full check. Say what was run and what was not.
