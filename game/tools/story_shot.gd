extends SceneTree
## Photographs the story (run like ui_shot.gd): -- <folder> [panels] [lost] [ford:<seconds>[:<seconds> ...]]
## The battle is played by the pupil of the tests, who does what the cards say; each <seconds> of battle is a
## picture (0 = the deployment). SEED=n for another fight.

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


func _ford(times: PackedStringArray) -> void:
	BattleScene.encounter = StoryScene.FORD.duplicate()
	var b: BattleScene = (load("res://battle/battle.tscn") as PackedScene).instantiate()
	root.add_child(b)
	while b.sim == null:
		await process_frame
	for t in times:
		if float(t) > 0.0 and b.sim.phase == "deploy":
			b.call("_start_fight")
		while b.sim.phase == "battle" and b.sim.time < float(t) and b.sim.result == "":
			await process_frame
		await create_timer(1.2 if float(t) > 0.0 else 2.5).timeout
		await _shot("ford_%s" % t)
	b.queue_free()
	await process_frame


func _shot(name: String) -> void:
	for i in 2:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join(name + ".png"))
	print("shot ", name)
