extends SceneTree
## The same view at each graphics quality, with what it costs to draw (run like ui_shot.gd):
## -- <folder> <village|battle> [hour] [frames]. Prints draw calls, triangles, video memory and the time of a
## whole frame (in the cloud the processor draws: only good for comparing the levels, with nothing else running).
## Changes the quality in the middle of the game, as the Settings screen does, from high down to low.


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var hour := float(args[2]) if args.size() > 2 else 16.5
	var frames := int(args[3]) if args.size() > 3 else 4
	DirAccess.make_dir_recursive_absolute(args[0])
	(root.get_node("Screens") as CanvasLayer).visible = false
	GameSettings.quality = "high"
	GameSettings.apply_graphics(root)
	if args[1] == "village":
		_village(hour)
	else:
		await _battle(hour)
	for level: String in ["high", "medium", "low"]:
		GameSettings.quality = level
		GameSettings.apply_graphics(root)
		for i in 4:
			await RenderingServer.frame_post_draw
		var from := Time.get_ticks_msec()
		for i in frames:
			await RenderingServer.frame_post_draw
		var ms := float(Time.get_ticks_msec() - from) / frames
		root.get_texture().get_image().save_jpg(args[0].path_join("%s_%s.jpg" % [args[1], level]), 0.92)
		print("%s %s: draws %d, triangles %d, video memory %d MB, frame %.0f ms" % [args[1], level,
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
			int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576.0), ms])
	quit()


func _village(hour: float) -> void:
	var city: CityScene = (load("res://city/city.tscn") as PackedScene).instantiate()
	root.add_child(city)
	city._hud.close_sheet()
	city._hud.visible = false
	var s := city.sim
	s.stock.merge({"food": 900.0, "wood": 2000.0}, true)
	s.build_road(Vector2(62, -48.5), Vector2(80, -70))
	for x: Array in [["hut", Vector2(24, -43)], ["woodcutter", Vector2(54, -42)], ["hut", Vector2(46, -34)], ["gatherers", Vector2(56, -55)], ["war_camp", Vector2(16, -62)]]:
		s.place(x[0], x[1])
	for b in s.buildings:
		b.built = 999.0
	city._process(0.0)
	city.set_process(false)
	city._day.set_hour(hour)
	city._camera.position = city._view.pos3(Vector2(34, -50))
	city._camera.distance = 62.0
	city._camera.yaw = 0.3


func _battle(hour: float) -> void:
	var b: BattleScene = (load("res://battle/battle.tscn") as PackedScene).instantiate()
	root.add_child(b)
	await process_frame
	var army := [{"unit": "spear_warrior", "groups": 4, "size": 12, "era": "tribal"}, {"unit": "slinger", "groups": 2, "size": 12, "era": "tribal"}, {"unit": "hunter", "groups": 2, "size": 12, "era": "tribal"}]
	b.start_battle([army, army], "common/maps/war.json", {"attacker": "both", "control": "watch", "hour": hour})
	b._hud.hide_setup()
	b._hud.visible = false
