extends ScreenCase
## The village: every tool, building, sheet and key, saving, and the raid there and back.

const SCENE := "res://city/city.tscn"
const BATTLE := "res://battle/battle.tscn"


func _open(save := "", shaman := false) -> CityScene:
	## Without the Shaman a new village opens with a sheet that tells the same in words.
	tree.root.size = SHAPES[0]
	# The mouse of a headless run lies in the corner, which would push the view on.
	GameSettings.edge_scroll = false
	GameSettings.tips = shaman
	GameSettings.village_known = false
	CityScene.open_save = save
	BattleScene.outcome = {}
	var c := await open(SCENE) as CityScene
	return c


func _build(c: CityScene) -> void:
	## One of each building, finished, and everything known.
	c.sim.known.assign(c.sim.techs.keys())
	c.sim.stock.merge({"food": 900.0, "wood": 3000.0, "stone": 500.0, "hides": 90.0}, true)
	c.sim.people = 30
	c.sim.build_road(Vector2(62, -48.5), Vector2(80, -70))
	c.sim.build_road(Vector2(14, -48.5), Vector2(8, -80))
	var rock := c.sim.sites.get_site("stone_north")
	rock["found"] = true
	c.sim.fog.reveal(rock["at"], 50.0)
	for id: String in c.sim.kinds:
		if not c.sim.kinds[id].has("key"):
			continue
		var done := false
		var middle: Vector2 = rock["at"] if c.sim.kinds[id].has("digs") else Vector2(40, -50)
		for r in range(0, 60, 2):
			for k in 16:
				if not done and c.sim.place(id, middle + Vector2.from_angle(k * TAU / 16.0) * r) == "":
					done = true
		check(done, "room for a " + id)
	await frames(3)
	for b in c.sim.buildings:
		b.built = 999.0
	await frames(3)


func _panels(c: CityScene) -> Dictionary:
	var h := c._hud
	return {"the top bar": h._top, "the build bar": h._bottom, "the building's panel": h._panel, "the music button": h._music_btn, "the sundial": c._dial, "the messages": h._messages, "the raid clock": h._raid_plate}


func test_interface_of_the_village() -> void:
	var c := await _open()
	check(c._hud.sheet_open(), "a new village begins with a word of welcome")
	await fits("welcome")
	await key(KEY_ESCAPE)
	await _build(c)
	c.sim.raid = "warning"
	c._hud.say("The food has run out! Build a Gatherers' Camp among trees", true)
	for b in c.sim.buildings:
		c.picked = b
		await frames(3)
		await fits("village, %s picked" % b.kind["id"])
		await apart("village, %s picked" % b.kind["id"], _panels(c))
		await press_all(func() -> Node: return c._hud._panel, ["Pull down", "✕"], Callable(), "the panel of " + String(b.kind["id"]))
	c.sim.raid = "quiet"


func test_first_steps_played_by_the_card() -> void:
	## Whoever only clicks what is lit has a village with everything in it, and is not taught twice.
	var c := await _open("", true)
	check(not c._hud.sheet_open(), "no sheet of words: the Shaman speaks")
	var hand := Apprentice.at(c)
	Engine.time_scale = 6.0
	await until(func() -> bool:
		hand.act(c.get_process_delta_time())
		return c._teacher.guide.finished(), 120.0, "the end of the lessons (%s)" % [hand.cards])
	Engine.time_scale = 1.0
	var tips: Array = c._teacher.guide.tips.map(func(t: Dictionary) -> String: return t["id"])
	var steps: Array[String] = []
	for id in hand.cards:
		if id not in tips and id not in steps:
			steps.append(id)
	check_eq(steps, ["land", "road", "gatherers", "woodcutter", "faster", "hut", "scout", "elders", "stone", "stone_working", "quarry", "spears", "war_camp", "train", "yours"] as Array[String], "every card, one after the other")
	for id: String in ["gatherers", "woodcutter", "hut", "elders_fire", "quarry", "war_camp"]:
		check(c._teacher.witness.says("has:" + id), "a %s stands" % id)
	check(c._teacher.witness.says("bands:1"), "warriors are in training")
	check(c.sim.time < 780.0, "before the first sign of raiders (%d s)" % int(c.sim.time))
	check(GameSettings.village_known, "he knows it now")
	c = await _next(c)
	check(c._hud.sheet_open() and not c._teacher.teaches(), "the next village begins without lessons")


