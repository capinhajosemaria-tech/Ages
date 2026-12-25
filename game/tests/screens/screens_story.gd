extends ScreenCase
## The story from the menu to the village: its paintings, the battle at the ford with the Shaman's cards,
## played by somebody who only does what the cards say, skipped, lost and tried again.

const MENU := "res://ui/main_menu.tscn"
const BATTLE := "res://battle/battle.tscn"
const VILLAGE := "res://city/city.tscn"


func _ford(tips := true) -> BattleScene:
	tree.root.size = SHAPES[0]
	GameSettings.tips = tips
	BattleScene.encounter = StoryScene.FORD.duplicate()
	var b := await open(BATTLE) as BattleScene
	await until(func() -> bool: return b.sim != null and b._thread == null, 60.0, "the ford to load")
	await frames(3)
	return b


func _fight(b: BattleScene, hand: Apprentice, seconds: float, pace := 6.0) -> bool:
	## To the end of the battle, faster than the clock.
	Engine.time_scale = pace
	var end := Time.get_ticks_msec() + int(seconds * 1000.0)
	while b.sim.result == "" and Time.get_ticks_msec() < end:
		if hand != null:
			hand.act(b.get_process_delta_time())
		await tree.process_frame
	Engine.time_scale = 1.0
	return b.sim.result != ""


func _panels(b: BattleScene) -> Dictionary:
	var h := b._hud
	return {"the card": b._teacher._card, "the top bar": h._top, "the order bar": h._bar, "the map": h._minimap, "the groups": h._roster, "Start battle": h._deploy, "the music button": h._music_btn}


func test_the_whole_way_with_the_mouse() -> void:
	## Menu, paintings, the ford skipped, paintings, village: clicked through as a player would.
	tree.root.size = SHAPES[0]
	GameSettings.tips = true
	var menu: MainMenu = await open(MENU)
	await wait(2.0)
	await click(menu.buttons["story"].get_global_rect().get_center())
	await wait(0.5)
	check(menu._sheet != null, "Story Mode opens from the menu with a click")
	for b in buttons(menu._sheet):
		if name_of(b) == "Begin the story":
			await click(b.get_global_rect().get_center())
	if not await scene_is(StoryScene.SCENE):
		return
	await _through_the_paintings("flight")
	if not await scene_is(BATTLE):
		return
	var b := tree.current_scene as BattleScene
	await until(func() -> bool: return b.sim != null and b._thread == null, 60.0, "the ford to load")
	await wait(1.5)
	await click(b._hud._deploy._skip.get_global_rect().get_center())
	if not await scene_is(StoryScene.SCENE):
		return
	check(StoryScene.held, "a battle skipped counts as won")
	await _through_the_paintings("landing")
	if not await scene_is(VILLAGE):
		return
	await wait(1.0)
	check_eq((tree.current_scene as CityScene).sim.time < 5.0, true, "and a new village begins")


func _through_the_paintings(part: String) -> void:
	await wait(1.3)
	var s := tree.current_scene as StoryScene
	check_eq(StoryScene.chapter, part, "this part of the story")
	var n := s._panels.size()
	for i in n:
		check_eq(s.page, i, "%s, picture %d" % [part, i])
		await click(Vector2(700, 400))
		check_eq(s._words.visible_ratio, 1.0, "the first click shows all of the text")
		check_eq(s.page, i, "and does not turn the page")
		await click(s._on.get_global_rect().get_center())


func test_paintings_fit() -> void:
	GameSettings.tips = true
	for part: String in ["flight", "landing"]:
		for won: bool in [true, false]:
			StoryScene.chapter = part
			StoryScene.held = won
			var s := await open(StoryScene.SCENE) as StoryScene
			for i in s._panels.size():
				await wait(0.3)
				s._words.visible_ratio = 1.0
				await fits("%s %d" % [part, i])
				var view := tree.root.get_visible_rect()
				check(view.encloses(s._words.get_global_rect()) and s._words.get_global_rect().size.y < 170.0, "%s %d: the words fit in their place (%s)" % [part, i, s._words.get_global_rect().size])
				if i + 1 < s._panels.size():
					s._writing.kill()
					s.turn()


func test_the_ford_played_by_the_card() -> void:
	## Whoever only clicks what is lit and presses the keys on the card holds the ford.
	var b := await _ford()
	var hand := Apprentice.at(b)
	check(await _fight(b, hand, 100.0), "the battle comes to an end")
	check_eq(b.sim.result, "victory", "he wins (%d men left; %s)" % [32 - b.sim.losses[0], hand.cards])
	for id: String in ["look", "pick", "ford", "ford_too", "hold", "start", "stones", "charge", "slingers", "last"]:
		check(id in hand.cards, "he saw the card \"%s\"" % id)
	check_eq(b._story.gone, 3, "all three rafts are away")
	await wait(3.0)
	await fits("the ford held")
	await press(b._hud._result, "Go on")
	if await scene_is(StoryScene.SCENE):
		check(StoryScene.held and StoryScene.chapter == "landing", "the tale goes on from the good end")


