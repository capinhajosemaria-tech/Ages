extends ScreenCase
## The village: every tool, building, sheet and key, saving, and the raid there and back.

const SCENE := "res://city/city.tscn"
const BATTLE := "res://battle/battle.tscn"


func _open(save := "") -> CityScene:
	CityScene.open_save = save
	BattleScene.outcome = {}
	var c := await open(SCENE) as CityScene
	return c


func _build(c: CityScene) -> void:
	## One of each building, finished.
	c.sim.stock = {"food": 900.0, "wood": 2000.0}
	c.sim.people = 30
	c.sim.build_road(Vector2(62, -48.5), Vector2(80, -70))
	c.sim.build_road(Vector2(14, -48.5), Vector2(8, -80))
	for id: String in c.sim.kinds:
		if not c.sim.kinds[id].has("key"):
			continue
		var done := false
		for r in range(0, 60, 2):
			for k in 16:
				if not done and c.sim.place(id, Vector2(40, -50) + Vector2.from_angle(k * TAU / 16.0) * r) == "":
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
		await press_all(func() -> Node: return c._hud._panel, ["Pull down"], Callable(), "the panel of " + String(b.kind["id"]))
	c.sim.raid = ""


func test_every_tool_and_key() -> void:
	var c := await _open()
	await key(KEY_ESCAPE)
	c.sim.stock = {"food": 900.0, "wood": 2000.0}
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
	await press(c._hud._sheet, "Back")
	check(not c._hud.sheet_open(), "Back closes the settings")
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
	await _another(c, "New village")
	check_eq((tree.current_scene as CityScene).sim.buildings.size(), 1, "and a new one")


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
