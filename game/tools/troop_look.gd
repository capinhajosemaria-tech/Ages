extends SceneTree
## The troops close by on a battle map, in every pose (run like ui_shot.gd): -- <folder> [distance] [x offset] [yaw]

const UNITS := ["spear_warrior", "slinger", "hunter"]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	Graphics.for_photo(root)
	var args := OS.get_cmdline_user_args()
	var b: BattleScene = (load("res://battle/battle.tscn") as PackedScene).instantiate()
	root.add_child(b)
	await process_frame
	b.start_battle([[{"unit": "slinger", "groups": 1, "size": 1, "era": "tribal"}], [{"unit": "slinger", "groups": 1, "size": 1, "era": "tribal"}]], "common/maps/farmstead.json", {})
	b._hud.hide_setup()
	b._hud.visible = false
	b.set_process(false)
	var t := b.sim.terrain
	var men := Men.new()
	b.add_child(men)
	var mid := Vector2(-18, 16)
	b._camera.distance = float(args[1]) if args.size() > 1 else 9.0
	b._camera.pitch = deg_to_rad(-20.0)
	b._camera.yaw = float(args[3]) if args.size() > 3 else 0.0
	b._camera.position = Vector3(mid.x + (float(args[2]) if args.size() > 2 else 0.0), 0, mid.y)
	for frame in 4:
		await process_frame
		men.begin()
		for army in 2:
			for u in 3:
				# At ease, walking, ready, striking, shield wall, fallen.
				for pose in 6:
					var how: Color = [Men.doing(0.1 * u, 0, 0, 0, 0, 0, false), Men.doing(0.2, 1, 0, 0, 0, 0, false), Men.doing(0.3, 0, 0, 0, 0, 1, false),
						Men.doing(0.3, 0, 0, 0.35, 0, 1, false), Men.doing(0, 0, 1, 0, 0, 1, false), Men.doing(0, 0, 0, 0, 1, 0, false)][pose]
					var p := mid + Vector2(-4.0 + pose * 1.6 + army * 11.0, -3.0 + u * 2.6)
					men.place(UNITS[u], BattleViews.TEAM_COLORS[army], Vector3(p.x, t.height(p), p.y), 2.7, 0.96 + 0.007 * ((pose * 5 + u * 3 + army) % 16), how)
		men.show_all()
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(args[0].path_join("troops.png"))
	quit()