func _next(c: CityScene) -> CityScene:
	## Another new village, as the player's settings are.
	var id := c.get_instance_id()
	c.reopen("")
	await until(func() -> bool: return tree.current_scene != null and tree.current_scene.get_instance_id() != id, 30.0, "a new village")
	await frames(3)
	return tree.current_scene as CityScene


func test_first_steps_go_on_from_a_save() -> void:
	var c := await _open("", true)
	c.sim.build_road(Vector2(62, -48.5), c._teacher.witness.place("bend"))
	c.sim.build_road(c._teacher.witness.place("bend"), c._teacher.witness.place("pines"))
	c.sim.place("gatherers", c._teacher.witness.best_lot("gatherers")["at"])
	c.sim.run(10)
	CitySave.write(c.sim, CitySave.AUTO)
	c = await _open(CitySave.AUTO, true)
	await until(func() -> bool: return c._teacher._card.shows() != "", 8.0, "her next word")
	check_eq(c._teacher._card.shows(), "woodcutter", "she goes on where he was")
	c.sim.raids_past = 1
	CitySave.write(c.sim, CitySave.AUTO)
	c = await _open(CitySave.AUTO, true)
	check(not c._teacher.teaches(), "a village that has seen its raid needs no first steps")


func test_the_shaman_steps_aside() -> void:
	## Not while a sheet is open, not when she is turned off; back when she is turned on.
	var c := await _open("", true)
	var card := c._teacher._card
	await until(func() -> bool: return card.shows() == "land", 8.0, "her first word")
	await key(KEY_ESCAPE)
	check(c._hud.sheet_open(), "the menu opens with her there")
	await wait(0.6)
	check(not card.visible, "and she waits")
	await key(KEY_ESCAPE)
	await frames(3)
	check_eq(card.shows(), "land", "she goes on")
	GameSettings.tips = false
	await wait(0.6)
	check(not card.visible and not c._teacher._beacon.visible, "turned off she is silent")
	GameSettings.tips = true
	await frames(3)
	check_eq(card.shows(), "land", "turned on again she speaks")
	c.sim.raid = "arrived"
	c._hud.show_raid(c.sim)
	await wait(0.6)
	check(not card.visible, "the raid comes first")


func test_cards_of_the_village_cover_nothing() -> void:
	## Every card in every shape of window, with a building picked, also with the largest interface.
	var c := await _open("", true)
	await _build(c)
	c.picked = c.sim.buildings.filter(func(b: CityBuilding) -> bool: return b.kind["id"] == "war_camp")[0]
	var lessons: Dictionary = GameData.read_json("res://data/common/story/village.json")
	for k: float in [1.0, 1.2]:
		GameSettings.ui_size = k
		GameSettings.apply_graphics(tree.root)
		for s: Dictionary in lessons["steps"] + lessons["tips"]:
			var alone := s.duplicate(true)
			for word: String in ["only", "when", "drop"]:
				alone.erase(word)
			for t: Dictionary in alone.get("tasks", []):
				t["when"] = "never"
			alone["id"] = "%s at %.1f" % [s["id"], k]
			alone["patience"] = 0.0
			alone["time"] = 99.0
			c._teacher.guide = Guide.new({"steps": [alone]}, func(_w: String) -> bool: return false)
			c._teacher.guide.step(0.1)
			await frames(3)
			var parts := _panels(c)
			parts["the card"] = c._teacher._card
			if k == 1.0:
				await fits("card " + String(s["id"]))
			await apart("card %s at %.1f" % [s["id"], k], parts)
			await arrow_free("card %s at %.1f" % [s["id"], k], c._teacher._beacon)
	GameSettings.ui_size = 1.0
	GameSettings.apply_graphics(tree.root)


