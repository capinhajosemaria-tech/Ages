extends SceneTree
## Looks at battle maps with armies drawn up, without the menus (run like ui_shot.gd):
## -- <folder> <map>[:distance[:yaw[:x,z[:pitch[:hour]]]]] ...


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	Graphics.for_photo(root)
	var args := OS.get_cmdline_user_args()
	(root.get_node("Screens") as CanvasLayer).visible = false
	var b: BattleScene = (load("res://battle/battle.tscn") as PackedScene).instantiate()
	root.add_child(b)
	await process_frame
	var army := [{"unit": "spear_warrior", "groups": 2, "size": 10, "era": "tribal"}, {"unit": "hunter", "groups": 1, "size": 8, "era": "tribal"}]
	# BIG=1: 96 men a side, for counting what a big battle costs to draw.
	if OS.get_environment("BIG") != "":
		army = [{"unit": "spear_warrior", "groups": 4, "size": 12, "era": "tribal"}, {"unit": "slinger", "groups": 2, "size": 12, "era": "tribal"}, {"unit": "hunter", "groups": 2, "size": 12, "era": "tribal"}]
	var shown := ""
	for i in range(1, args.size()):
		var a := args[i].split(":")
		if a[0] != shown:
			var from := Time.get_ticks_msec()
			b.start_battle([army, army], "common/maps/%s.json" % a[0], {"attacker": "both", "control": "watch", "difficulty": "even", "layouts": ["line", "line"]})
			print(a[0], " open ms ", Time.get_ticks_msec() - from)
			shown = a[0]
		b._hud.hide_setup()
		b._hud.visible = false
		if a.size() > 1:
			b._camera.distance = float(a[1])
		if a.size() > 2:
			b._camera.yaw = float(a[2])
		if a.size() > 3:
			var at := a[3].split_floats(",")
			b._camera.position = Vector3(at[0], 0, at[1])
		if a.size() > 4:
			b._camera.pitch = deg_to_rad(float(a[4]))
		if a.size() > 5:
			b._day.set_hour(float(a[5]))
		for k in 3:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(args[0].path_join("%s_%d.png" % [a[0], i]))
		print(args[i], " draws ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " tris ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	quit()
