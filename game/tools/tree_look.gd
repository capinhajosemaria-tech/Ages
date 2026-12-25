extends SceneTree
## Every tree and bush side by side on a meadow (run like ui_shot.gd):
## -- <folder> [view ...]

const ROW := ["pine_0", "oak_0", "birch", "pine_2", "oak_gold", "birch_gold", "oak_rust", "pine_1", "oak_1"]
const LOW := ["bush", "bush_berries", "bush_gold", "bush_rust"]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	Graphics.for_photo(root)
	(root.get_node("Screens") as CanvasLayer).visible = false
	var args := OS.get_cmdline_user_args()
	var b: BattleScene = (load("res://battle/battle.tscn") as PackedScene).instantiate()
	root.add_child(b)
	await process_frame
	b.start_battle([[{"unit": "slinger", "groups": 1, "size": 1, "era": "tribal"}], [{"unit": "slinger", "groups": 1, "size": 1, "era": "tribal"}]], "common/maps/farmstead.json", {})
	b._hud.hide_setup()
	b._hud.visible = false
	b._overlay.visible = false
	b.set_process(false)
	var t := b.sim.terrain
	for i in ROW.size():
		_stand(b, t, ROW[i], Vector2(-34.0 + i * 6.2, 24.0), i)
		_stand(b, t, ROW[i] + "_far", Vector2(-34.0 + i * 6.2, -34.0), i)
		if i % 2 == 0:
			_stand(b, t, LOW[int(i / 2.0) % 4], Vector2(-34.0 + i * 6.2 + 3.0, 28.5), i)
	var views := {"all": [Vector2(-9, 25), 40.0, -17.0], "left": [Vector2(-25, 25), 13.0, -14.0], "middle": [Vector2(-9, 25), 13.0, -14.0], "right": [Vector2(8, 25), 13.0, -14.0], "far": [Vector2(-9, -30), 40.0, -17.0], "above": [Vector2(-12, 25), 26.0, -48.0]}
	for view: String in args.slice(1) if args.size() > 1 else views.keys():
		b._camera.position = Vector3(views[view][0].x, 3.4, views[view][0].y)
		b._camera.distance = views[view][1]
		b._camera.pitch = deg_to_rad(views[view][2])
		b._camera.yaw = 0.0
		for frame in 4:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(args[0].path_join("trees_%s.png" % view))
	quit()


func _stand(b: Node, t: BattleTerrain, kind: String, p: Vector2, turn: float) -> void:
	b.add_child(Painted.many("nature/" + kind, [Transform3D(Basis(Vector3.UP, turn * 1.3), Vector3(p.x, t.height(p), p.y))], true))