func test_keys_and_clicks_at_random() -> void:
	## A child at the keyboard while the Shaman teaches.
	var rng := RandomNumberGenerator.new()
	rng.seed = 23
	var c := await _open("", true)
	Engine.time_scale = 3.0
	var keys := [KEY_R, KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_7, KEY_F, KEY_V, KEY_G, KEY_B, KEY_X, KEY_SPACE, KEY_F1, KEY_F2, KEY_F3, KEY_ESCAPE, KEY_ENTER, KEY_N, KEY_F5]
	for i in 320:
		if tree.current_scene != c:
			break
		if rng.randf() < 0.4:
			await key(keys[rng.randi() % keys.size()])
		else:
			await click(Vector2(rng.randf_range(20, 1900), rng.randf_range(110, 900)), MOUSE_BUTTON_LEFT if rng.randf() < 0.85 else MOUSE_BUTTON_RIGHT)
	Engine.time_scale = 1.0
	check(true, "still standing")


func test_every_tool_and_key() -> void:
	var c := await _open()
	await key(KEY_ESCAPE)
	c.sim.stock.merge({"food": 900.0, "wood": 3000.0, "stone": 500.0, "hides": 90.0}, true)
	c.sim.known.assign(c.sim.techs.keys())
	for k: Key in [KEY_R, KEY_ESCAPE, KEY_X, KEY_X, KEY_SPACE, KEY_SPACE, KEY_F1, KEY_F2, KEY_F3, KEY_N, KEY_N, KEY_F5, KEY_Q, KEY_E, KEY_W]:
		await key(k)
	for id: String in c.sim.kinds:
		if c.sim.kinds[id].has("key"):
			await key(OS.find_keycode_from_string(c.sim.kinds[id]["key"]))
			check_eq(c.tool, id, "its key takes a %s in hand" % id)
			for at: Vector2 in [Vector2(960, 540), Vector2(1300, 500), Vector2(500, 700)]:
				await click(at)
			await click(Vector2(960, 540), MOUSE_BUTTON_RIGHT)
			c.take_tool("") if c.tool == "" else c.take_tool(c.tool)
	c.take_tool("road")
	for at: Vector2 in [Vector2(900, 500), Vector2(1100, 560), Vector2(1200, 700)]:
		await click(at)
	await key(KEY_ESCAPE)
	c.take_tool("pull")
	await click(Vector2(1100, 560))
	c.take_tool("pull")
	await press_all(func() -> Node: return c._hud._bottom, [], Callable(), "the build bar")
	c.take_tool("") if c.tool == "" else c.take_tool(c.tool)
	await press_all(func() -> Node: return c._hud._top, ["Menu"], Callable(), "the top bar")


func test_roads_by_hand_and_turning_houses() -> void:
	var c := await _open()
	await key(KEY_ESCAPE)
	c.sim.stock.merge({"food": 900.0, "wood": 3000.0, "stone": 500.0, "hides": 90.0}, true)
	var n := c.sim.roads.links.size()
	await key(KEY_R)
	await click(Vector2(1000, 640))
	check(c.road_from() != null, "a click sets where it starts")
	await click(Vector2(1000, 640), MOUSE_BUTTON_RIGHT)
	check(c.road_from() == null and c.tool == "road", "a right click takes it back")
	# A headless mouse does not move, so the way between is given to the village itself.
	var start: Vector2 = c.sim.roads.points[2]
	c._held = true
	for i in 12:
		c._draw_on(start + Vector2(i * 3.0, -3.0 * sin(i * 0.3)))
	c._let_go(null)
	await frames(2)
	check(c.sim.roads.links.size() > n and c.road_from() == null, "a road drawn with the button held is laid")
	await key(KEY_ESCAPE)
	await key(KEY_1)
	var a := c.sim.lot_at("hut", Vector2(30, -40), c.turned)
	await key(KEY_T)
	check_eq(c.turned, 1, "T turns what is in hand")
	check(absf(angle_difference(a["angle"], c.sim.lot_at("hut", Vector2(30, -40), c.turned)["angle"])) > 0.5, "an eighth of a turn")
	c.click(Vector2(30, -40))
	var hut := c.sim.buildings[-1]
	check_eq(hut.kind["id"], "hut", "and it goes down like that")
	c.picked = hut
	await frames(3)
	var was := hut.angle
	await press(c._hud._panel, "Turn it")
	check(hut.angle != was, "one that stands turns too")
	await key(KEY_T)
	await frames(2)
	check(absf(angle_difference((c._view._shown[hut.id]["node"] as Node3D).rotation.y, -hut.angle)) < 0.01, "and is drawn as it stands")
	await press(c._hud._panel, "Build this first")
	check(hut.first, "hands come here first")
	await fits("a house going up")


