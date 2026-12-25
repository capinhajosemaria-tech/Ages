extends ScreenCase
## Battles from the simulator to the result: every scenario, every map, every button and key.

const SCENE := "res://battle/battle.tscn"
const MAPS := "res://data/common/battle_maps.json"


func _open() -> BattleScene:
	BattleScene.encounter = {}
	return await open(SCENE) as BattleScene


func _field(b: BattleScene) -> bool:
	var ok := await until(func() -> bool: return b.sim != null and b._thread == null, 60.0, "the battle to load")
	await frames(3)
	return ok


func _panels(b: BattleScene) -> Dictionary:
	var h := b._hud
	return {"the top bar": h._top, "the order bar": h._bar, "the map": h._minimap, "the cards": h._roster, "Start battle": h._deploy, "the music button": h._music_btn, "the help": h._help, "the version": h._title}


func test_simulator_screen() -> void:
	var b := await _open()
	var s := b._hud._setup
	await wait(1.0)
	for i in s.scenarios.size():
		s.pick_scenario(i)
		if i == 0:
			await fits("simulator")
	s.can_go_back(true)
	await fits("simulator with a battle waiting")
	s.can_go_back(false)
	s.set_mode("sandbox")
	await wait(0.5)
	for i in s.maps.size():
		s.pick_map(i)
		await frames()
	await fits("sandbox")
	var n := await press_all(func() -> Node: return s if s.visible else null, ["To the field", "Main menu", "Troop stats", "Settings"], Callable(), "the simulator")
	check(n > 30, "the sandbox has its buttons (%d)" % n)


func test_sheets_over_the_simulator() -> void:
	var b := await _open()
	for text: String in ["Troop stats", "Settings"]:
		await press(b._hud._setup, text)
		await wait(0.5)
		check(b._hud.battle_waits(), text + ": the battle waits")
		await fits(text + " over the simulator")
		await key(KEY_ESCAPE)
		check(b._hud._settings == null and not b._hud._unit_stats.visible, "Esc closes " + text)
		check(b._hud._setup.visible, "and the simulator is there again")


func test_every_scenario_from_start_to_result() -> void:
	## Each at another quality; the AI fights for both sides, faster than the clock.
	var b := await _open()
	var s := b._hud._setup
	for i in s.scenarios.size():
		var name := String(s.scenarios[i]["name"])
		GameSettings.quality = Graphics.LEVELS[i % 3]
		GameSettings.apply_graphics(tree.root)
		s.set_control("watch")
		s.pick_scenario(i)
		s._go()
		if not await _field(b):
			return
		check_eq(b.sim.phase, "deploy", name + " starts with the deployment")
		await key(KEY_ENTER)
		check_eq(b.sim.phase, "battle", name + " begins")
		for k in 400:
			b._process(0.1)
		check(b.sim.result != "" or b.sim.time > 20.0, name + " goes on")
		await frames()
		if b.sim.result == "":
			b.sim.result = ["victory", "defeat"][i % 2]
		await wait(0.2)
		check(b._hud._result.visible, name + " shows its result")
		if i < 2:
			await wait(1.2)
			await fits("the result of " + name)
		await press(b._hud._result, "Change armies")
		check(s.visible, "back at the simulator")


func test_every_map_of_the_sandbox() -> void:
	var b := await _open()
	var s := b._hud._setup
	s.set_mode("sandbox")
	for i in s.maps.size():
		s.pick_map(i)
		s.apply(SetupScreen.PRESETS.values()[i % SetupScreen.PRESETS.size()])
		s.set_hour(SetupScreen.HOURS[i % SetupScreen.HOURS.size()][0])
		s._go()
		if not await _field(b):
			return
		await key(KEY_ENTER)
		for k in 60:
			b._process(0.1)
		check(b.sim.time > 4.0, "%s runs" % s.maps[i]["name"])
		await key(KEY_ESCAPE)
		check(s.visible, "Esc opens the menu over " + String(s.maps[i]["name"]))


