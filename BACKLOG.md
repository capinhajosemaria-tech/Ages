# Backlog

Priority order. A round takes 3–6 items from the top. New wishes during a round go here unless they block play.

## M0 Foundations (in progress)
- [x] Repository, Godot 4.7 project, headless tests (`tools/check_godot.sh`)
- [x] Design data from the Q&A (2026-12-08): ages, 30 resources with the 4–24 curve, rosters for all 7 ages, missions
- [ ] Tech tree as data (`data/<age>/tech.json`) from `DESIGN.md` "Árvore tecnológica"
- [x] Windows export works on José's PC (export templates 4.7.2)
- [x] Skills: `blender-model`, `game-release`, and six more for shaders, feel, interface, speed, bugs and playtests (2026-12-25; origins in `.claude/skills/SOURCES.md`)
- [ ] Decide Git LFS for `.blend` and `.glb` before the first big asset lands

## M1 Combat prototype
- [x] Test map with height, forest and a ford (blockout, no final art) — river with two fords, two hills, two forests
- [x] 2 groups vs 2, 6 soldiers each, stats from `data/era1_tribal/units.json` (one unit type per group)
- [x] Selection and orders: move, attack, hold, retreat (right drag sets the facing)
- [x] Formations: line, column
- [x] Morale: rout when flanked or hit from behind (routed groups flee to their edge, can rally)
- [x] Active pause, slow motion, rotating camera
- [x] Simple enemy AI per group: advance, hold, flank, flee
- [x] José's first playtest (2026-12-08): too hard, too fast, routs too early, wants Bad North UI and feel
- [x] Playtest fixes: equal ranges 30/30 (Hunters' edge is the forest), walk 1.8 m/s and run only on charge, softer morale with a Wavering state, morale bar per group
- [x] Pause and slow motion visible at the top
- [x] Bad North style control: banner over each group, click a group then the ground or an enemy
- [x] First pass at fluid combat: lunges, knockback, hit flash, animated falls, smooth movement
- [ ] José plays Alpha 0.1.2 and says if difficulty, pace and morale feel right
- [ ] Combat feel, second pass (Bad North reference): impact effects, sound (simple troop models done in 0.1.13; Blender models later)
- [x] Spear Warrior charge: run at the enemy, one stronger hit, then fall back a short distance; a standing line facing the charge punishes it (Defensive stance makes it stronger, next round)
- [x] Move order goes to the clicked point and fights enemies in range on the way and on arrival; ranged groups walk all the way to the point
- [x] Defensive stance on H (resists charges and missiles, less morale loss, does not pursue)
- [x] Ability system: player-triggered, cooldowns, by unit type and rank (Recruit/Veteran/Elite); Charge as an ability (25 m), Volley, Aimed Shot
- [ ] Offensive stance (hits harder, loses morale faster), if José still wants it after playing Defensive
- [x] Line and column drawn on the map: select, L or C, click two points, guide preview with every soldier
- [x] Shields (frontal cover) and the Shield Wall ability
- [x] Select loose soldiers with a box; on an order they form a new group per unit type (José, 2026-12-08)
- [x] Shorter missile range (20 m) with a range circle, stats panel (I), movement lines, terrain with more relief and contour lines
- [x] Each round also ships as Windows Ages.exe
- [ ] Review missile ranges of later ages (still 35–40 m in the data)
- [x] Select whole groups, several at once (box drag or Shift), and split a group in two (José, 2026-12-08)
- [ ] Defense flow on a test city map: attack warning, mobilise groups, contact opens the battle, reinforcements enter from the edge
- [x] Load test battle 8×12 vs 8×12 (button in game, FPS counter; sim step about 8 ms in the cloud)
- [ ] José runs the load test on his PC and reports the FPS
- [x] Groups steer round each other (no more shaking when they cross)
- [x] Deployment phase before each battle with a Start battle button (troops cannot cross to the enemy side)
- [x] Setup screen: choose units, groups, men and rank for both armies, with presets
- [x] Bad North style bottom bar: round buttons with icon, key letter and cooldown for every order and ability
- [x] Three abilities per troop (Rally, Fall Back, Rapid Fire, Hide added)
- [x] Movement lines made of small see-through arrows (blue move, red attack)
- [x] Bigger test map (120 m) with rolling ground and smooth contour lines
- [x] Narrow passages favour the defender: few attackers per man, planted lines are not shoved, crowds are easier to hit, shield walls with covered ends hold longer
- [x] Flanked and surrounded groups lose morale fast; Flank order [B]
- [x] AI with a plan: probe with missile troops, punish groups that cross, assault spread over the fords
- [x] Bronze troops on the setup screen (Bronze Spearmen, Archers, Axemen, Chariots)
- [ ] José plays Alpha 0.1.7: does holding a ford with a shield wall and missile troops feel like the right answer to a big army?
- [ ] Defense flow on a test map: reinforcements enter from the edge (postponed for round 7)
- [x] Real pathfinding round obstacles (A* on a nav grid, cliffs from steep slopes)
- [x] Four bigger test maps (2 defence, 2 attack) with valleys, plateaus, ramps, cliffs and rocks
- [x] Setup options: who attacks, AI behaviour, starting formation per army
- [x] Defending AI (holds posts, strikes what comes close, counter-attacks when strong)
- [x] Broken groups rally at their edge; the third break is final (replaced in 0.1.15: no breaking, fight worse instead)
- [x] Small group markers instead of big banners
- [x] Place the enemy troops during deployment (José, 2026-12-08)
- [ ] José plays Alpha 0.1.9 on the four maps
- [x] Real bridges (few, narrow), obstacles (rocks, walls, palisades, huts), revamped maps with bigger flat hilltops (0.1.18)
- [x] Ready-made scenarios in formation, and a sandbox that saves your own battles (0.1.18)
- [ ] José plays the 0.1.18 scenarios and says which feel unfair or dull (then tune the armies)
- [x] UI remade with zé's Gemini art: stone and parchment, ink icons, group cards, round minimap (0.1.19)
- [x] More Gemini icons in the same style for split, rank, stats, armies, rapid fire, hide, fall back (kit 2, 0.1.20)
- [ ] Missing Gemini portraits (Archers, Chariots, Horsemen, Javelineers, Iron Spearmen) and full-screen HD mockups
- [ ] AI from zé's spec (2026-12-09), proposed for 0.1.22: threat map to find weak points (isolated group, unscreened shooters) and own gaps; re-plan mid-battle with a commitment timer; a feint group that provokes and pulls back; difficulty as parameters. Not used: withdraw posture (fight to death), fog of war, HTN/flow fields.
- [x] Bars and menus redrawn so icons sit centred and nothing overlaps the frames (0.1.21)
- [ ] José plays 0.1.20: does the attacking AI now come on and fight realistically? Any spins left?
- [ ] Walls and palisades could give cover from missiles (not yet: they only block movement)
- [x] Crowd control and formations like Total War: squeeze through bridges and gaps, about face on the spot, close ranks after a fight, friendly groups slide apart, smooth pace on the march (zé, 0.1.22)
- [x] Better pathing: group routes keep to the middle of passes and keep room at corners (0.1.22)
- [x] Balance attacker and defender (zé asked for batch simulations): tools/balance_batch.gd; two biases fixed (first blow, spread blows), stand bonus and Defend retuned (0.1.22)
- [x] José played 0.1.22 (2026-12-09): AI formation better; wants deadlier blows, better ranged, fluid group movement, simpler orders, a set AI plan
- [x] Damage model: kills in 3–4 blows / 2–3 arrows, block and critical, ranged melee at half, infinite ammo, Shield Wall 90% vs missiles and breaks on moving (0.1.23)
- [x] Orders: Advance, Retreat 12 m, Encircle, Hold, idle behaviour (melee 3 m, ranged in range), no Rank button (0.1.23)
- [x] Fluid group movement (per-man velocity, soft crowd pressure, tools/motion_probe.gd) (0.1.23)
- [x] AI attack plan from zé's spec: halt 6–15 m, first wave charges, second wave; aggressive style; no steep valley walls (0.1.23)
- [x] One fixed cursor; First Blood scenario; combat mix of the theme (0.1.23)
- [x] zé's 5 simulator maps replace the old maps and scenarios: First Blood (S), Vale Defense (S), Over the River (M), War (L), Siege (L, gate shut, layout only) (0.1.24)
- [ ] Siege rules: ram, breaking the gate, ladders, men on the walls (zé: later)
- [ ] José plays the 0.1.24 maps: sizes right? anything to move?
- [ ] José plays 0.1.23: battle length and how strong missile troops are with infinite ammo; does Encircle look right?
- [ ] Defending AI on open ground (found by the batch, for the AI round): it puts only two groups in line and keeps a reserve behind, so a wider attacking line flanks it; it should form a line as wide as the enemy's when there is no narrow place to hold. Attacking AI: marches three melee groups abreast into a wider line with missile troops on its wings.

### Round 0.1.26 (from zé's 0.1.24 playtest and the "fun combat" talk, 2026-12-09/10). Don't change any stats: zé tunes them in the editor.
- [x] Test mode: each side Player or AI (zé controls both, one, or watches AI vs AI); any troops on each side
- [x] Stats editor: every troop's numbers, abilities (Charge, Volley, Shield Wall, ...) and key rules; Reset; Export file that becomes the game's numbers
- [x] Difficulty: AI troops weaker (about 20%), sometimes with more men
- [x] Bad North melee: formation breaks on contact, each man fights the nearest free foe; regroup at the banner after the fight or at once on Hold (Shield Wall and Defend keep the line)
- [x] Auto slow motion while a group or an ability is being aimed; valid targets lightly highlighted (Volley: groups in range + area circle)
- [x] Bow arrows in flight easier to see; ground order arrows a bit wider, gently pulsing, translucent, more saturated colours
- [x] Placeholder soldier figures: human proportions, whole figure in team colour, a shade per troop type, own weapon, minimal gestures (attack, block, fall). Final art later
- [x] Esc opens the battle menu mid-battle (battle waits) 
- [x] Bugs: AI retreated at the start (fixed); Shield Wall broke on first contact (fixed); 1 v 1 spears measured close; Charge into Hold is suicide (numbers for zé to tune)
- [x] zé tunes the numbers in Unit stats and sends Strata-stats.json; Claude makes them the game's numbers (0.1.28)
- [ ] AI sometimes brings more men (per scenario)

### Round 0.1.28 combat polish (zé's 0.1.26/0.1.27 feedback, 2026-12-10/11; audit additions 2026-12-16)
- [x] Join [J]: selected units form up as ONE group (keep Split)
- [x] Line/Column forming: men take short, direct paths to their places (no long weird detours)
- [x] Encircle: fix the back-and-forth loop, a little more fluid group fights
- [x] Loading screen: varying art + loading text, centred, not too big
- [x] Starting camera: low (~25–30° down), behind the player's army looking at the enemy, whole army in view
- [x] Order arrows a bit bigger, following the real path; Volley circle more subdued
- [x] Stats screen: every unit stat with DPS, global for both armies, easy to find
- [x] zé's tuned numbers (project files design/stats/Strata-stats-ze-2026-12-11.json) become the game's numbers, with fight_min 0.4, missile crit ×3, Shield Wall 8 s then 4 s cooldown (95% missile block)
- [x] New music (zé approved the theme and the transitions, 2026-12-23): files in project files `musica/`. `menu_theme.ogg` (80 bpm) on the main menu; combat as one loop `combat_01_shields` (124 bpm) → `combat_03_last_stand` (124) → `combat_02_hunt` (126) → 01. Transition points on bar lines, in seconds: 01 enters 0.015, leaves 168.41; 03 enters 0.015, leaves 174.21; 02 enters 7.60 (skips its quiet intro), leaves 169.51. The next track starts at the leave point while the old one fades out (2 bars 01 → 03, 1 bar the others). The fixed `BPM` in `music_player.gd` becomes one per track; combat music plays muffled in deployment and opens when the battle starts
- [x] Short cues (zé accepted the cuts for now and judges them again in the game), same folder. `sting_to_battle` (5.4 s): on battle start, over the muffled music as it fades; the hit is at 2.05 s and the open combat track enters about 1 s after it. `sting_victory` (13.3 s), `sting_defeat` (8.7 s) and `sting_to_village` (8.2 s): start on a bar line while the combat track fades in about 1 s (1.6 s for the village). Defeat is in another key: if it clashes, silence the combat track first
- [ ] Village playlist when city mode exists: `village_01_morning` ready (-16 LUFS, no loop), 02–05 to come
- [x] Sound effects from real recordings (0.2.10: 0 A.D. and Kenney). Waiting for José's ear; still missing: many men shouting together, thunder
- [x] Bug: AI soldiers end up on steep valley walls (AI placement must use the same slope filter as pathing)
- [x] (audit) Defending AI on open ground forms a line as wide as the attacker's
- [x] (audit) The AI does not charge into a line on Hold; the Charge text says a braced line punishes it
- [x] (audit) Group cards show "fights at N%" when a group fights badly; short cue when a flank opens
- [x] (audit) Performance setting (shadows 4096, MSAA off)
- [ ] zé runs the 8×12 vs 8×12 load test on his PC and sends the FPS. Under 30 fps: soldiers drawn with MultiMesh, pooled arrows and stones

### Round 0.1.29 cleanup, DONE 2026-12-23 (audit 2026-12-16; no change to how the game plays, tests prove it)
- [x] Delete dead code that contradicts fixed decisions: rout/rally state machine, ammo counting and ammo fields of bows/slings/javelins, the old Flank order (its button went in an earlier round; the march round the side stays, as the AI uses it)
- [x] Split battle_sim.gd, battle_ai.gd and battle.gd into smaller pure helpers (combat, formations, abilities; AI attack/defence); BattleSim stays the front door
- [x] Profile the hot loops (_update_soldier, _claim_foes, per-man route refresh) and keep them free of temporary arrays
- [x] A headless test that fails if the 8×12 load test's sim step goes over budget
- [x] test_data.gd checks that every id referenced in data resolves in all 7 age folders

## M2 City mode, Tribal (plan agreed with José 2026-12-11, reordered 2026-12-16 after the audit; see DESIGN.md "Plano do M2")
Before M2: Alpha 0.1.28 (combat polish) and 0.1.29 (cleanup) close M1. M2 rounds are Alpha 0.2.x, each with a Windows exe. City rules live in sim/city/ as pure rules (city_sim.step), like the battle.
- [x] 0.2.1 DONE 2026-12-23. Playable slice: start area only, free camera, simple roads, 3–4 block buildings (hut, gatherer-hunters, woodcutter, war camp), food and wood, train Spear Warriors, one raider attack with a warning that opens a battle on an outskirts map and brings dead, survivors and loot back to the city, basic save/load
  - Left for later on purpose: the first raid is the only one; the map is 360 m a side instead of ~900 (0.2.5 brings the real size); no villagers walking about (0.2.9); numbers in data/common/city/rules.json and data/era1_tribal/buildings.json are first guesses for zé to judge
- [x] 0.2.2 DONE 2026-12-23. The village in the painted look (zé: "o que o faz parecer fraco é tudo"): his Gemini textures on the ground, detailed trees, grass, water and Tribal buildings, golden light, FPS on screen
- [x] 0.2.3 DONE 2026-12-23. The eleven battle maps in the same look, rules untouched
- [x] 0.2.4 Siege rules (zé, 2026-12-24): gate only the defenders open, men on the walls, stairs, battering ram, AI for both sides, Hold the Fort
- [x] 0.2.4.1 Quality of battles (zé, 2026-12-24): simulation lighter, bug hunt with random battles, balance report per map (AI against AI; no number changed)
- [x] 0.2.4.2 Menus, transitions and animations made over (zé, 2026-12-24): living main menu, full-screen simulator with pictures of the maps, strata transition, battle interface that slides in, result with running numbers
  - [x] The village's own screens (top bar, build bar, building panel, raid and report sheets) in the same way, once 0.2.5 is in (0.2.5.8, 2026-12-25)
  - [x] Sound for buttons (0.2.10, heard in the .exe for the first time)
  - [ ] A sound for the change between screens
- [ ] José plays Siege and Hold the Fort: is the gate too strong or too weak, do the walls feel worth holding?
- [x] The enemy storms the fort all together instead of in waves (zé, 2026-12-24)
- [ ] After José has played a siege: defenders behind the gate step out of the way of missiles; more attackers in Hold the Fort if it is too easy
- [ ] Performance (next free number once José has his PC again): city and battle together on José's PC; budget ~8 ms sim + ~12 ms render at 200 soldiers
- [x] 0.2.4.3 Light, day and night, richer buildings (zé, 2026-12-24): DayCycle, fires and lamps, sky, three huts, fort with brands and banners, hour of every battle, small life
  - [ ] zé plays it on his PC and sends the FPS by day and by night (village, War, Hold the Fort); is a 9-minute day right (`data/common/day.json`)?
- [x] 0.2.5 DONE 2026-12-24. Map and fog: the whole map is 900 m a side (the starting square stays 360 m, in the middle until the sketch's place is traced); fog in 5 m cells, the start and each new house show what is round them, the land and grass in the unknown go to mist; no building in the fog. The scout and the encounters came in 0.2.5.4 (2026-12-25): ruins with treasure, a bandit camp guarding stone. Left for later: more sites, sectors of the far land, Stone as a good.
- [x] 0.2.5.1 DONE 2026-12-24. Everything together: siege, quality of battles, menus, light and day, big map and fog
- [x] 0.2.5.2 DONE 2026-12-25. For José's PC: graphics quality Low, Medium, High (data/common/graphics.json), Settings also in battle and village, tests of every screen (tests/run_screens.gd)
- [x] 0.2.5.5 DONE 2026-12-25. Graphics of everything: autumn woods, cliffs, light, cloth banners, varied soldiers, battle dust, walking villagers, rain, softer mist (José to judge the look; FPS on his PC still to be measured)
- [x] 0.2.5.7 DONE 2026-12-25. Battle animations (wind-ups, three spear blows, reactions, falls, running, cheering) at the same cost as before, lighter missiles and ground marks (José to judge the movements; FPS on his PC still to be measured)
- [x] 0.2.5.8 DONE 2026-12-25. Interface polished and every screen checked: village bars, news and sheets, scout button, camp sheet, balance bar, Settings with interface size and controls (José to judge)
- [x] 0.2.5.9 DONE 2026-12-25. The story's first part and the lessons (was 0.2.10): Story Mode and Continue in the menu, six paintings with the Shaman telling, the battle at the ford with 17 small cards, first steps of the village with 10 cards, tips after that, Skip and Tips in Settings. New trees (José to judge both)
  - [ ] José decides the names: the tribe, its lost home and the rival people (now "our people" and "the Red Shields", in data/common/story/*.json and data/common/maps/the_ford.json)
- [x] Sound of the rain (0.2.10)
  - [ ] zé says which quality his PC started with and the FPS of each (village by night, War)
- [x] 0.2.6 DONE 2026-12-25. Roads and building: roads drawn by hand, houses that turn (T), builders, first in line, half pace without a road (José, 2026-12-25); code of the village in layers
- [x] 0.2.7 DONE 2026-12-25. Economy: food, wood, stone, hides; limits, spoiling, morale, ledger of the stores, a small raid at 15 min and the great one at 30, later ones that grow; tried by four bots (tools/village_probe.gd)
- [x] 0.2.8 DONE 2026-12-25. Research and troops: the tree of nine at the Elders' Fire [F], Provision Shelter, Well, Palisade, Watch Tower, three troops with bands [V], the raiders' hunting camp, first steps through the tree (the Shaman's cards are the objective card)
- [x] 0.2.9 DONE 2026-12-25. The end of the Tribal age: the Chieftain in battle with War Cry or his Charge, three orders at his fire [C], fires and the well, the Village of the red shields and the painting that closes the age. (The models and villagers once meant for 0.2.9 came with 0.2.5.5 and 0.2.5.7.)
- [ ] Tribal, left for M3: the wandering merchant, raiders that march over the village's map and can be met on the way, outposts and carts, bands posted by the gate, houses that help each other when they stand near
- [x] 0.2.10 DONE 2026-12-25. The whole game looked over before José plays: sounds heard in the .exe, his logo everywhere, flames, small faults (CHANGELOG). The tutorial battle and story that had this number were done in 0.2.5.9
- [ ] 0.2.11 City tutorial and raid: the guided tutorial goes on after the first steps of 0.2.5.9 (~30 min, goals from the tree: stone, quarry, 15 people), rumour pop-ups (~10/20/27 min), raider camp in the fog, the big raid. Load Game in the menu once there is more than one save. Closes M2
- Art: advisor = shaman woman (design/conselheiro/ESCOLHIDO-conselheira-xama.jpg), Chieftain portrait = design/conselheiro/ESCOLHIDO-chieftain.jpg (José, 2026-12-11)

- [ ] Lighter models at no cost to the look: 8 to 24% of the triangles of the large buildings have no area (`python blender/check_glb.py game/assets/models`); `mesh_kit.write` could leave them out (found 2026-12-25)

## Style tests (can run alongside)
- Style chosen 2026-12-08: detailed low-poly, painted texture, thin black outlines, no outlines on effects. Reference: tribal hut render (project files, design/estilo/).
- [ ] Classical house and a group of 6 soldiers in that style
- [ ] Outline method in Godot (inverted hull or post-process) that matches the Blender render

## Before M4 (Bronze)
- [ ] Decide with José the first-release scope box (DESIGN.md "Âmbito e produção"): market, diplomacy, edicts, religion, crises, house tiers, adjacency, carts
- [ ] Before M5 (Iron): recompute age 3–7 unit stats on the 3–4 blow curve (they predate 0.1.23); José tunes them in the editor
- [ ] Hero relic/trait handed down between ages (cheap, ties the ages together)

## Open design questions
See DESIGN.md "Pontos em aberto". The name is STRATA (2026-12-09).