func test_menu_settings_and_quality() -> void:
	var c := await _open()
	await key(KEY_ESCAPE)
	await _build(c)
	await key(KEY_ESCAPE)
	await fits("the village's menu")
	await press(c._hud._sheet, "Settings")
	await fits("the village's settings")
	var was := c.sim.time
	for q: String in ["High", "Low", "Medium"]:
		await press(c._hud._sheet, q)
		var piece := c._ground.flora._grass[0].multimesh
		check_eq(piece.visible_instance_count, int(piece.instance_count * minf(1.0, float(Graphics.of("grass")) / c._ground.flora._grass_made)), "grass at " + q)
		check_eq(c._ground._banks.filter(func(m: Node3D) -> bool: return m.visible).size(), int(Graphics.of("mist_banks")), "banks of mist at " + q)
		check_eq(c._day.sun.directional_shadow_max_distance, float(Graphics.of("shadow_village")), "reach of the shadows at " + q)
	check_eq(c.sim.time, was, "the village waited")
	await press(c._hud._sheet, "Controls")
	await fits("the list of controls")
	await press(c._hud._sheet, "Settings")
	await press(c._hud._sheet, "Back")
	check(c._hud.sheet_open() and not c._hud._in_settings, "Back leads from the settings to the menu")
	await key(KEY_ESCAPE)
	check(not c._hud.sheet_open(), "and Esc to the village")
	await wait(0.4)
	check(c.sim.time > was, "and the village goes on")


func test_people_walk_about_and_sleep_at_night() -> void:
	var c := await _open()
	await key(KEY_ESCAPE)
	await _build(c)
	c.set_process(false)
	c.sim.people = 20
	var folk := c._view.people
	c._day.set_hour(12.0)
	var gone := {}
	var from := {}
	for i in 1200:
		c.sim.time += 0.1
		folk.refresh()
		for k in folk.folk.size():
			if not from.has(k):
				from[k] = folk.folk[k]["at"]
			if (folk.folk[k]["at"] as Vector2).distance_to(from[k]) > 5.0:
				gone[k] = true
	check_eq(folk.folk.size(), 20 - c.sim.warriors(), "everybody who is not a warrior is about")
	check(gone.size() > folk.folk.size() * 0.7, "in two minutes most have gone somewhere (%d)" % gone.size())
	for v in folk.folk:
		check(c.sim.map.to_water(v["at"]) > -2.0, "nobody walks into the water")
	c._day.set_hour(1.0)
	for i in 1800:
		c.sim.time += 0.1
		folk.refresh()
	var out := folk.folk.filter(func(v: Dictionary) -> bool: return not v["inside"])
	check(out.size() < folk.folk.size() * 0.4, "at night most are at home (%d out)" % out.size())
	c.sim.people = 3
	folk.refresh()
	check(folk.folk.size() <= 3, "fewer people, fewer walking")


func test_a_whole_day_at_each_quality() -> void:
	## Dawn, noon, dusk and night: fires, windows, fireflies.
	var c := await _open()
	await key(KEY_ESCAPE)
	await _build(c)
	var windows := c.find_children("*", "Hearth", true, false).filter(func(h: Hearth) -> bool: return h._kind == "window")
	check(not windows.is_empty(), "the houses have windows")
	c.set_process(false)
	await each_quality(func(q: String) -> void:
		for h in 48:
			c._day.set_hour(h * 0.5)
		c._day.set_hour(23.0)
		for w: Hearth in windows:
			w._process(0.0)
			check_eq(w.visible, bool(Graphics.of("window_lights")), "lit windows at " + q))


func test_day_and_night_switched_off_and_on() -> void:
	## The sundial goes and comes with it, and the hour goes back to that of the village.
	var c := await _open()
	await key(KEY_ESCAPE)
	await frames(3)
	var hour := c._day.hour
	GameSettings.day_cycle = false
	GameSettings.apply_graphics(tree.root)
	await frames(2)
	check_eq(c._day.hour, DayCycle.AFTERNOON, "always afternoon")
	check(not c._dial.visible, "no sundial")
	GameSettings.day_cycle = true
	GameSettings.apply_graphics(tree.root)
	await frames(2)
	check(absf(c._day.hour - hour) < 0.2, "the village's own hour again")
	check(c._dial.visible, "and its sundial")


