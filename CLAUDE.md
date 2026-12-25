# STRATA (repo "Ages") — project guide for Claude

Read this first in every session. Details live in the files it points to.

## Who and how
- The owner (José, "zé") does not program. He plays, gives feedback in **Portuguese**, and decides. Claude is game designer and developer.
- Talk to him in Portuguese; everything inside the game (UI text, names) is in **English**.
- Honest feedback, one or two questions when something is unclear, and suggestions.
- **PC (Windows) only** for now. Phone never before PC is polished.
- Before a big visual change, show 1–2 images, then roll it out.

## What to read
| File | What it is | When |
|---|---|---|
| `DESIGN.md` | The design (Portuguese). Copy of the base document: https://claude.ai/artifact/9VxHi8xgZFWeW8n3JqSo8D | Before changing behaviour; search it, don't read it whole |
| `BACKLOG.md` | Open work in priority order | Start of every round |
| `/mnt/project-files/auditoria/` | External audit pack (Gemini, Grok) and Claude's review, 2026-12-16 | Before big plan or architecture changes |
| `CHANGELOG.md` | What each version changed | When releasing |

**One source of truth.** A new decision updates the base document (and `DESIGN.md`) the same day, with the date. Old notes are deleted, not kept beside the new ones.

## Layout
- `game/` — the Godot 4.7 project (Forward+).
  - `sim/` — pure rules (RefCounted, no nodes), tested headless. `battle/`, `city/`, `market/`, `story/`. The battle is layered by inheritance, each file knowing only those before it: battle_state → battle_siege → battle_formation → battle_combat → battle_orders → battle_sim (the front door). The village the same: city_state → city_build → city_work → city_life → city_army → city_raids → city_lore → city_chief → city_fire → city_sim; `layout` goes up when a road or house changes, and whoever draws them looks again only then. Same for battle_ai_moves → _defence → _attack → _siege → battle_ai, and for battle_relief → battle_walls → battle_terrain.
  - `tools/sim_hash.gd` — fingerprint of seven battles: run before and after a change that must not alter play. `tools/sim_profile.gd` — where a step spends its time. `tools/scene_profile.gd` — what each part of a frame costs. `tools/bug_hunt.gd` — random battles watched for men stuck, in walls or miscounted (`-- <first> <count> [map|all] [log]`; a battle's number always plays the same): run ~100 after changing movement, orders or the AI.
  - `data/` — every game number, JSON. `common/` plus one folder per age (`era1_tribal/` …). New ages add data, not engine code.
  - `battle/`, `city/`, `ui/` — scenes and nodes. In a battle `ManMotion` works out what each man's body does, `Men.doing()` packs it into four numbers and `move_man()` in `nature/man.gdshaderinc` moves the limbs; `Missiles` draws what flies. The village hands a raid to the battle through `BattleScene.encounter` and reads `BattleScene.outcome` back; `tools/city_shot.gd` photographs it. `assets/models/<age>/<type>/` — `.glb` from Blender.
  - `tests/` — `test_*.gd` files; every `test_*` method runs in `tests/run_tests.gd`. `tests/screens/` opens every screen and presses the buttons (`tests/run_screens.gd`, `ONLY=screens sh tools/check_godot.sh`): a new screen or sheet gets a check there.
- `game/ui/` — `HudArt` (painted parts, fonts), `HudTheme` (`make()` parchment, `night()` over a painting, `primary()` the one stone plaque), `Motion` (every movement of the interface; off in headless runs), `Flow` (autoload Screens: change scene with `Flow.go(self, path, title)`, never `change_scene_to_file`; Esc goes through `Flow.escape`), `CitySheet` (every sheet of the village), `CityMessages` (its news), `BattleTop` (clock, speeds, balance of men), `ControlsScreen` (the list of keys: a new key goes there too), `ChiefSheet` (the Chieftain and his orders), `FirePlate` (a house on fire).
- `game/nature/` — the painted look shared by village and battle: shaders, `Painted` (loads and dresses models), `WornMap` (roads and yards), `DayCycle` (sun, moon, sky and colours of every hour; its shader globals are in `air.gdshaderinc`), `Hearth` (light, smoke and sparks of fires, placed by `data/common/spots.json`, which the blender scripts write), `Wildlife`, the mist over what is not known yet (`known(p)` in `air.gdshaderinc`, `mist.gdshader`; `CityGround` hands it the fog, and battles have none). New shaders must be lit, not painted with the colour of the sun, or they glow at night. No shadows on fire lights: they quadruple the triangles.
- `Plants` (`game/nature/plants.gd`): which trees and bushes grow where, for village and battle, and the leaves under them. `Weather`: showers in the village. `CityPeople` (`game/city/`): villagers, warriors and the scout, all drawn by `Men`; only to look at, the rules don't know where anybody stands. `CitySitesView`: ruins and bandit camps. `Blaze`: a house on fire (`Hearth.flames`). `BattlePuffs`: dust, sparks, arrows in the ground.
- **Sound.** `SfxPlayer` (autoload Sfx, `game/ui/sfx_player.gd`): `play(event)` for a blow, `hold(id, level)` again and again for what goes on (rain, fire); data in `data/common/sfx.json`, sources in `assets/audio/sfx/CREDITS.md`. `BattleSounds` and `CitySounds` turn what happens into events. List resource folders with `ResourceLoader.list_directory`: `DirAccess` finds nothing in the .exe. `tools/sound_check.gd` records the mix to measure it. `tools/village_look.gd` photographs a full village and each of its sheets.
- **The story and the Shaman's lessons.** Menu → paintings (`game/story/story_scene.gd`, `data/common/story/tale.json`) → the ford (`BattleScene.encounter = StoryScene.FORD`, map `data/common/maps/the_ford.json`, waves in `sim/battle/battle_waves.gd`, `game/story/ford_story.gd` for the rafts) → paintings → village. What she says is only data: `data/common/story/ford.json` and `village.json` (steps with tasks, and tips; the top of `guide.gd` explains every key). `Guide` (`sim/story/guide.gd`) decides which card is due; `BattleWitness` and `CityWitness` answer the words of the lessons ("has:hut", "held") from the rules; `Teacher` (`game/story/teacher.gd`) draws card, light and rings, with `BattleTeacher` and `CityTeacher` for the two places. A new word goes into the witness and `test_story.gd` checks that every word used is known. `GameSettings.tips` turns her off, `village_known` remembers that the first steps are done. `tests/apprentice.gd` plays by doing only what the card and the light say; `tests/pupil.gd` does the same without a scene. `tools/story_shot.gd` photographs any card or painting.
- `Graphics` (`game/nature/graphics.gd`) — the qualities Low, Medium, High; numbers in `data/common/graphics.json`. Anything heavy that is drawn asks `Graphics.of("…")` in an `apply_quality()` and joins with `Graphics.follow(self)`, so it changes in the middle of a game. `tools/quality_shot.gd` photographs the three and counts what they cost.
- `blender/` — source `.blend` files, `textures.py`, and the scripts that make the game's models (`check_glb.py` checks the result; `mesh_kit.py`, `tribal_buildings.py`, `story_pieces.py`, `nature.py`, `foliage.py` (paints the sprays of leaves trees are made of, `foliage.gdshader` draws them), `battle_pieces.py`, `troops.py`, `land_marks.py`; `pip install bpy` is enough). `tools/look_shot.gd` photographs the village (`name@hour~rain`), `tools/tree_look.gd` every tree side by side, `tools/battle_look.gd` any battle map, `tools/battle_film.gd` a battle frame by frame (QUALITY=low is enough for movement), `tools/troop_look.gd` every movement of a soldier, `tools/siege_look.gd` a siege with the AI on both sides.
- `.claude/skills/` — how the usual work is done: `godot-test`, `bug-hunting`, `performance`, `godot-shaders`, `game-feel`, `game-ui`, `blender-model`, `playtest-notes`, `game-release`. A lesson learned goes into its skill; `SOURCES.md` says where they came from.
- `tools/check_godot.sh` — import + headless tests → ALL PASS / SOME CHECKS FAILED.

## Working rules
- **Rounds:** 3–6 items from `BACKLOG.md`, one round per conversation.
- **Versions:** `Alpha 0.<milestone>.<round>` in `game/project.godot` and the export preset.
- **Saves:** JSON with a format version; bump it when the format changes and say old saves won't load.
- **End of round:** update `DESIGN.md` if a rule changed, `CHANGELOG.md` entry, tick `BACKLOG.md`.
- **Guardrails (external audit, 2026-12-16):** every bug fix gets a regression test; split a script before it passes ~700 lines (new city/market scripts start small); `sim/city/` and `sim/market/` stay pure rules like `sim/battle/` (the scene calls `step(dt)`, player actions are functions that return done or the reason why not); delete code that contradicts a fixed decision instead of leaving it switched off; a wish that the current milestone does not need goes to a later section of `BACKLOG.md`.
- **Performance budget:** ~30 fps on José's PC with 150–200 soldiers; about 8 ms sim + 12 ms render per frame. Measure on his PC, not in the cloud.

## Saving tokens
Delegate routine work to the agents in `.claude/agents/`: `tester` (Haiku) for checks and exports, `finder` (Haiku) for "where is X". Keep the main conversation for design, decisions and game code.
**Never use Fable or Mythos models** (José, 2026-11-11). **No balance bots or audits unless José asks.**

## Godot lessons (from Ubbe's Saga)
- Cloud renders: `apt-get install mesa-vulkan-drivers`, then run Godot with `VK_ICD_FILENAMES=/usr/share/vulkan/icd.d/lvp_icd.json xvfb-run … --rendering-driver vulkan`: the real Forward+ look, as on José's PC (slow, 1–2 fps). Compatibility (`opengl3`) shows wrong colours. `tools/ui_shot.gd` photographs every screen (`-- <folder> menus setup` takes seconds, `battle` ten minutes); `tools/scenario_photo.gd` retakes the simulator's map pictures when a map changes.
- Front faces are clockwise; a mesh built the other way is invisible.
- `uniform vec2 pts[N]` from GDScript did not reach the shader; `const vec2[]` works.
- CPUParticles3D billboard: size is set on the QuadMesh.
- Smooth shadows: `directional_shadow/size=8192`, `soft_shadow_filter_quality=4` (already set).

## Commands (from the repository root)
```
sh tools/check_godot.sh                         # import + tests (GODOT=/path/to/godot)
godot --headless --path game --export-release "Windows Desktop" ../build/windows/Ages.exe
godot --headless --path game -s res://tools/balance_batch.gd -- duel 8   # AI vs AI win rates (only when José asks): duel|open|maps|scenarios|all, seeds, [max s], [filter], [rule=value,...]
```
In the cloud, Godot 4.7.2 can be downloaded from the GitHub release into `~/godot-dl/` and run headless.
