# Backlog

Priority order. A round takes 3–6 items from the top. New wishes during a round go here unless they block play.

## M0 Foundations (in progress)
- [x] Repository, Godot 4.7 project, headless tests (`tools/check_godot.sh`)
- [ ] Windows export works on José's PC (export templates 4.7.2)
- [ ] Skills: `blender-model`, `game-release` (`godot-test` done)
- [ ] Decide Git LFS for `.blend` and `.glb` before the first big asset lands

## M1 Combat prototype
- [ ] Test map with height, forest and a ford (blockout, no final art)
- [ ] 2 groups vs 2, 6 soldiers each, stats from `data/era1_tribal/units.json`
- [ ] Selection and orders: move, attack, hold, retreat
- [ ] Formations: line, column; shield wall third
- [ ] Morale: rout when flanked or hit from behind
- [ ] Active pause, slow motion, rotating camera
- [ ] Simple enemy AI per group: advance, hold, flank, flee
- [ ] Load test: 8×12 vs 8×12 at 60 fps on José's PC

## M2 Style tests (can run alongside M1)
- [ ] Same 3 objects in styles A, B, C: tribal house, classical house, group of 6 soldiers

## Open design questions
See "Pontos em aberto" in `DESIGN.md` and the gaps table in the plan:
https://claude.ai/artifact/ABo6iHq9cvMvSwtZPs9z3X