func test_save_and_load() -> void:
	var c := await _open()
	await key(KEY_ESCAPE)
	await _build(c)
	var n := c.sim.buildings.size()
	await key(KEY_F5)
	await key(KEY_ESCAPE)
	await _another(c, "Load the last save")
	c = tree.current_scene as CityScene
	check_eq(c.sim.buildings.size(), n, "the same village again")
	await key(KEY_ESCAPE)
	if not c._hud.sheet_open():
		c._hud.show_menu()
	await press(c._hud._sheet, "New village")
	check(c._hud.sheet_open(), "it asks before it throws a village away")
	await _another(c, "Start again")
	check_eq((tree.current_scene as CityScene).sim.buildings.size(), 1, "and a new one")


func test_esc_answers_at_once_over_a_button_with_a_tooltip() -> void:
	## The engine spent the first Esc on putting the tooltip away.
	var c := await _open()
	await wait(0.6)
	var begin := buttons(c._hud._sheet)[0]
	var move := InputEventMouseMotion.new()
	move.position = begin.get_global_rect().get_center()
	move.global_position = move.position
	tree.root.push_input(move, true)
	await wait(1.2)
	await key(KEY_ESCAPE)
	check(not c._hud.sheet_open(), "one Esc closes the sheet")


func test_the_elders_are_asked() -> void:
	## The sheet of what they know: every card can be clicked, the button sets them to it, time goes on.
	var c := await _open()
	await key(KEY_ESCAPE)
	await key(KEY_F)
	check(c._hud.sheet_open(), "[F] opens it, also with no fire yet")
	await fits("the elders without a fire")
	await key(KEY_ESCAPE)
	await _build(c)
	c.sim.known.assign(["stone_working"])
	c.sim.studied["palisade"] = 40.0
	c.sim.refresh()
	c._hud.show_lore(c.sim)
	await wait(0.4)
	await fits("the elders' sheet")
	var sheet: TechSheet = c._hud.find_children("*", "TechSheet", true, false)[0]
	for id: String in c.sim.techs:
		click((sheet._cards[id] as Button).get_global_rect().get_center())
		await frames(2)
		check_eq(sheet._picked, id, "a click picks it")
	check(sheet._go.disabled, "nobody can learn copper yet")
	click((sheet._cards["palisade"] as Button).get_global_rect().get_center())
	await frames(2)
	click(sheet._go.get_global_rect().get_center())
	await frames(4)
	check_eq(c.sim.studying, "palisade", "the button sets them to it")
	if c._hud.sheet_open():
		await key(KEY_ESCAPE)
	c.sim.studied["palisade"] = 79.9
	c.sim.run(6)
	await frames(4)
	check("palisade" in c.sim.known, "and they learn it")


func test_the_bands_are_looked_over() -> void:
	var c := await _open()
	await key(KEY_ESCAPE)
	await key(KEY_V)
	await fits("no bands yet")
	await key(KEY_ESCAPE)
	await _build(c)
	for u: String in ["spear_warrior", "slinger", "hunter"]:
		c.sim._muster(u, 6)
	await key(KEY_V)
	await wait(0.4)
	await fits("three bands")
	check(c._hud.sheet_open(), "[V] opens them")


func test_the_chieftain_and_his_orders() -> void:
	var c := await _open()
	await key(KEY_ESCAPE)
	await _build(c)
	await key(KEY_C)
	check(c._hud.sheet_open(), "[C] opens him")
	await wait(0.4)
	await fits("the Chieftain")
	var sheet: ChiefSheet = c._hud.find_children("*", "ChiefSheet", true, false)[0]
	click(sheet.find_child("chiefs_charge", true, false).get_global_rect().get_center())
	await frames(3)
	check_eq(c.sim.chief["ability"], "chiefs_charge", "a click chooses what he does")
	click(sheet.find_child("Goes", true, false).get_global_rect().get_center())
	await frames(3)
	check(not c.sim.chief["goes"], "or keeps him at home")
	click(sheet.find_child("Order_great_hunt", true, false).get_node("Give").get_global_rect().get_center())
	await frames(3)
	check_eq(c.sim.edict, "great_hunt", "he gives the word")
	check((sheet.find_child("Order_all_hands", true, false).get_node("Give") as Button).disabled, "one at a time")
	await fits("the Chieftain with an order in force")
	c.sim.chief["alive"] = false
	sheet._fill()
	await fits("the Chieftain gone")
	await key(KEY_ESCAPE)
	check(not c._hud.sheet_open(), "Esc closes it")


