# Backlog

Priority order. A round takes 3–6 items from the top. New wishes during a round go here unless they block play.

## M0 Foundations (in progress)
- [x] Repository, Godot 4.7 project, headless tests (`tools/check_godot.sh`)
- [x] Design data from the Q&A (2026-12-08): ages, 30 resources with the 4–24 curve, rosters for all 7 ages, missions
- [ ] Tech tree as data (`data/<age>/tech.json`) from `DESIGN.md` "Árvore tecnológica"
- [ ] Windows export works on José's PC (export templates 4.7.2)
- [ ] Skills: `blender-model`, `game-release` (`godot-test` done)
- [ ] Decide Git LFS for `.blend` and `.glb` before the first big asset lands

## M1 Combat prototype
- [ ] Test map with height, forest and a ford (blockout, no final art)
- [ ] 2 groups vs 2, 6 soldiers each, stats from `data/era1_tribal/units.json` (one unit type per group)
- [ ] Defense flow on a test city map: attack warning, mobilise groups, contact opens the battle, reinforcements enter from the edge
- [ ] Selection and orders: move, attack, hold, retreat
- [ ] Formations: line, column; shield wall third
- [ ] Morale: rout when flanked or hit from behind
- [ ] Active pause, slow motion, rotating camera
- [ ] Simple enemy AI per group: advance, hold, flank, flee
- [ ] Load test: 8×12 vs 8×12 at 60 fps on José's PC

## M2 Style tests (can run alongside M1)
- Style chosen 2026-12-08: detailed low-poly, painted texture, thin black outlines, no outlines on effects. Reference: tribal hut render (project files, design/estilo/).
- [ ] Classical house and a group of 6 soldiers in that style
- [ ] Outline method in Godot (inverted hull or post-process) that matches the Blender render

## Open design questions
All 10 design topics were closed with José on 2026-12-08 (see `DESIGN.md`). Still open: the final game name ("Ages" is the working name).
