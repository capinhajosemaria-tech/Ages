# Changelog

## Alpha 0.2.10 — 2026-12-25
The whole game looked over before José plays it: sounds, logo, fire, and the small silly things. The rules and numbers of battle and village are the same, and saves of 0.2.9 open.

Sounds
- **No sound effect was ever heard in the .exe**, in any version: the finished game could not find the files. Now it can, and a test watches over it.
- The effects are real recordings, from the free game 0 A.D. and from Kenney (see Credits): bows, slings, spears, arrows in shields and in the ground, men falling, the ram, a gate breaking, war horns.
- The village has its own: birds, wind, waves, rain, a fire, the hearth, axes, hammers and picks, and a sound when something is built, trained or learned. The farther from the camera, the quieter.
- Blows no longer drown under the music, and many at once never crackle. Moving the Sound effects slider plays one, to judge by.
- The music of the threat goes round without a click or a gap. It stops when the raiders have gone, and plays in a village loaded while they are on their way.

Look
- José's logo on the main menu, on the loading screens, between screens, when the game starts and on the .exe.
- Flames have tongues instead of round soft blobs.
- The game opens in a maximised window; before, it could be larger than a laptop's screen.

Fixed
- After "Play again", the footsteps of the battle before went on under the new one.
- A War Camp with every button grey did not say why. Now it does.
- New village did not say that it takes the place of the one that saved itself.
- The Shaman's card was as tall as the window for its first moments.
- "The last raft waits for you" stayed behind the result of the battle.
- "1 people joined the village", and other words that were wrong or out of date.

## Alpha 0.2.9 — 2026-12-25
The Chieftain, his orders, fire, and the last battle of the Tribal age. Village saves from before don't open.

- The Chieftain walks at the head of the first band, in his own armour, the hardest man on the field. You choose what he does there [V]: a War Cry that heartens every band near him, or a Charge from afar. He can stay at home. If he falls he is gone, and the village grieves.
- His fire [C]: three orders, one at a time, four minutes each. The Great Hunt brings more food and hides, Call to Arms trains warriors in half the time for half the goods, Raise the Beams builds almost twice as fast. Each has its price.
- Fire: in a village of seven houses or more a hut can catch fire, and it leaps to what stands too near. A well close by puts it out; without one, call everybody to it and the work stops meanwhile. It never comes right after a raid.
- The last battle: with Copper Lore learned, the Village of the red shields is found on your own shore, behind its stakes. Beating it ends the age with a painting, and the village lives on.
- Before a camp is attacked you see a painting of it, your warriors and theirs.
- The Shaman has a word on fire and on the orders.

Tried by letting the computer play: four ways of running a village for 36 minutes, and the last battle 48 times. 12 warriors lose it, 16 make it a close fight, 20 or more nearly always win.

## Alpha 0.2.8 — 2026-12-25
The elders learn, and three kinds of warriors. Village saves from before don't open.

- The Elders' Fire: two elders sit down and think. The tree of the Tribal age [F] has nine things to learn: Stone Working, Storage Pits, Wells, Spears, Palisade, Slings, Tracking, Lookouts, and Copper Lore, which ends the age. Learning costs only time; each thing asks something of the village first (stone found, a quarry at work, 15 people...). What was begun is not lost when they turn to another.
- The build bar only shows what the village knows how to build, and gives up names and prices when it has no room.
- New buildings: Provision Shelter (more room in the stores), Well (morale), Watch Tower (sees far, and raiders are known two minutes earlier), Palisade (the battle for the village is fought behind stakes with one gap).
- The War Camp trains Spear Warriors, Slingers and Hunters, each for its own goods. [V] shows the bands; a band can lay down its weapons.
- A hunting camp of the raiders lies in the south-east. Beating it opens Tracking.
- The Shaman's first steps now lead through the fire, the grey rock, the quarry and the spears.

Fixed:
- The ring of the Shaman's light could stand where a click a hair beside it built nothing.
- A site that only waits for the two builders said "Nobody free to build it" in red while hands were idle. Now it waits calmly for its turn.
- In a wide window the Shaman's card lay over the bar at the top when a War Camp was picked.

What lay in the way in a battle (José: "menu tapa coisas importantes"):

- Start battle was a big sheet over the ground where the men are to be placed. Now it is the button with one line of words over it, in every battle, and a click right beside it places the men there. In the simulator "Save battle" opens the field for the name only when it is wanted.
- Since 0.1.20 the ring on a group you attack was filled with pale paper and lay over the men in it. Now it is only the ring, on the ground and under them. The same for the ring where a group is headed; groups that are not chosen show it faintly, in place of a plain green circle.
- The arrow of the Shaman's light covered part of the button next to Start battle. It looks for a free side now, and the tests look at it for every card.