func test_everybody_to_the_fire() -> void:
	var c := await _open()
	await key(KEY_ESCAPE)
	await _build(c)
	var well: CityBuilding = c.sim.buildings.filter(func(b: CityBuilding) -> bool: return b.kind["id"] == "well")[0]
	c.sim.buildings.erase(well)
	c.sim.layout += 1
	var hut: CityBuilding = c.sim.buildings.filter(func(b: CityBuilding) -> bool: return b.kind["id"] == "hut")[0]
	c.sim.set_fire(hut)
	c.picked = hut
	await frames(4)
	check(c._hud._fire.visible, "the plate tells of it")
	await fits("a fire")
	for k: float in [1.0, 1.2]:
		GameSettings.ui_size = k
		GameSettings.apply_graphics(tree.root)
		var parts := _panels(c)
		parts["the fire"] = c._hud._fire
		await apart("a fire at %.1f" % k, parts)
	GameSettings.ui_size = 1.0
	GameSettings.apply_graphics(tree.root)
	await frames(3)
	click(c._hud._fire.call_button().get_global_rect().get_center())
	await frames(3)
	check(c.sim.all_hands and c.sim.bucket_men() > 0, "the button calls everybody")
	c.sim.run(40)
	await frames(4)
	check(hut.fire == 0.0 and not c._hud._fire.visible, "and it is put out")


func test_the_age_ends() -> void:
	## The last battle is won: the report, the Shaman's paintings, and back to the same village.
	var c := await _open()
	await key(KEY_ESCAPE)
	await _build(c)
	c.sim._muster("spear_warrior", 16)
	var site := c.sim.sites.get_site("red_village")
	site["found"] = true
	c._hud.show_camp(c.sim, site)
	await wait(0.4)
	await fits("before the last battle")
	c._hud._drop()
	c.sim.attacking = "red_village"
	CitySave.write(c.sim, CitySave.AUTO)
	BattleScene.outcome = {"won": true, "survivors": 10, "chief_fell": true}
	var was := c.get_instance_id()
	c.reopen(CitySave.AUTO)
	await until(func() -> bool: return tree.current_scene != null and tree.current_scene.get_instance_id() != was, 30.0, "the warriors home")
	await frames(4)
	c = tree.current_scene as CityScene
	await wait(0.5)
	await fits("the shore is ours")
	await press(c._hud, "The Shaman speaks")
	await scene_is(StoryScene.SCENE)
	var s := tree.current_scene as StoryScene
	check_eq(StoryScene.chapter, "age_end", "she tells how it ended")
	s.leave()
	await scene_is(StoryScene.VILLAGE)
	await frames(6)
	c = tree.current_scene as CityScene
	check(c.sim.sites.get_site("red_village")["done"] and c.sim.warriors() == 10, "and the village goes on")


func test_a_building_goes_at_the_second_press() -> void:
	var c := await _open()
	await key(KEY_ESCAPE)
	await _build(c)
	var n := c.sim.buildings.size()
	c.picked = c.sim.buildings[1]
	await frames(3)
	await press(c._hud._panel, "Pull down")
	check_eq(c.sim.buildings.size(), n, "one press only asks")
	await press(c._hud._panel, "Press again")
	check_eq(c.sim.buildings.size(), n - 1, "the second pulls it down")
	c.picked = c.sim.buildings[1]
	await frames(3)
	await press(c._hud._panel, "✕")
	check(c.picked == null, "the cross closes the panel")


