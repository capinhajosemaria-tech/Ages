extends SceneTree
## Photographs the story (run like ui_shot.gd): -- <folder> [panels] [lost] [menu] [sail] [ford:<card>[@<s>][:<card> ...]] [village:<card> ...]
## The battle and the village's first steps are played by the Apprentice of the tests, who does what the cards
## say; a picture is taken when that card (its id in common/story/ford.json or village.json, or a number:
## seconds of battle) has been on the screen for so many seconds (1). "+tool" after a card of the village: the
## picture waits until he has what the card speaks of in hand. sail: the opening of the battle, and the
## first raft leaving. The land is not drawn in between, so it doesn't take long.

var out := ""


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	Graphics.for_photo(root)
	var args := OS.get_cmdline_user_args()
	out = args[0]
	DirAccess.make_dir_recursive_absolute(out)
	(root.get_node("Screens") as CanvasLayer).visible = false
	for i in range(1, args.size()):
		var a := args[i].split(":")
		match a[0]:
			"ford":
				await _ford(a.slice(1))
			"village":
				await _village(a.slice(1))
			"sail":
				await _sail()
			"menu":
				await _menu()
			_:
				await _panels(a[0] == "lost")
	quit()


func _panels(lost: bool) -> void:
	for part in ["landing"] if lost else ["flight", "landing"]:
		StoryScene.chapter = part
		StoryScene.held = not lost
		var s: StoryScene = (load(StoryScene.SCENE) as PackedScene).instantiate()
		root.add_child(s)
		for i in s._panels.size():
			await create_timer(4.0).timeout
			await _shot("%s_%d%s" % [part, i, "_lost" if lost else ""])
			if i + 1 < s._panels.size():
				s._words.visible_ratio = 1.0
				s._writing.kill()
				s.turn()
		s.free()


func _ford(cards: PackedStringArray) -> void:
	BattleScene.encounter = StoryScene.FORD.duplicate()
	var b: BattleScene = (load("res://battle/battle.tscn") as PackedScene).instantiate()
	root.add_child(b)
	while b.sim == null or b._thread != null:
		await process_frame
	var hand := Apprentice.at(b)
	root.disable_3d = true
	Engine.time_scale = 4.0
	for c in cards:
		var id := c.get_slice("@", 0)
		var hold := float(c.get_slice("@", 1)) if "@" in c else 1.0
		var seen := 0.0
		while b.sim.result == "" or id == "result":
			var dt := b.get_process_delta_time()
			var on: bool = (b.sim.result != "") if id == "result" else (b.sim.phase == "battle" and b.sim.time >= float(id)) if id.is_valid_float() else b._teacher._card.shows() == id
			seen += dt if on else 0.0
			if on and seen >= hold:
				break
			if not on or id.is_valid_float():
				hand.act(dt)
			await process_frame
		Engine.time_scale = 1.0
		root.disable_3d = false
		await _shot("ford_" + c.replace("@", "_"))
		root.disable_3d = true
		Engine.time_scale = 4.0
	Engine.time_scale = 1.0
	root.disable_3d = false
	b.queue_free()
	await process_frame


func _village(cards: PackedStringArray) -> void:
	CityScene.open_save = ""
	GameSettings.edge_scroll = false
	var c: CityScene = (load("res://city/city.tscn") as PackedScene).instantiate()
	root.add_child(c)
	await process_frame
	var hand := Apprentice.at(c)
	root.disable_3d = true
	Engine.time_scale = 4.0
	for card in cards:
		var id := card.get_slice("@", 0).get_slice("+", 0)
		var hold := float(card.get_slice("@", 1)) if "@" in card else 1.0
		var in_hand := "+tool" in card
		var seen := 0.0
		while not c._teacher.guide.finished():
			var dt := c.get_process_delta_time()
			var on := c._teacher._card.shows() == id and (not in_hand or c.tool == id or c.picked != null)
			seen += dt if on else 0.0
			if on and seen >= hold:
				break
			if not on:
				hand.act(dt)
			await process_frame
		Engine.time_scale = 1.0
		root.disable_3d = false
		await _shot("village_" + card.replace("@", "_").replace("+", "_"))
		root.disable_3d = true
		Engine.time_scale = 4.0
	Engine.time_scale = 1.0
	root.disable_3d = false
	c.queue_free()
	await process_frame


func _sail() -> void:
	## The sweep that opens the battle, over the rafts, and the first of them on its way.
	BattleScene.encounter = StoryScene.FORD.duplicate()
	var b: BattleScene = (load("res://battle/battle.tscn") as PackedScene).instantiate()
	root.add_child(b)
	while b.sim == null or b._thread != null:
		await process_frame
	await _shot("sail_open")
	b.view().end_sweep()
	b.view().position = Vector3(0, 0, FordStory.SHORE - 6.0)
	b.view().distance = 30.0
	b.view().pitch = deg_to_rad(-24.0)
	b.view().yaw = PI * 0.12
	b._story._rafts[0]["since"] = 0.0
	b._story.gone = 1
	root.disable_3d = true
	Engine.time_scale = 4.0
	await create_timer(9.0).timeout
	Engine.time_scale = 1.0
	root.disable_3d = false
	b._hud.visible = false
	await _shot("sail_first_raft")
	b.queue_free()
	await process_frame


func _menu() -> void:
	var m: MainMenu = (load("res://ui/main_menu.tscn") as PackedScene).instantiate()
	root.add_child(m)
	await create_timer(2.5).timeout
	await _shot("menu")
	m.buttons["story"].emit_signal("pressed")
	await create_timer(1.0).timeout
	await _shot("menu_story")
	m.queue_free()
	await process_frame


func _shot(name: String) -> void:
	for i in 2:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join(name + ".png"))
	print("shot ", name, " at ", Time.get_ticks_msec() / 1000, " s")