func test_battle_interface() -> void:
	## Every panel in every shape of window, then every key and every button, with troops chosen.
	var b := await _open()
	var s := b._hud._setup
	s.set_mode("sandbox")
	s.pick_map(1)
	# The most cards and the widest order bar: eight groups of several kinds.
	s.apply(SetupScreen.PRESETS["Big battle"])
	s._go()
	if not await _field(b):
		return
	await wait(1.5)
	var mine := b.sim.groups_of(BattleSim.PLAYER)
	b._select_group(mine[0], false)
	await wait(0.5)
	await fits("deployment")
	await apart("deployment", _panels(b))
	await key(KEY_I)
	await wait(0.4)
	await fits("troops of the battle")
	await key(KEY_I)
	await key(KEY_ENTER)
	await wait(0.5)
	for g in mine:
		b._select_group(g, true)
	await wait(0.5)
	await fits("battle, all chosen")
	await apart("battle", _panels(b))
	for g in mine:
		b._select_group(g, false)
		await frames()
		await apart("battle, %s chosen" % g.display_name(), _panels(b))
	for k: Key in [KEY_1, KEY_H, KEY_H, KEY_L, KEY_ESCAPE, KEY_C, KEY_ESCAPE, KEY_B, KEY_ESCAPE, KEY_R, KEY_X, KEY_2, KEY_F, KEY_ESCAPE, KEY_G, KEY_ESCAPE, KEY_V, KEY_ESCAPE,
			KEY_J, KEY_Z, KEY_T, KEY_T, KEY_SPACE, KEY_SPACE, KEY_N, KEY_N, KEY_O, KEY_A, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8, KEY_J, KEY_Q, KEY_E, KEY_W]:
		await key(k)
	# Esc with nothing left to put away opens the battle menu.
	b._hud.hide_setup()
	b._select_group(b._player_groups()[0], false)
	await frames()
	await press_all(func() -> Node: return b._hud._bar if b._hud._bar.visible else null, [], func() -> void: b._select_group(b._player_groups()[0], false), "the order bar")
	b._cancel_draw()
	for at: Vector2 in [Vector2(960, 540), Vector2(500, 400), Vector2(1400, 600)]:
		await click(at)
	await click(Vector2(900, 500), MOUSE_BUTTON_RIGHT)
	check(b.sim.result == "", "the battle still goes on")


func test_start_battle_leaves_the_field_free() -> void:
	## Until 0.2.6 Start battle came in a big sheet, over the ground where the men were to be placed.
	var b := await _open()
	b._hud._setup._go()
	if not await _field(b):
		return
	await wait(1.5)
	var strip := b._hud._deploy
	var g := b._player_groups()[0]
	b._select_group(g, false)
	await wait(0.5)
	check(strip.size.y < 100.0, "no higher than its button and a line of words (%d)" % int(strip.size.y))
	var go := strip.start_button.get_global_rect()
	await click(Vector2(go.position.x - 30.0, go.get_center().y))
	check_eq(g.order, "move", "a click beside the button sends the men there")
	check(b._overlay._rings.any(func(r: Node3D) -> bool: return r.visible and Vector2(r.position.x, r.position.z).distance_to(g.goal) < 1.0), "and a ring shows where")
	# Naming a battle: the keys write the name, and give no orders.
	await click(strip._keep.get_global_rect().get_center())
	check(strip._name.has_focus(), "Save battle asks for a name")
	var stance := g.stance
	await write("hill")
	check_eq(strip._name.text, "hill", "the keys write the name")
	check_eq(g.stance, stance, "and H is not an order")
	await key(KEY_ENTER)
	var path := SetupScreen.USER_DIR + "/hill.json"
	check(FileAccess.file_exists(path), "Enter keeps the battle")
	check_eq(b.sim.phase, "deploy", "and does not start it")
	check(not strip._name.is_visible_in_tree(), "the name has gone")
	DirAccess.remove_absolute(path)
	await click(strip._keep.get_global_rect().get_center())
	await click(Vector2(go.position.x - 60.0, go.get_center().y))
	check(not strip._name.has_focus(), "a click on the ground gives the keys back to the troops")
	await key(KEY_H)
	check(g.stance != stance, "H is an order again")


func test_large_interface() -> void:
	## Every size of the interface, in the simulator and with eight groups on the field.
	var b := await _open()
	var s := b._hud._setup
	for k: float in [0.9, 1.2]:
		GameSettings.ui_size = k
		GameSettings.apply_graphics(tree.root)
		s.set_mode("scenarios")
		await wait(0.8)
		await fits("simulator at %.1f" % k)
		s.set_mode("sandbox")
		await wait(0.5)
		await fits("sandbox at %.1f" % k)
		b._hud._open_unit_stats()
		await wait(0.4)
		await fits("stats at %.1f" % k)
		b._hud._close_unit_stats()
	s.apply(SetupScreen.PRESETS["Big battle"])
	s._go()
	if await _field(b):
		await wait(1.5)
		for g in b._player_groups():
			b._select_group(g, true)
		await wait(0.4)
		await fits("deployment at 1.2")
		await apart("deployment at 1.2", _panels(b))
		await key(KEY_ENTER)
		await wait(0.4)
		await fits("battle at 1.2")
		await apart("battle at 1.2", _panels(b))
	GameSettings.ui_size = 1.0
	GameSettings.apply_graphics(tree.root)


func test_the_same_number_twice_goes_to_the_group() -> void:
	var b := await _open()
	b._hud._setup._go()
	if not await _field(b):
		return
	await wait(2.0)
	var g := b._player_groups()[2]
	b._camera.position += Vector3(25, 0, 20)
	await key(KEY_3)
	check(g in b.selected_groups(), "once chooses it")
	await key(KEY_3)
	await wait(0.9)
	check(Vector2(b._camera.position.x, b._camera.position.z).distance_to(g.centroid()) < 2.0, "twice goes there")
	check(g in b.selected_groups(), "and it stays chosen")