func test_news_takes_the_camera_there() -> void:
	var c := await _open()
	await key(KEY_ESCAPE)
	c._hud.say("Hut finished", false, Vector2(80, -90))
	c._hud.say("Hut finished", false, Vector2(80, -90))
	check_eq(c._hud._messages.get_child_count(), 1, "the same news stands there once")
	for i in 9:
		c._hud.say("News %d" % i)
	check_eq(c._hud._messages.get_child_count(), CityMessages.MOST, "old news makes room")
	await fits("news of the village")
	c._hud.place_pressed.emit(Vector2(80, -90))
	await wait(0.9)
	check(Vector2(c._camera.position.x, c._camera.position.z).distance_to(Vector2(80, -90)) < 1.0, "the camera has gone there")


func test_scout_and_camp() -> void:
	## The scout has a button; a click on a camp asks first; the march and the way home.
	var c := await _open()
	await key(KEY_ESCAPE)
	await press(c._hud._bottom, "Send the scout")
	check_eq(c.tool, "scout", "the button takes the scout in hand")
	await click(Vector2(1100, 500))
	check(c.sim.scout.moving and c.tool == "", "he goes, and the hand is free again")
	var camp: Dictionary = c.sim.sites.list.filter(func(s: Dictionary) -> bool: return s["kind"] == "camp")[0]
	camp["found"] = true
	c._camera.position = c._view.pos3(camp["at"])
	await frames(6)
	check(c._hud._tags.shown.has(String(camp["id"])), "a found camp has its name over it")
	c.click(camp["at"])
	await frames()
	check(c._hud.sheet_open(), "a click on it opens a sheet")
	await fits("a camp without warriors")
	await press(c._hud._sheet, "Not now")
	c.sim.groups = [{"id": 901, "unit": "spear_warrior", "size": 4}, {"id": 902, "unit": "spear_warrior", "size": 4}]
	c.click(camp["at"])
	await frames()
	await fits("a camp to march on")
	await press(c._hud._sheet, "March on the camp")
	if not await scene_is(BATTLE):
		return
	var b := tree.current_scene as BattleScene
	if not await until(func() -> bool: return b.sim != null and b._thread == null, 60.0, "the camp to load"):
		return
	await wait(1.0)
	check(b._hud._deploy._text.text.contains("They wait in the north"), "the words are those of a camp")
	await key(KEY_ENTER)
	b.sim.result = "victory"
	await wait(1.9)
	await press(b._hud._result, "Return to the village")
	if not await scene_is(SCENE):
		return
	await wait(1.0)
	c = tree.current_scene as CityScene
	check(c._hud.sheet_open(), "the village tells what came of it")
	check_eq(c.sim.attacking, "", "and the warriors are home")
	await fits("the camp's report")


func test_closing_the_game_at_the_camp_does_not_lose_the_warriors() -> void:
	## They counted as "already out" for ever in a village opened again (0.2.5.4 to 0.2.5.5).
	var c := await _open()
	await key(KEY_ESCAPE)
	c.sim.groups = [{"id": 901, "unit": "spear_warrior", "size": 4}]
	c.sim.time = 5.0
	c.sim.site_encounter(c.sim.sites.get_site("camp_north"))
	CitySave.write(c.sim, CitySave.AUTO)
	c = await _open(CitySave.AUTO)
	check_eq(c.sim.attacking, "", "they are home again")
	check_eq(c.sim.attack_problem(c.sim.sites.get_site("camp_north")), "", "and can march once more")


func test_large_interface() -> void:
	## Every size of the interface: nothing over the edge, nothing over another panel.
	var c := await _open()
	for k: float in [0.9, 1.2]:
		GameSettings.ui_size = k
		GameSettings.apply_graphics(tree.root)
		c._hud.show_menu()
		await fits("the village's menu at %.1f" % k)
		c._hud.show_settings()
		await fits("the settings at %.1f" % k)
		await press(c._hud._sheet, "Controls")
		await fits("the controls at %.1f" % k)
		await key(KEY_ESCAPE)
		await key(KEY_ESCAPE)
		c.sim.raid = "warning"
		c.picked = c.sim.buildings[0]
		await frames(3)
		await fits("the village at %.1f" % k)
		await apart("the village at %.1f" % k, _panels(c))
	GameSettings.ui_size = 1.0
	GameSettings.apply_graphics(tree.root)


