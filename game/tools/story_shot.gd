extends SceneTree
## Photographs the story (run like ui_shot.gd): -- <folder> [panels] [lost] [menu] [ford:<card>[@<s>][:<card> ...]]
## The battle is played by the Apprentice of the tests, who does what the cards say; a picture is taken when
## that card (its id in common/story/ford.json, or a number: seconds of battle) has been on the screen for so
## many seconds (1). The land is not drawn in between, so it doesn't take long.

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
		if a[0] == "ford":
			await _ford(a.slice(1))
		else:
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


func _shot(name: String) -> void:
	for i in 2:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join(name + ".png"))
	print("shot ", name, " at ", Time.get_ticks_msec() / 1000, " s")