func test_tags_do_not_cover_one_another() -> void:
	var b := await _open()
	b._hud._setup.pick_scenario(3)
	b._hud._setup._go()
	if not await _field(b):
		return
	b._camera.distance = 90.0
	await wait(2.2)
	b._camera.distance = 60.0
	await frames(3)
	# A picked group opens its name; its bar is still a share of the whole width.
	var first := b._player_groups()[0]
	b._select_group(first, false)
	await frames(3)
	var bar: Control = b._hud.markers._markers[first]["bar"]
	check(absf(bar.size.x / (bar.get_parent() as Control).size.x - first.morale / first.max_morale) < 0.02, "the bar shows the morale, name open or not")
	var tags: Array = b._hud.markers._markers.values().map(func(r: Dictionary) -> Control: return r["root"]).filter(func(c: Control) -> bool: return c.visible)
	check(tags.size() > 6, "many groups in sight")
	for i in tags.size():
		for k in range(i + 1, tags.size()):
			var both := (tags[i] as Control).get_rect().intersection((tags[k] as Control).get_rect())
			check(both.size.x < 3.0 or both.size.y < 3.0, "two tags apart (%s)" % both.size)


func test_split_and_joined_groups_have_a_marker() -> void:
	## Splitting or joining in battle left the new group without its tag over the field (0.1.28 to 0.2.5.1).
	var b := await _open()
	b._hud._setup._go()
	if not await _field(b):
		return
	await key(KEY_ENTER)
	var before := b._player_groups().size()
	b._select_group(b._player_groups()[0], false)
	await key(KEY_X)
	await frames(3)
	check(b._player_groups().size() == before + 1, "the group is split")
	for g in b._player_groups():
		check(b._hud.markers._markers.has(g), "a marker over each part")
	await key(KEY_J)
	await frames(3)
	check_eq(b._player_groups().size(), before, "and joined again")
	for g in b._player_groups():
		check(b._hud.markers._markers.has(g), "a marker over the joined group")


func test_settings_in_the_middle_of_a_battle() -> void:
	## The battle waits, the quality changes at once, and Esc goes back one sheet at a time.
	var b := await _open()
	b._hud._setup._go()
	if not await _field(b):
		return
	await key(KEY_ENTER)
	await key(KEY_ESCAPE)
	await press(b._hud._setup, "Settings")
	var was := b.sim.time
	for q: String in ["Low", "High", "Medium"]:
		await press(b._hud._settings, q)
		var flora: BattleFlora = b._scenery.find_children("*", "BattleFlora", true, false)[0]
		var piece := flora._grown[0].multimesh
		check_eq(piece.visible_instance_count, int(piece.instance_count * minf(1.0, float(Graphics.of("grass")) / flora._grass_made)), "grass at " + q)
		check_eq(b._day.env.ssao_enabled, Graphics.of("ssao"), "shade in the corners at " + q)
		check_eq(b._day.sun.directional_shadow_max_distance, float(Graphics.of("shadow_battle")), "reach of the shadows at " + q)
	check_eq(b.sim.time, was, "the battle waited")
	await key(KEY_ESCAPE)
	check(b._hud._settings == null and b._hud._setup.visible, "Esc: back to the battle menu")
	await key(KEY_ESCAPE)
	check(not b._hud._setup.visible, "Esc again: back to the battle")
	await wait(0.2)
	check(b.sim.time > was, "which goes on")


func test_a_saved_battle_comes_back() -> void:
	var b := await _open()
	var s := b._hud._setup
	s.set_mode("sandbox")
	s._go()
	if not await _field(b):
		return
	var path := b.save_battle("My test battle with quite a long name of its own")
	check(path != "", "saved")
	b._hud.show_setup(true)
	s.set_mode("scenarios")
	await wait(0.8)
	check_eq(s.user_battles.size(), 1, "it is in the list")
	await fits("simulator with a battle of his own")
	s.pick_scenario(s.scenarios.size())
	s._go()
	if await _field(b):
		await key(KEY_ENTER)
		await frames(4)
		check_eq(b.sim.phase, "battle", "and it can be fought")
	b._hud.show_setup(true)
	await press(s, "✕")
	check(not FileAccess.file_exists(path), "and thrown away")


func test_play_again_and_again() -> void:
	## Many battles in one sitting: nothing is left behind.
	var b := await _open()
	b._hud._setup._go()
	if not await _field(b):
		return
	var nodes := 0
	for i in 4:
		await key(KEY_ENTER)
		b.sim.result = "victory"
		await wait(0.3)
		await press(b._hud._result, "Play again")
		await until(func() -> bool: return b.sim != null and b.sim.phase == "deploy" and b._thread == null, 60.0, "a new battle")
		await wait(1.0)
		if i == 1:
			nodes = int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	var more := int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)) - nodes
	check(more < 30, "no nodes pile up from battle to battle (%d more)" % more)
	check(b.find_children("*", "BattleSteps", true, false).size() == 1, "only the steps of this battle are heard")
	check(b.find_children("*", "BattleSounds", true, false).size() == 1, "and only its blows")