func test_the_ford_lost_and_tried_again() -> void:
	## Nobody gives an order: it is lost, tried again (without what he knows by now), lost, and the tale goes on.
	var b := await _ford()
	b.call("_start_fight")
	check(await _fight(b, null, 60.0, 8.0), "the battle comes to an end")
	check_eq(b.sim.result, "defeat", "nobody holds a ford by looking on")
	await wait(3.0)
	await fits("the ford lost")
	await press(b._hud._result, "Try again")
	await until(func() -> bool: return b.sim != null and b._thread == null and b.sim.result == "", 60.0, "the ford again")
	check(b._teacher.guide.again, "the Shaman knows he has been here before")
	await until(func() -> bool: return b._teacher._card.shows() == "again", 8.0, "her to say so")
	check(b.sim.team_strength[BattleSim.ENEMY] < 0.5, "his foes are a little weaker")
	b.call("_start_fight")
	check(await _fight(b, null, 60.0, 8.0), "the battle comes to an end again")
	await wait(1.0)
	if b.sim.result == "defeat":
		await press(b._hud._result, "Go on")
		if await scene_is(StoryScene.SCENE):
			check(not StoryScene.held, "the tale tells that the ford fell")


func test_cards_and_panels() -> void:
	## Every step's card in every shape of window and size of interface: nothing covers anything.
	var b := await _ford()
	b._camera.end_sweep()
	await wait(1.0)
	for k: float in [1.0, 1.2, 0.9]:
		GameSettings.ui_size = k
		GameSettings.apply_graphics(tree.root)
		b.call("_select_group", b.sim.groups_of(BattleSim.PLAYER)[0], false)
		for s: Dictionary in b._teacher.guide.steps + b._teacher.guide.tips:
			var alone := s.duplicate(true)
			for word: String in ["only", "when", "drop"]:
				alone.erase(word)
			for t: Dictionary in alone.get("tasks", []):
				t["when"] = "never"
			alone["id"] = "%s at %.1f" % [s["id"], k]
			b._teacher.guide = Guide.new({"steps": [alone]}, func(_w: String) -> bool: return false)
			b._teacher.guide.step(0.1)
			b._teacher.guide._since = 13.0
			await frames(4)
			if k == 1.0:
				await fits("card " + String(s["id"]))
			await apart("card %s at %.1f" % [s["id"], k], _panels(b))
			await arrow_free("card %s at %.1f" % [s["id"], k], b._teacher._beacon)
	GameSettings.ui_size = 1.0
	GameSettings.apply_graphics(tree.root)


func test_without_the_shaman() -> void:
	## Tips off: no cards, no lights, and the waves come by their own clock.
	var b := await _ford(false)
	b._camera.end_sweep()
	await wait(1.5)
	check_eq(b._teacher._card.shows(), "", "no card")
	check(not b._teacher._beacon.visible, "no light")
	b.call("_start_fight")
	Engine.time_scale = 8.0
	await until(func() -> bool: return b.sim.waves.came >= 1 or b.sim.result != "", 40.0, "the second wave")
	GameSettings.tips = true
	await wait(8.0)
	Engine.time_scale = 1.0
	check(b._teacher._card.shows() != "" or b.sim.result != "", "turned on again in the middle of it, she speaks")
	b.selected_soldiers.clear()
	await key(KEY_ESCAPE)
	await fits("the ford, menu open")
	await press(b._hud._pause, "Skip the battle")
	await scene_is(StoryScene.SCENE)


func test_out_to_the_main_menu_and_in_again() -> void:
	## The story can be left in the middle of the battle, and nothing of it stays in the simulator.
	var b := await _ford()
	b._camera.end_sweep()
	b.call("_start_fight")
	await wait(1.0)
	b.selected_soldiers.clear()
	await key(KEY_ESCAPE)
	await fits("the ford, menu open")
	await press(b._hud._pause, "Main menu")
	if not await scene_is(MENU):
		return
	check(BattleScene.encounter.is_empty(), "the story is over for now")
	await wait(1.2)
	(tree.current_scene as MainMenu)._on_pressed("simulator")
	if not await scene_is(BATTLE):
		return
	await wait(1.2)
	check((tree.current_scene as BattleScene)._hud._setup.visible, "the simulator opens as ever")


func test_keys_and_clicks_at_random() -> void:
	## A child at the keyboard: nothing he does may break the lesson or leave it stuck.
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var b := await _ford()
	Engine.time_scale = 5.0
	var keys := [KEY_SPACE, KEY_T, KEY_H, KEY_R, KEY_L, KEY_C, KEY_X, KEY_J, KEY_I, KEY_F, KEY_G, KEY_V, KEY_Z, KEY_B, KEY_ENTER, KEY_ESCAPE, KEY_1, KEY_2, KEY_3]
	for i in 260:
		if b.sim == null or not is_instance_valid(b) or b.sim.result != "":
			break
		if rng.randf() < 0.45:
			await key(keys[rng.randi() % keys.size()])
		else:
			await click(Vector2(rng.randf_range(20, 1900), rng.randf_range(110, 900)), MOUSE_BUTTON_LEFT if rng.randf() < 0.8 else MOUSE_BUTTON_RIGHT)
		if tree.current_scene != b:
			break
	Engine.time_scale = 1.0
	check(true, "still standing")
