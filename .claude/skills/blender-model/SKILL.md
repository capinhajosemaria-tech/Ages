---
name: blender-model
description: Make or change a 3D model of STRATA (building, prop, tree, soldier) with the Python scripts in blender/, check the .glb and see it in the game.
---
Checks inspired by `blender-asset-qa` and `blender-game-optimization` in EL4CTEO/blender-skills (MIT, see `../SOURCES.md`); the way of working is STRATA's own.

Models are **written as Python**, not modelled by hand: `mesh_kit.py` (the kit: poles, stones, thatch, fires…) and one script per family (`tribal_buildings.py`, `nature.py`, `foliage.py`, `battle_pieces.py`, `troops.py`, `story_pieces.py`, `land_marks.py`). `pip install bpy` is enough. Never edit a `.glb`: change its script and run it again.

1. **Look at the reference** first: Gemini's pictures in `/mnt/project-files/design/edificios/`. José wants a high level of detail in the painted, stylised look: no dark outlines on fire, smoke or water. New plants keep the painted sprays of `foliage.py`, which he approved.
2. **Write it with the kit.** Axes are the game's: x right, y up, the door looks to −z, metres. Shape first (it must be recognised from the height the game is played at), then materials, then small things. Use materials that exist; a new one also needs its paint in `game/nature/` (`Painted`).
3. **Fires, lit windows and smoke** are `k.spot(…)`: `write` puts them in `data/common/spots.json`. Don't edit that file by hand.
4. **Run only that model**: `python blender/tribal_buildings.py hut` → `game/assets/models/tribal/hut.glb`.
5. **Check the file**: `python blender/check_glb.py game/assets/models/tribal/hut.glb`. Errors (missing UVs, broken numbers, bad indices) must go. Compare triangles and materials with its neighbours: each material is a draw call per copy. If it is heavier, say why.
6. **See it in the game**, with Vulkan: `tools/model_shot.gd` alone, then `tools/look_shot.gd` by day and by night (`hut@14`, `hut@22`). Look for black faces (turned inside out: front faces are clockwise in Godot), parts in the air, flicker where two faces share a place, edges of the ground, a door on the wrong side.
7. `ONLY=test_art sh tools/check_godot.sh`: every building and map has its model and its paint.
8. Show José 1–2 pictures before rolling a new look out to the rest.