func _another(c: CityScene, button: String) -> void:
	var id := c.get_instance_id()
	await press(c._hud._sheet, button)
	await until(func() -> bool: return tree.current_scene != null and tree.current_scene.get_instance_id() != id, 30.0, button)
	await frames(3)


func _raid(won: bool, give_up: bool) -> void:
	var c := await _open()
	await key(KEY_ESCAPE)
	await _build(c)
	c.sim.groups = [{"id": 901, "unit": "spear_warrior", "size": 8}, {"id": 902, "unit": "spear_warrior", "size": 8}]
	c.sim.raid = "arrived"
	c._hud.show_raid(c.sim)
	await fits("the raiders are here")
	await key(KEY_ESCAPE)
	check(c._hud.sheet_open(), "the raid can't be waved away")
	await press(c._hud._sheet, "Lead the defence")
	if not await scene_is(BATTLE):
		return
	var b := tree.current_scene as BattleScene
	if not await until(func() -> bool: return b.sim != null and b._thread == null, 60.0, "the raid to load"):
		return
	await wait(1.2)
	await fits("the raid")
	await key(KEY_ENTER)
	await key(KEY_ESCAPE)
	check(b._hud._pause.visible, "Esc: the battle waits")
	await fits("the raid waits")
	await press(b._hud._pause, "Settings")
	await wait(0.4)
	await fits("settings in a raid")
	await key(KEY_ESCAPE)
	check(b._hud._settings == null and b._hud._pause.visible, "Esc: back to the sheet")
	if give_up:
		await press(b._hud._pause, "Give up")
	else:
		await press(b._hud._pause, "Fight on")
		b.sim.result = "victory" if won else "defeat"
		await wait(1.5)
		await fits("the end of the raid")
		await press(b._hud._result, "Return to the village")
	if not await scene_is(SCENE):
		return
	await wait(1.0)
	c = tree.current_scene as CityScene
	check(c._hud.sheet_open(), "the village tells what came of it")
	check(c.sim.raid != "arrived", "and the raid is over")
	await fits("the report")


func test_raid_won() -> void:
	await _raid(true, false)


func test_raid_lost() -> void:
	await _raid(false, false)


func test_raid_given_up() -> void:
	await _raid(false, true)


func test_raid_without_warriors() -> void:
	var c := await _open()
	await key(KEY_ESCAPE)
	c.sim.raid = "arrived"
	c._hud.show_raid(c.sim)
	await press(c._hud._sheet, "Let them pass")
	await frames(3)
	check(c._hud.sheet_open(), "the report comes at once")
	await fits("the report without a battle")


func test_the_war_camp_says_why_it_waits() -> void:
	## Three grey buttons and no reason was all there was.
	var c := await _open()
	await key(KEY_ESCAPE)
	await _build(c)
	c.sim.stock["food"] = 0.0
	for b in c.sim.buildings:
		if b.kind["id"] == "war_camp":
			c.picked = b
	await frames(4)
	check(c._hud._panel.train_button() == null, "nobody can be trained")
	check(c._hud._panel._state.text.contains(c.sim.train_problem(c.picked, c.sim.trainable()[0])), "and the panel says why: " + c._hud._panel._state.text)


func test_the_threat_ends_with_the_raid() -> void:
	## The music of the threat went on after raiders nobody met, and was missing in a village opened during the warning.
	var c := await _open()
	await key(KEY_ESCAPE)
	var music := tree.root.get_node("Music") as MusicPlayer
	c.sim.raid = "warning"
	c._play_music()
	check(music.mode == "threat", "the threat while they come")
	c.sim.raid = "arrived"
	c._hud.show_raid(c.sim)
	await press(c._hud._sheet, "Let them pass")
	await frames(3)
	check(music.mode == "village", "and calm again when they have gone")


func test_the_card_is_never_as_tall_as_the_window() -> void:
	## For its first frames it was, before the words knew how wide they are.
	var c := await _open("", true)
	for i in 12:
		await frames(1)
		for card: Node in c.find_children("*", "AdvisorCard", true, false):
			if (card as Control).is_visible_in_tree():
				check((card as Control).size.y < 420.0, "frame %d: a small card (%d)" % [i, int((card as Control).size.y)])
