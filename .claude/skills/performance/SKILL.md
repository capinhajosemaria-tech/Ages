---
name: performance
description: Find and fix what makes STRATA slow. Use for low FPS, stutter, a first-use hitch, a failing test_perf, or before adding something heavy that is drawn or simulated often.
---
Method from `performance-optimization` in awesome-gamedev-agent-skills (Apache-2.0, see `../SOURCES.md`), with STRATA's own tools.

**Budget:** ~30 fps on José's PC with 150–200 soldiers: about 8 ms of rules + 12 ms of drawing per frame.

1. **Turn the complaint into a number and a scene** that can be repeated: map, second, quality, hour.
2. **Measure before touching anything**, with nothing else running, three times. A gain smaller than the spread between runs is noise.

| Question | Tool |
|---|---|
| Which part of a step of the rules is slow? | `tools/sim_profile.gd -- <scenario index or load> [from s] [seconds]` |
| What does each part of a frame cost, without the drawing? | `tools/scene_profile.gd -- [scenario] [from s] [to s]` |
| Draw calls, triangles and video memory at each quality? | `tools/quality_shot.gd -- <folder> <village or battle> [hour] [frames]` |
| Is it still inside the budget? | `ONLY=test_perf sh tools/check_godot.sh` |

3. **Rules or drawing?** They are fixed differently, and work on the side that is not the limit changes nothing. The cloud has no graphics card: its frame times only compare before and after. Real FPS comes from José's PC (FPS is shown on screen; ask also for the quality).
4. **Fix the largest cost only**, in this order: do it less often or spread over frames; look only at those near (grid); remember the answer until something changes (as `layout` does for roads); then make the line itself faster.
   - Drawing: `MultiMesh` for the many, shared materials, a far model, fewer large see-through layers, fewer lights. New detail gets a number in `data/common/graphics.json`.
   - GDScript: no new Array or Dictionary per man per step; typed variables; no strings built every frame.
5. **Measure the same thing again** and keep the change only if the number moved. Rules must play the same: `tools/sim_hash.gd` before and after gives the same fingerprint, unless the change is meant to alter play.
6. **A hitch the first time only** is a shader or a resource being prepared: load it behind the loading screen.

Report: scene, machine, before → after in ms, what was not measured. Never give José a cloud FPS as if it were his.