## Alpha 0.2.7 — 2026-12-25
The economy (José's answers of this night). Village saves from before don't open.

- Four goods: food, wood, stone and hides. Gatherers bring hides with the game, a new Quarry breaks stone beside a deposit the scout has found.
- The stores have a limit. When they are full people live on what was just brought in, and the rest is lost. A little of the food goes bad.
- Morale, 0 to 100: food, warm hides, homes with a road, battles won and lost. It sets how well people work, whether families come, and at the worst people leave. Rest the mouse on the sun to see why it moves.
- The stores [G]: what comes in, goes out and is lost, and how many places of work stand empty.
- Raids: a small band of 5 at 15 minutes, the great raid of 20 at half an hour, then smaller ones that slowly grow. Bands of warriors hold up to 8 men, 4 trained at a time, and at most 55% of the people bear arms.
- Speeds 1×, 2× and 4×. The Shaman has four new tips: stone, full stores, no hides, low spirits.

Found by letting four kinds of player play 36 minutes by themselves (tools/village_probe.gd), and fixed: a village with most men under arms put everybody else to gathering for ever and never cut wood again.

## Alpha 0.2.6 — 2026-12-25
Roads and building (José's answers of this night), and a clean-up of the village's code.

- Roads: hold the button and draw one, bends and all. Clicking from point to point still works. No roads into the unknown.
- Houses turn: T turns the one in hand by an eighth, and also one that stands already (or "Turn it" on its panel). Beside a road they keep to its edge however they are turned.
- A house may stand without a road, but it goes up and works at half pace.
- Builders: free people raise the houses, two at first, up to a third of the village. More builders, faster work. "Build this first" and "Work here first" send hands to one place before the others.
- Pulling down gives back half of what it cost.

Fixed:
- A loaded village had forgotten the land the scout had walked over; only that round the houses came back.
- Two screen tests failed now and then because a change of screen was still going on.

Inside: the village's rules are in layers like the battle's (city_state, city_build, city_work, city_army, city_sim), its sheets and tags have files of their own, and roads, land and people are only looked at again when something changed.

## Alpha 0.2.5.9 — 2026-12-25
The story begins, and the Shaman teaches (José: "melhoria de tutorial"). This version also holds everything else made on this day: 0.2.5.5, 0.2.5.7, 0.2.5.8 and new trees.

Story Mode is open:
- Three paintings in which the Shaman tells how the tribe lost its home, a battle at a ford, three paintings of the crossing and the new shore, and then the village begins. All of it can be skipped, and Esc in the battle leads back to the main menu. Who loses the ford may try again or go on: the story then tells it differently.
- The battle: two bands of spears hold the only ford while the families leave on three rafts. The enemy comes in small waves, one thing to learn in each: a line on Hold, slingers who keep out of reach, and last the whole war band.
- Continue in the main menu opens the village saved last.

The lessons:
- Small cards with the Shaman's portrait, one thing at a time: two short sentences, what to do with its key, a tick when it is done. The right button is lit and the right place on the ground has a gold ring. She waits for as long as it takes, explains more to who gets stuck, and leaves out what the player has already done.
- 17 cards at the ford. In a new village 10 cards take the place of the sheet full of words: looking round, road, food, wood, faster days, hut, scout, war camp, first warriors.
- After that she speaks only when something goes wrong: an empty store, a house without a road, a felled wood, idle hands, boats on the water and no spears.
- Tips in Settings turns her off. Whoever knows the first steps is not taught them again.

Trees (José: "As árvores estão uma merda"):
- Every oak, pine, birch and bush made again, close to his reference picture: real leaves in loose sprays on branches, firs with drooping boughs and a trunk that shows, white birches with dark marks and often two trunks.
- They are lit by the round shape of the whole crown, and each spray moves in the wind. The woods of the village have more trees that turned and more difference in size.
- Leafy trees and bushes have as many triangles as before or fewer, pines about a third more. On Low the village took about a fifth longer to draw in the cloud test.

Fixed:
- Since 0.2.4.2 something unseen lay over the middle of every screen, also of the main menu, and took the clicks on the buttons there.
- Since 0.1.15 the last men of a beaten enemy group, told to leave the field, were called back a second later and walked to and fro until the end of the battle.

For testing: tests/apprentice.gd plays by doing only what the cards and the light say; tools/story_shot.gd photographs paintings and cards; tests/screens/screens_story.gd goes through the story with the mouse, and every screen now checks that the mouse reaches every button.

## Alpha 0.2.5.8 — 2026-12-25
The interface polished, and every screen gone through for problems.

Village:
- Bars, building panel and sheets in the look of the menus. Costs stand under each building and turn red when you can't pay. Resting on a number explains it.
- The scout has a button (it was key B only). Clicking a bandit camp first shows your warriors, the bandits and the loot, and asks.
- News comes in a list on the left; one about a place takes you there when clicked. The raid has a clock.
- A building shows its work or training as a bar and its workers as figures. Pull down and New village ask before they do it.

Battle:
- A bar at the top compares the men of the two sides, and says when it is paused or slow.
- A group's card glows red when it is hit. Double click a card, or press its number twice, to go to the group.
- Tags over groups make room for one another when groups stand close together.

Settings: Interface size (90 to 120%), Camera speed, Move at the window's edge, Frames per second, and a list of all the controls.

Fixed:
- Closing the game during the battle at a camp left the warriors away for ever.
- Battles at a camp spoke of raiders and of the village.
- Esc needed two presses when a tooltip was open.
- A change of screen asked for during a transition was lost.
- The morale bar over a picked group looked a third full when it was full.
- The village counted warriors in training as if they could fight; it now says how many are in training.
- In Troop stats red meant both "best" and "changed"; the best is now green.
- 2x and 3x had the same picture; the victory banner had a pink edge.

## Alpha 0.2.5.7 — 2026-12-25
The men of a battle move like men, for the same cost as before (José: "melhoria de animações nas batalhas", "otimização de jogo"). No rule or number of the battle changed.
- Blows: a man draws back before he strikes, lands the blow at once, holds it a moment and takes it back slowly. Spears have three blows (at the chest, over the shoulder, low), slingers whirl faster before they let go, hunters draw the string to the cheek.
- Whoever is struck gives way before the blow, forwards or backwards. Whoever stops one lifts his shield. The whole man no longer blinks white.
- The dying go down on their knees first, then fall on their back, face or side, away from the blow. Shield and weapon fall beside them, where shields used to float over the bodies.
- Charging men run, with long strides and their body forward. Men who give ground step backwards. Men who wait shift their weight and look about.
- The winners cheer, each in his own time.
- The Bronze Age troops, still of plain pieces, got the same movements in a simpler form.
- Stones, arrows and their streaks have a new shape and turn with their flight.
- Order arrows lie on the ground under the men, and show faintly through whatever stands in front. Fix: they were drawn out into tall red spikes where a route crossed a wall or a gate.
- Fix: the dust of a battle had square edges.
- Speed (measured in the cloud against 0.2.5.5): the marks on the ground take about 30% less time; the men take the same as before, with far more movement; however many missiles fly, they are three things to draw instead of up to three each. The interface was not touched.
- For testing: tools/battle_film.gd films a battle frame by frame, tools/troop_look.gd shows every movement phase by phase, tools/scene_profile.gd says what each part of a frame costs, tests/test_motion.gd checks the movements.

## Alpha 0.2.5.5 — 2026-12-25
Everything there is to see, made over (José: "melhorar os gráficos em tudo. TUDO").

To look at (no rule of the game changed):
- Woods: groves of gold and rust among the green, tall pines with bare trunks, golden and red bushes, big mossy boulders. Leaves fall and lie under the trees that have turned.
- Land: warmer, calmer meadow; gusts run over the grass in waves; the beach fades into straw and has ripples, a tide line, shells and driftwood; cliffs are beds of rock with joints and moss instead of one stretched picture, and they go on past the edge of a battle map.
- Light: warmer sun, deeper and cooler shade, haze that is warm towards the sun. On High the sun shows in the air and light bounces.
- Banners are cloths that move in the wind, with a sun painted on them: one for each group in battle, and on the village, the hall and the walls.
- Soldiers: every man has his own skin, hair and fur, and keeps them.
- Battles: dust under running feet, splashes in the ford, a flash for a blow, sparks when a shield stops it, clods where missiles land, and arrows that stay in the ground.
- Village: its people walk the roads between huts, camps and trees, carry wood home and sleep at night. The warriors at the war camp are the ones from the battles.
- Showers now and then in the village: grey light, rain, puddles on the roads (data/common/day.json, "weather"; off with Day and night off).
- The unknown land lies under soft billows, and no tree sticks out of it.
- All that is heavy follows Low, Medium and High (data/common/graphics.json).
- The scout runs like a man, ruins are a ring of old stones, and a bandit camp has tents behind stakes; its fire goes out once it is cleared.

## Alpha 0.2.5.4 — 2026-12-25
A scout walks the unknown land and finds what is there.
- Scout (key B, then click where he goes): one hunter who shows the fog as he walks. He can't go on the water, and he needs dry land all the way.
- Ruins: when the scout reaches them, their treasure comes home at once (wood and food).
- Bandit camps: the scout finds a camp that guards a stone deposit. Click it to send the warriors you have: a battle at the camp, then the camp is cleared and its loot comes home. Stone is not a good yet: the deposit is only marked as cleared.
- Saves: the village keeps its format (2). Old saves open, with the scout at the village and no sites found.
- Not yet: more sites, sectors of the far land, Stone as a good.

## Alpha 0.2.5.2 — 2026-12-25
A round for José's PC: how much is drawn can be chosen, and every screen is tested by itself.
- Settings: Graphics has three qualities, Low, Medium and High, in place of the switch Performance graphics. High is the look of 0.2.5.1. Medium looks nearly the same for clearly less work. Low is for a slow PC: the land is drawn at three quarters of the size and sharpened (menus and letters stay sharp), simpler shadows, no lit windows, less grass, one bank of mist.
- The first time, the game chooses: Low for graphics built into the processor, Medium for a graphics card. Whoever had Performance graphics on gets Low.
- The quality changes at once, also in the middle of a battle or in the village: Settings is now in the simulator, in the village's menu and in the menu of a raid. Only more grass waits for the next battle or village.
- Fix: a group split or joined in battle had no tag over it, and an error went by unseen.
- Fix: Esc with Troop stats open over the simulator threw you out to the main menu.
- Fix: with a battle waiting, "To the field" hung off the edge of the simulator.
- Fix: with eight groups the last card was under the order bar and off the screen. Many cards are now smaller.
- Tests: tests/run_screens.gd opens every screen, battle, map, sheet and the raid there and back, presses the buttons and keys, changes the quality in the middle, and looks whether anything hangs over the edge in three shapes of window.

## Alpha 0.2.5.1 — 2026-12-24
Everything of the day in one game: the siege, the lighter battles, the new menus, the light of day and night, and the big map with its fog.
- The unknown land lies under drifting banks of mist with torn edges, pale by day, rosy at sunset and dark blue at night. It covers trees and sea too.
- The big map costs about as much to draw as the small one did: what is under the mist or out of sight is not drawn.
- Fix: a loaded village forgot the land round its outer houses.
- Fix: a battle fought after the village would have had its grass hidden by the village's fog.

## Alpha 0.2.5 — 2026-12-24
The whole village map is now 900 m a side, and the player only sees the part around the village.
- Fog: the start and each new house show the ground round them; the rest is mist, on the ground and on the grass. Nothing can be built in the fog ("Beyond the known land").
- Grass grows only near the village, so the far land stays light to draw.
- Saves: the village keeps its format (2). A save from 0.2.2 or 0.2.3 still opens, and the new map is the same village on a bigger land.
- Not yet: scout, encounters in the fog, far sectors.

## Alpha 0.2.4.3 — 2026-12-24
Light, day and night, and richer buildings (zé, 2026-12-24). No rule of battle or village changed.
- Day and night. In the village a day lasts 9 minutes at normal speed, a bit over a quarter of it night: the sun rises in the east, shadows turn and grow long, the sky goes gold, violet and blue, then the moon and the stars come out. A sundial at the top left shows the hour. Pausing stops the sun; saves keep the hour.
- Fires, torches, doorways and windows light up as the day fades, with real light on what stands round them, moving flames, sparks and smoke.
- A painted sky with drifting clouds, whose shadows cross the land. The water mirrors the sky.
- Every battle has its hour: First Blood in the morning, Vale Defense and Siege towards sunset, Hold the Fort at night. The Combat Simulator has a new choice, Hour (the map's own, dawn, day, dusk, night). A raid on the village is fought at the hour it comes.
- The five buildings made again with far more in them: torches, carved posts, painted shields, cooking pots, drying racks, woven fences, gardens, skins over the doors. Huts come in three kinds. A building going up shows its posts first, then its walls and roof.
- Battle maps: brands and banners on the fort, fires on its towers, richer huts and hall.
- Meadows with clover, dry patches and bare soil; fuller trees; birds and butterflies by day, fireflies by night.
- Settings: Day and night can be turned off (then it is always afternoon). Performance graphics also lights fewer lamps.
- Fix: small trees no longer grow through the walk on the fort's walls.

## Alpha 0.2.4.2 — 2026-12-24
Menus, transitions and animations made over (zé, 2026-12-24). How battles and the village play is untouched.
- Main menu: carved names over the painting instead of a stack of plaques, for the mouse or the arrow keys, each with a line on what it is. The painting lives: the sea ripples, clouds drift, the camp fire flickers and throws sparks, and the picture leans a little after the mouse. Credits is open.
- Between screens, seven layers of earth, one for each age, close over the old screen and part on the new one. No more cuts.
- Combat Simulator fills the window: a card for each battle with a picture of its real map, a briefing with both armies, and control, difficulty and To the field always at hand. The sandbox table is larger and easier to read.
- Loading screen: the painting in its frame comes slowly closer, over the same scene out of focus.
- In battle the interface slides in from the edges while the camera comes down behind your army, and the name of the battle crosses the field. Panels slide in and out, and an ability gives a beat when it is ready again.
- End of a battle: the field darkens, the banner comes down and the numbers run up, with the time the battle took.
- Settings: real switches, and Menu animations to turn all the movement off.
- New lettering everywhere (Cinzel and Alegreya Sans), larger and with figures of one width. Every button answers the mouse. The village gets both too; its own screens are for a later round.

## Alpha 0.2.4.1 — 2026-12-24
Quality of battles (zé, 2026-12-24): lighter to compute, and rid of what a hunt with random battles found. No number of any troop changed.
- Big battles cost about 35 to 50% less to compute, and the short stops when the enemy makes its plan went from about 75 to 19 ms on the test machine. This part changes no battle: the eight recorded ones ended the same, man by man (tools/sim_hash.gd).
- Fix: a man struck twice in the same instant was counted dead twice, in the losses and in the morale of his group.
- Fix: the fort had a yard behind the hall shut in by the stairs; groups set down there never came out. The stairs and two huts moved a little.
- Fix: men standing by a field wall or a fence could walk into it for ever.
- Fix: spears sent at men on the wall stopped at its foot, and deep groups stopped half way up the stairs. Now they go on until they meet.
- Fix: a group sent up a cliff nobody can climb marched its banner through the rock. It goes as near as it can.
- Fix: Encircle with a shut gate in the way breaks the gate down first, as Attack does.
- Fix: the reserve of a fort no longer runs up behind the shut gate to be shot by slingers outside.
- Fix: a column turning about at the foot of the fort, or groups joined (J) round it, could get their places on the wall or in the yard behind the shut gate, and push against the stones for ever. Men inside and outside a shut gate now join apart.
- Fix: in the sandbox melee troops really stand in the front row, missile troops behind.
- The enemy storms a fort with all its melee troops at once when the gate is down, instead of in waves with a reserve (zé, 2026-12-24). On other maps it attacks as before.
- Tools: tools/bug_hunt.gd (random battles, watched for men stuck, in walls or miscounted) and tools/sim_profile.gd (where a step spends its time).

## Alpha 0.2.4 — 2026-12-24
Siege rules for the fort (zé, 2026-12-24). The other battle maps play exactly as before.
- The fort on the Siege map is new: its walls are thick, with a walk about four metres wide behind the parapet where men stand and fight, and four stairs up from the yard.
- Only the defenders open and shut the gate: the button over it, or [O], with a group of theirs nearby. An open gate lets the enemy in too, and it can't be shut on somebody standing in it.
- Battering Ram: a crew of 8 under a roof of hides that stops most missiles from the front and above. Click the gate with it picked. A full crew needs about 40 seconds; spears can hack at the gate too, about three times slower. It is in the troop list of the simulator.
- Men on a wall: click the wall and they climb the stairs and line the parapet, which stops half of the missiles. Hand to hand, only men on the same level reach each other.
- The enemy knows all this. Defending, it puts missile troops on the walls, keeps melee troops behind the gate, and comes out for a ram that is left alone. Attacking, it brings the ram up under cover of its slingers and storms in when the gate falls.
- Siege has its ram and a garrison on the walls. New scenario, Hold the Fort: the fort is yours. On the Siege map in the sandbox, choose that the enemy attacks and you get the fort.
- New models in the painted look: ramparts, stairs, a gate with leaves that swing and fall, the ram.

## Alpha 0.2.3 — 2026-12-23
The eleven battle maps in the same painted look as the village. The rules of battle are untouched.
- Painted ground: meadow, wood floor up to the exact edge of each wood, earth on steep slopes, sandy banks, bare rock only on cliffs (where nobody walks). A thin line still follows every metre of height.
- Flowing water with foam and reeds, grass that moves, near and far trees, flowers and boulders.
- New models: log bridges with a road leading to them, thatched huts and a stone hall, dry stone walls, palisades, and the fort with its towers and gate.
- The land goes on past the edge of the map into mist, with a pale line where the battlefield ends. Trees out there step aside when the camera backs into them.

## Alpha 0.2.2 — 2026-12-23
The village map made again from zé's Gemini pictures. Villages saved in 0.2.1 do not open: the shore changed.
- Ground, sand, woods, roads and yards painted with his textures; clear water with waves on the shore; the coast curves.
- Trees, bushes, ferns, flowers, reeds, rocks and thousands of tufts of grass that move in the wind.
- Chieftain's Hut, Hut, Gatherers' Camp, Woodcutter and War Camp as detailed models, with smoke, props and trodden yards.
- Warmer light, soft shade in the corners, fires that glow. Performance graphics in Settings makes all of it lighter.
- The frames per second show in the top left corner of the village.

## Alpha 0.2.1 — 2026-12-23
The first piece of the city: The Village, on the main menu. Build, feed, train, fight, and live with what comes of it.
- The land is the starting area of zé's sketch (the bay and its beaches, the river mouth, the big northern forest, the wooded peninsula), at a smaller size for now.
- Roads: free, drawn from point to point; they join and cross by themselves. Buildings stand beside a road, door to it, and work only when the road leads to the Chieftain's Hut.
- Four buildings in blocks with outlines: Hut, Gatherers' Camp, Woodcutter, War Camp. Food and wood come from the trees around: a woodcutter really fells them, they grow back slowly, and gatherers make less where few are left.
- People: families come while there is a free home and food to spare, and leave when there is none. They fill the work by themselves, food first. A tag over each building in trouble says what is wrong.
- The War Camp trains Spear Warriors in groups of 4, up to 3 groups. They leave their work but still eat.
- One raid, about 9 minutes in, with a sign and then a countdown. It opens a battle in the fields outside the village with the warriors you trained. The dead stay dead; you win the raiders' stores, or lose part of yours and a hut.
- Pause and three speeds, a free camera (WASD or the edge of the window, Q/E, wheel; it looks lower as it comes closer), save, load and autosave.

## Alpha 0.1.29 — 2026-12-23
Cleanup: nothing changes in how the game plays. Seven recorded battles end exactly as before, man by man (tools/sim_hash.gd).
- Big battles cost about 40% less to compute (96 against 96 men: from about 19 ms to 11–12 ms a step on the test machine), so there is more room for frames.
- Gone from the code: groups that broke, ran and rallied, and counting arrows and stones. Neither has been in the game since 0.1.15 and 0.1.23.
- The biggest scripts are split in layers of under 700 lines: the battle rules (battle_state, battle_formation, battle_combat, battle_orders, battle_sim), the AI (moves, defence, attack), the terrain and the battle screen.
- New checks: every name in the data files (troops, abilities, gear, resources, maps) must exist, in all seven ages.

## Alpha 0.1.28 — 2026-12-23
Combat polish: closes the list from zé's playtests of 0.1.26 and 0.1.27.
- zé's own numbers are the game's numbers now (his file of 2026-12-11), with what he settled afterwards: a group never fights below 40% strength, a critical shot does ×3, and Shield Wall holds 8 s and then rests 4 s. Numbers saved earlier on the Unit stats screen are put aside in stats-before-0.1.28.json, so they don't hide the new ones.
- Join [J]: the groups you picked become one group, one per kind of troop (melee in front, missile troops behind).
- Line and Column: once near, every man walks straight to the place nearest him.
- Encircle: men keep to one way round and fight freely once they are in place; a bigger group really closes the ring.
- New music (Gemini, zé's picks): the theme on the main menu; in battle three tracks in one endless loop that hands over on the bar line. While you deploy the music is muffled; a drum roll opens the battle. Victory and defeat have their own endings.
- Loading screen with a different painted scene and tip each time. Big maps load two to three times faster, and the simulator opens at once.
- Starting camera: low, behind your army, looking at the enemy. The camera now rides over hills.
- Order arrows: bigger, and they follow the way the group will really walk (over the bridge, round the ring). The Volley circle is quieter.
- Troop Stats on the main menu: every troop side by side with its DPS; the panel in battle [I] shows the same for the troops on the field.
- Settings on the main menu: music volume, full screen, Performance graphics.
- A group that fights badly says so on its card ("Fights at 62%"). A red ring and a line of text warn you when a flank opens.
- AI: on open ground its line is as wide as yours; it no longer charges into a line on Hold; its men no longer stand on steep valley walls.
- Fix: colours. The grass came out mint green and washed out; it now looks as it was painted.

## Alpha 0.1.27 — 2026-12-11
- zé's three combat tracks: the new mix of Ages_01 (also the main-menu theme), Ages_02 and Ages_03. Each battle you start plays the next one, never the same twice in a row; the change waits for the end of the bar.
- New background on the battle simulator screen: the battle on the hill.

## Alpha 0.1.26 — 2026-12-10
- Test mode. On the battle screen, Control: You vs AI, You command both (pick and order either army; click a group of the other army to attack it) or AI vs AI (you watch). Difficulty: Even, AI a bit weaker (the red army's blows and shots at 80%) or AI weaker (65%).
- Unit stats screen (button on the battle screen): every number of every troop, ability (Charge, Volley, Shield Wall…) and combat rule. Your numbers show in red beside the game's; Save keeps them on your PC and they apply from the next battle; Reset this / Reset all; Export writes Strata-stats.json to the Desktop to send to Claude, who makes them the game's numbers.
- Bad North melee: when groups clash the line breaks up and every man goes for the nearest free foe; with no foe near he walks back to his place and the group re-forms. Hold calls them back at once. Shield Wall, Hold and missile troops keep their places.
- Fix: a Shield Wall broke the moment an enemy reached it (it went to attack). It now stands and fights in place.
- Fix: the AI ran from the field as the battle began when your army was much bigger. It now leaves only after losing half its men.
- Bad North slow motion: the battle slows while you pick a group or aim an ability, and runs on when the order is given.
- Aiming an ability rings the enemy groups in reach in gold (others faintly) and shows the reach round your group; Volley shows where it lands under the cursor.
- Order arrows on the ground: wider, more saturated, still see-through, pulsing gently. Arrows and stones in flight: bigger, pale and with a streak behind.
- Test figures: human proportions, the whole man in his army's colour, a shade per troop, each with his own weapon and arms. Final art later.
- Esc steps back (armed order, selection) and then opens the battle menu; the battle waits while it is open.
- No troop numbers were changed. What the tests showed (for you to tune in Unit stats): one spear group attacking another of the same size ends close (about 7 dead each side); a Shield Wall now wins clearly against a frontal attack (5 lost against 9); a Charge into a group on Hold is suicide (the attackers all die, the defenders lose 3) because each charging man takes a counter blow of brace_counter × defensive_brace (0.8 × 1.5 of the defender's damage, and × Shield Wall brace 1.5 more).

## Alpha 0.1.25 — 2026-12-09
- Main menu: the game now opens on a title screen with the painted island of stacked ages at sunset. On the left: STRATA, then Story Mode (locked, "Coming soon"), Combat Simulator, Settings and Credits (locked for now) and Quit. Version in the bottom-right corner.
- Combat Simulator opens the scenarios/sandbox screen as before; its new Main Menu button goes back.
- zé's theme is now the title music: it starts on the main menu and keeps playing into the simulator ([N] still mutes it).

## Alpha 0.1.24 — 2026-12-09
- zé's five simulator maps replace the old maps and scenarios (they become mission maps later). Sizes: small ~120 m, medium ~170 m, large ~240 m. Your side is always south.
  - First Blood (small, you attack): a winding river with one wooden bridge, a long low hill on your bank, woods and two hills on theirs. Replaces the provisional First Blood of 0.1.23.
  - Vale Defense (small, you defend): a winding valley between cliffs; the wooded high ground above is out of reach for everyone, also while deploying.
  - Over the River (medium, you attack): a long river with two bridges far apart, hills and woods on both banks.
  - War (large, either side attacks): a mountain corner nobody can climb, a long hill along the north edge, wooded hills on both flanks.
  - Siege (large, you attack): a walled fort with five towers and a shut gate on a rise, ringed by woods. Siege rules come later, so nobody gets in yet; in the scenario part of the garrison waits outside the gate and their missile troops shoot from inside.
- One ready-made scenario per map, armies in formation. Scenario cards show the map size.
- Rivers can bend (winding river, bridges follow it).
- The camera zooms out further on big maps.
- Tool: tools/map_preview.gd draws every map from above with the scenario armies.
- The old test maps stay for the tests and for battles you saved in the sandbox.

## Alpha 0.1.23 — 2026-12-09
- Blows kill. Warriors kill in 3–4 blows, hunters in 2–3 arrows, slingers in about 4 stones; missile troops fighting hand to hand need about twice the blows. Each blow from the front can be blocked (20%, 35% with a shield, which also catches 40% of missiles); a blow from the side or behind is never blocked. Any blow that lands can be a critical (10%): most of a man's life, and a hunter's arrow kills outright. Swings are a little slower so a battle still lasts a few minutes. Same for the Bronze Age troops.
- Missile troops never run out of ammunition.
- Shield Wall: blocks 90% of missiles and 55% of blows from the front, holds as long as the men stand, and breaks as soon as the group is told to move.
- New orders: Advance [Z] (each group marches on the nearest enemy and attacks; missile troops stop in range and shoot), Retreat [R] (run 12 m back and face the enemy), Encircle [B] replaces Flank (the men spread round the enemy group in a ring, close to it, and strike from every side), Hold [H] (defensive stance: wait for the enemy to come). The Rank button is gone.
- With no orders: melee groups go for an enemy within 3 m; missile troops shoot anything in range and fight hand to hand what reaches them.
- Groups flow like water: every man speeds up and slows down smoothly, eases into his place, is pushed gently off friends that crowd him and keeps pace with the men round him, instead of shaking his way along in a blob.
- One cursor, the plain arrow, everywhere.
- Enemy AI attacks like an army: melee in front matched to the width of your line, missile troops behind; it stops 6–15 m from you (just outside your missile range when there is room), then a first wave charges while its missile troops shoot, and the rest come in a few seconds later or when needed. Aggressive AI marches faster, goes straight in with everyone, and spreads its missile troops round you. The AI no longer climbs the steep valley walls.
- New scenario First Blood: a small first fight on the Farmstead map to learn holding a line, using missile troops and hitting from the side.
- Music: zé's combat mix of the theme.

## Alpha 0.1.22 — 2026-12-09
- Formations like Total War: a group squeezes onto a bridge or through a gap (narrower and deeper, nobody steps in the water) and opens out to its own width on the far side.
- A standing group told to face the other way turns about where it stands (the back rank becomes the front) instead of wheeling the whole block round.
- After a fight a group closes its ranks where its men now stand, facing the nearest enemy, instead of walking back to where its line used to be.
- Two of your groups sent to the same place slide apart and stand side by side instead of mixing their ranks.
- Ranks stay closed on the march: a group slows down smoothly while its men catch up instead of stopping in jerks.
- Better routes: groups keep to the middle of a pass or a bridge approach and keep a metre of room at corners, so the outer men don't snag on rocks, walls or cliff edges.
- Men fight man to man: each keeps his foe while both stand, instead of spreading blows thinly along the enemy line.
- A group on guard meets an enemy coming at it standing and braced, instead of running out to meet it.
- Balance (measured with AI against AI, hundreds of battles): the player's side no longer gets the first blow in every exchange; a standing line strikes 2.5% harder (was 25%); Defend no longer softens melee blows, and its one-man-per-man front only works when the line closes a narrow place (both ends against water, cliffs, walls or the map edge); a braced line's counter to a charge is a little weaker; morale costs less per death and a shaken group still fights at 70% at worst. Even fight, line against line in the open: about 50/50 (was 100/0).
- Enemy AI: it no longer charges a line that stands braced to meet it; a defending group pushed off its post fights where it stands instead of walking back while struck; it no longer splits a post in half to chase a group that is already fighting.

## Alpha 0.1.21 — 2026-12-09
- Bars and menus redrawn so nothing sits on a frame. Every icon is trimmed of its empty margin and centred in its tile's window, all the same size. Shortcut keys moved off the tile corners onto a small badge beside the name underneath. Ability tiles are the same size as the orders and now show their name.
- Thinner frames (smaller copies of the Gemini art) on the top and bottom bars, the group cards, the text buttons and the troop plates, with text and bars kept clear of the frame.
- Setup screen: scenario names stay on the parchment; the sandbox table uses plain fields for the drop-downs and the whole screen fits without the logo.

## Alpha 0.1.20 — 2026-12-09
- Second Gemini kit in battle: thin-framed tiles so every order icon sits wholly inside its frame, new icons (split, rank, stats, armies, rapid fire, aimed shot, volley, hide, fall back, fury, music, menu), wide stone plaques for text buttons, ornate top bar, roster cards with troop icon and rank badge, portraits of the selected group, plates over troops with a state glyph (surrounded, flanked, shaken, out of ammo), victory and defeat banners.
- Mouse cursors for select, move, attack and draw, and rings on the ground under where the selected group goes or whom it attacks.
- Setup screen: scenario cards with a picture of the battle, icons for the AI styles and tabs.
- The attacking AI fights like an army: it marches at a steady pace behind one guide point, groups that fall behind close up instead of walking back to their mark, and nobody gets stuck behind a field wall or hut. When close it skirmishes briefly, then each melee group takes on its own opposite number; a group goes round an open end to hit the flank; a small reserve waits behind the middle and joins where it is needed.
- No more spinning: men keep their place in the formation while it moves and only swap places when the group really turns; a line faces where it is going, and a man taking a short step back doesn't turn round.

## Alpha 0.1.19 — 2026-12-09
- New look, painted from zé's Gemini art: carved stone tiles and bars, parchment menus in a stone frame, ink icons for the orders and speeds. Text is dark ink on parchment, cream with a dark outline on stone, in a serif font, and bigger everywhere.
- Battle screen laid out anew. Top: clock, speed, stats, general advance, armies, and men left on each side. Left: a card for each of your groups (its number key, men and morale bars, state); click it to pick the group. Bottom: the selected group, and the orders with icon, name and key; abilities beside them with their cooldown. Bottom right: a round map in a stone ring with the ground, every soldier and where the camera looks; click or drag on it to move the camera.
- Setup screen (Scenarios and Sandbox) on parchment with stone buttons; the chosen button glows.

## Alpha 0.1.18 — 2026-12-09
- The game is called Strata: new name, window and exe icon, and the logo on the setup screen over the sunset backdrop. Menus use the logo's colours (dark plum, terracotta, sand) and see-through panels.
- Real bridges: a narrow wooden deck over deep water, about four men wide, crossed at full speed and without the wading penalty.
- Obstacles: rock outcrops, dry-stone walls, palisades and huts. Nobody walks through them; routes go round.
- New and revised maps. Old Bridge (defend): one bridge in the middle and one ford far to the east, a flat-topped hill over the bridge and a walled farm by the ford. Farmstead (open battle): field walls, a walled hamlet, a broad flat hill and a rocky knoll. Hill Fort: a much bigger flat top with a palisade and two gates. River Crossing: one bridge and one ford instead of two fords. A few boulders in The Valley. Fords leaves the menu.
- Scenarios: six ready-made battles with both armies laid out in formation (Hold the Bridge, The Throat, Farmstead Clash, Storm the Hill Fort, Force the Crossing, Bronze Raid).
- Sandbox: the free setup as before; while deploying, place both armies and press Save battle to keep it under Scenarios > Your battles (delete with ✕).
- Music: zé's theme plays in a loop. Music On/Off button at the top right (also N); the choice is remembered.
- Melee keeps its shape in the open: a formation that attacks stops where the two front ranks meet instead of walking its middle into the enemy's; men fight only foes a few steps from their place, and the rear ranks wait in rank instead of heaping up (on a bridge it is still a tight, slow press).
- Nobody stands in the water beside a bridge or steps past its deck.
- Smooth movement at any speed: men are drawn between their last two positions, so slow motion no longer stutters.
- The attacking AI no longer walks off to its own map corner (its column was placed behind the army's middle, which pulled the middle back every time). It marches in line and goes into column only in a really narrow way; it sends at most one small party at missile troops up high, and only when the main body has closed up. A defender set down by its own edge moves up to better ground. Flank goes less wide round.
- The defending AI also watches river crossings nobody is heading for yet, and keeps its missile troops behind the crossings the enemy is really coming to.

## Alpha 0.1.17 — 2026-12-09
- The defending AI reads the ground. On each way the enemy can come in, it finds the narrowest place near its position (the top of a causeway, a gap between cliffs, the mouth of a ford) and closes it with a melee line exactly as wide as the gap. A second group backs it up in a narrow place or extends the line in a wide one. At a river it stands on its own bank, square across the ford, facing the water.
- Its missile troops take the highest ground behind the line with the gap in range, spread so they don't stand on each other.
- Attacking missile troops climb to the highest spot in range when they step up to shoot.

## Alpha 0.1.16 — 2026-12-09
- The attacking AI marches as one army. Its melee groups walk side by side in line at the front with the missile troops a little behind, all at the pace of the slowest. They go through fords and narrow ways in column and open out again after. Near you it halts for a while to draw you out (not when Aggressive or much stronger), and then its melee troops charge while the missile troops shoot. A group of yours that comes over gets attacked.
- Routes keep to flat ground: troops go round a slope instead of up it.
- The Valley's walls are cliffs nobody can climb. You can still place troops on the rim while deploying, and the AI no longer sends anyone at troops it can't reach.
- Defending pays again. Without routs the attacker used to grind a defending line down by numbers alone. Now a line set to Defend or in a Shield Wall can be struck from the front by only one man each, it strikes harder at men in front of it, it barely gets shoved, and the shield wall stops more of each blow. Men wading a ford fight badly. Fighting worse from low morale only starts below half morale. "Outnumbered" counts only enemies actually striking, not those queueing behind.
- The side of a blow is judged from the man struck, so the end men of a wide line are no longer "flanked" by men right in front of them.
- Missile troops do 75% of their damage in melee (was 50%).
- Default armies: the attacker brings more infantry and the defender more missile troops. Changing who attacks on the setup screen swaps the two armies.
- Advance (Z) keeps every group as it is, in its own formation (selecting everything no longer merges groups of the same type). Each group walks slowly toward the nearest enemy, round obstacles. Missile troops stop and shoot when in range, and melee troops go in at about 12 m.
- Men re-plan their route a few times a second instead of every step (faster).

## Alpha 0.1.15 — 2026-12-08
- No more breaking and running: groups fight to the last man, or until you (or the AI) order them to retreat. Morale now decides how well a group fights. Low morale, a flank or rear attack, being surrounded or being badly outnumbered make it strike weaker and guard worse. The marker shows "Shaken", "Outnumbered" and "fights at N%".
- Men pick their own foe: the nearest enemy who is not already fought by as many men as can reach him. When the front is busy they go round, so two groups sent at one wrap round its sides and back. This works for both sides.
- The defending AI holds its ground. It works out where your groups will come in, stands on those entrances facing out instead of running out to meet you, holds only the main way in when it has too few men, keeps a reserve, and plugs a breach with the reserve or with half of its quietest post.
- The AI pulls a nearly destroyed group out of the fight, as you can.
- A man who gets wedged and makes no progress steps aside for a moment and finds another way.

## Alpha 0.1.14 — 2026-12-08
- Men no longer get stuck at cliff rims. The route map used to let a path cut across thin bits of cliff that men can't walk, so they stood still at the edge; now a route only uses ground that is clear all the way, men slide along a cliff instead of stopping, and formation places past a cliff edge are pulled back onto the men's side.

## Alpha 0.1.13 — 2026-12-08
- New troop looks, so each type is told apart by sight: Spear Warriors in hides with a team shield and long spear, Slingers in team tunics with headbands and slings, Hunters in green pointed hoods and cloaks with bows, Bronze Spearmen with crested bronze helmets and big bronze shields, Archers in white linen caps with long bows, Axemen bare-chested with bearskin hats and a big axe, and Chariots with a horse and a helmeted driver. Every model has a thin black outline and shows the team colour. Simple placeholders until the Blender models.
- Smoother slopes on every map: no more little steps, stray cliff specks or shut-in ledges on hillsides and valley walls, where men used to get stuck while climbing.

## Alpha 0.1.12 — 2026-12-08
- Broken groups no longer run far: they get a short way out of the fight and regroup after a countdown of about 8 s shown on their marker (a blow in the back holds it). The third break still takes them off the field.
- The AI fights more like a real army: its main body goes for your fighting line on level ground instead of chasing missile troops up a slope, and it splits a big group to send a small party after missile troops on high ground (up to 2 parties).

## Alpha 0.1.11 — 2026-12-08
- General advance [Z]: the selected groups walk slowly forward together, keeping the line at the pace of the slowest group; missile troops shoot as they go, and each group stops when it meets the enemy. Press Z again (or the button) to halt. With nothing selected, Z or the new button on the top bar moves your whole army. Ctrl+A selects all your groups.

## Alpha 0.1.10 — 2026-12-08
- Steep ground is slow: the steeper the slope, the slower men climb or go down it, down to about 15% of their speed. Men on a steep slope take more damage, most of all from missiles, and their marker says Climbing. Routes prefer level ground.
- The Valley is wide on your side (south) and narrow up north. Its walls are no longer cliffs: troops can be placed on top and climb down, but it takes a long time and they are easy targets on the way.

## Alpha 0.1.9 — 2026-12-08
- While deploying you can also pick and move the enemy troops, the same way as yours (click, box, Line, Column, Defend, Shield Wall), north of the red line. When the battle starts, the AI holds or attacks from where you put them.

## Alpha 0.1.8 — 2026-12-08
- Four test maps, bigger than before. Defence: Fords (river with four fords) and The Valley (a deep valley with rock walls and a narrow throat). Attack: Hill Fort (a hill with cliff sides, a causeway from the south and a long path round the east) and River Crossing (the enemy holds a ridge behind a river with two fords).
- More natural terrain: rolling noise, valleys, plateaus and ramps. Very steep slopes are cliffs nobody can climb, and troops find their way round them. Rock on steep ground, scattered stones, leafy trees and pines.
- The setup screen picks the map, who attacks (the enemy, you, or both), the enemy behaviour (Balanced, Aggressive, Cautious, Flanking) and each army's starting formation (Line, Wide, Deep, Wings, Left, Right, Scattered).
- A defending enemy holds its posts: missile troops shoot from there, and melee troops strike whatever comes close and then go back. It counter-attacks when you are badly weakened.
- A broken group runs back to a rally point near its own edge, rallies there if left alone and can fight again. The third time it breaks, it leaves the battle. A side with no group fit to fight loses.
- Small group markers (men and morale) instead of big banners. The name and state show when the group is selected or under the mouse, or when it is wavering, flanked or broken.

## Alpha 0.1.7 — 2026-12-08
- Holding a narrow place now pays off. Only 2 men can strike one enemy from the front at once (3 from the side or rear). A group that stands its ground is hardly shoved back. Packed men strike slower and are easier to hit with missiles (a shield wall is not affected). A shield wall or defending line with its ends covered by deep water, the map edge or a friendly group loses much less morale.
- Flanking hurts: a group struck from the side or rear loses morale every second, much more when it is struck from two sides at once. Its banner shows Flanked! or SURROUNDED.
- New Flank order [B]: click an enemy group and your men go wide round its end and hit it from the side or rear.
- The enemy AI has a plan. Against a player who waits, its missile troops step up and shoot while its melee troops wait out of reach. If you cross to its side, its melee troops fall on you. After about 50 s it attacks and spreads its groups over the fords.
- More troops to try on the setup screen: Bronze Spearmen, Archers, Axemen (new ability Fury) and Chariots. Spearmen hit chariots harder and hold better against their charge. New presets: Hold the ford, Bronze age.

## Alpha 0.1.6 — 2026-12-08
- Choose the armies before each battle: troop types, number of groups, men per group and rank, for you and the enemy AI. Presets: Small raid, Skirmish, Big battle, Outnumbered. The army button at the top opens it again.
- Deployment: before the battle your troops can move and form up, but not past the blue line. The enemy waits. Press Start battle (or Enter) to begin.
- New bottom bar in the Bad North style: a round button with an icon, its key letter and a cooldown sweep for every order and ability. Locked abilities show a padlock and the rank that unlocks them. The time bar at the top uses round buttons too.
- Three abilities per troop on F, G and V. New: Rally (veteran Spear Warriors, morale back at once), Fall Back (Slingers and Hunters run 12 m away from the nearest enemy), Rapid Fire (veteran Slingers throw twice as fast for 6 s), Hide (veteran Hunters, in a forest only: cannot be targeted until they shoot). Volley and Aimed Shot are now open to recruits.
- Movement lines are trails of small see-through arrows that flow forward: blue when moving, red when attacking.
- Bigger test map (120 m) with rolling ground, more hills and smooth contour lines.
- The Load test button is gone: use the Big battle preset.

## Alpha 0.1.5 — 2026-12-08
- Abilities: each troop has abilities by type and rank, used with F/G or the buttons, then a cooldown. Spear Warriors: Charge and Shield Wall. Veteran Slingers: Volley. Veteran Hunters: Aimed Shot. The Rank button sets Recruit/Veteran/Elite by hand (veterans and elites hit harder and hold longer).
- Charge is now an ability: only within 25 m of the enemy, the men run in a tight formation, the first blow hits twice as hard and shakes the enemy, then they step back. Clicking an enemy without it is a normal attack. Enemy spearmen charge too.
- Shields: Spear Warriors take less damage from the front. Shield Wall locks the shields: very hard to hurt from the front, slow, braces against charges.
- Groups steer round each other instead of walking through and shaking.
- Load test button: 8 groups of 12 a side, with an FPS counter at the top.
- Faster battle rules (spatial grid) so big battles stay smooth.

## Alpha 0.1.4 — 2026-12-08
- Drag a box to pick soldiers; when you give an order, soldiers from several groups become a new group (one per unit type). Clicking a soldier or banner picks the whole group.
- Line [L] and Column [C]: click a first point (a ball marks it), move the mouse to see the guide line and where every soldier will stand, click the second point.
- Defend [H]: defensive stance. Stands firm, braces harder against charges, takes less missile and melee damage, loses less morale, does not pursue.
- Slingers and Hunters reach 20 m. A circle shows the range of selected missile troops.
- Movement lines for every group, all battle long. Clicking an enemy charges it and follows it.
- Stats panel [I] with the numbers of every troop in the battle.
- New test map with more relief: higher hills, a ridge, contour lines every metre and darker slopes.
- The round ships as a Windows Ages.exe.

## Alpha 0.1.3 — 2026-12-08
- Spear Warriors charge: they run the last metres, the first blow hits twice as hard and shakes the enemy, then they fall back a little. A standing infantry group facing the charge braces: no bonus for the charger, who takes a counter blow.
- Move orders go all the way to the clicked point. Groups fight what they bump into on the way; Slingers and Hunters walk to the point and only then shoot.
- After moving, a group stands guard: it goes for melee enemies that come close. Hold [H] stands firm instead.
- Select several groups by dragging a box (Shift adds). Split a group in two with Split [X].

## Alpha 0.1.2 — 2026-12-08
- From José's first playtest. Slingers and Hunters now both reach 30 m; Hunters are better in forest (no slowdown, better aim from cover).
- Troops walk (about 1.8 m/s) and only run when charging the last metres.
- Morale holds longer: a death costs half as much, and a group first becomes **Wavering** (weaker blows) before it routs.
- New Bad North style interface: a banner over each group with men, morale bar and state; the bottom cards are gone. Click a group, then click the ground to move or an enemy to attack; drag to set the facing; right click deselects.
- Pause, Slow and Normal buttons at the top.
- Smoother combat: soldiers glide to their place, lunge into blows, are pushed back and flash when hit, and fall over when killed.

## Alpha 0.1.1 — 2026-12-08
- M1 round 1: the game now opens on a playable battle prototype (blockout art). Your Spear Warriors and Slingers against raider Spear Warriors and Hunters, 6 soldiers per group.
- Test map: river with two fords, a hill on each side, two forests. Forest and fords slow movement, forest gives cover from missiles, height gives a damage and accuracy bonus.
- Orders: select by clicking a soldier or a card (Shift adds, keys 1–8), right click to move or attack, right drag to set the facing, Hold (H), Retreat (R), Line (L), Column (C).
- Morale: losses and hits lower it, much more from the flank and the rear. At zero the group routs to its own edge; if left alone it can rally. Retreating off the map saves the survivors.
- Slingers and Hunters shoot with limited ammo and fight weakly in melee.
- Enemy AI per group: hold, advance, flank (Hunters go round), keep distance with missiles, whole army flees when badly outnumbered.
- Pause (Space), slow motion (T), camera pan (WASD), rotate (Q/E or middle mouse), zoom (wheel).
- Rules are pure code in `game/sim/battle/`, numbers in `game/data/common/battle_rules.json` and `test_battle.json`; 13 new headless tests.

## Alpha 0.0.1 — 2026-12-08
- M0 start: Godot 4.7 project in `game/`, data per age in `game/data/`, headless tests, Windows export preset.
- Data follows the full design (2026-12-08): 7 ages with battle limits and durations, 30 resources (4, 10, 11, 12, 15, 20, 24 active per age), unit rosters for every age, campaign missions. `DESIGN.md` refreshed from the base document.
