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
- [ ] zé tunes the numbers in Unit stats and sends Strata-stats.json; Claude makes them the game's numbers
- [ ] AI sometimes brings more men (per scenario)

## M2 City mode, Tribal (plan agreed with José 2026-12-11; see DESIGN.md "Plano do M2")
Before M2: Alpha 0.1.28 combat polish (closes M1). M2 rounds are Alpha 0.2.x, each with a Windows exe.
- [ ] 0.2.1 Tutorial battle: Story Mode works; small escape battle at a ford (hold the rearguard while the tribe reaches the boats); guided advisor cards (small, corner, highlight); Skip; story panels (kit 3 L art)
- [ ] 0.2.2 Map and camera: city map from José's sketch (whole ~4 × 2.5 km, detail only in the start area); free camera (WASD/edges, Q/E rotate, wheel zoom, tilts down when close); fog and scout
- [ ] 0.2.3 Roads and building: free-drawn dirt roads, lots along roads, block buildings, cost, builders, build time; the 5 starting buildings
- [ ] 0.2.4 Economy: 4 resources, production, workers by priority, population growth, depot, why-stopped reasons, time speeds, save/load
- [ ] 0.2.5 Research and troops: Tribal tree (8 nodes) at the Elders' Fire (simple screen first); quarry, storage pits, well, war camp, palisade, watch tower; train Spear Warriors, Slingers, Hunters; objective card
- [ ] 0.2.6 Models and life: Blender models of the Tribal buildings (Gemini art in design/edificios/), decorative villagers walking and carrying, smoke, city music
- [ ] 0.2.7 Performance: city and battle together on José's PC
- [ ] 0.2.8 City tutorial and raid: guided tutorial (~30 min), rumour pop-ups (~10/20/27 min), raider camp in the fog, big raid: countdown, then a battle on a map of the village outskirts with the trained troops. Closes M2
- Art: advisor = shaman woman (design/conselheiro/ESCOLHIDO-conselheira-xama.jpg), Chieftain portrait = design/conselheiro/ESCOLHIDO-chieftain.jpg (José, 2026-12-11)

## Style tests (can run alongside)
- Style chosen 2026-12-08: detailed low-poly, painted texture, thin black outlines, no outlines on effects. Reference: tribal hut render (project files, design/estilo/).
- [ ] Classical house and a group of 6 soldiers in that style
- [ ] Outline method in Godot (inverted hull or post-process) that matches the Blender render

## Open design questions
All 10 design topics were closed with José on 2026-12-08 (see `DESIGN.md`). Still open: the final game name ("Ages" is the working name).
