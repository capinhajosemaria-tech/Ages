extends SceneTree
## Takes the pictures of the scenarios for the Combat Simulator's cards (assets/ui/maps/<id>.jpg), from
## the real maps with both armies drawn up. Run it again when a map changes, like ui_shot.gd:
## godot --path game --rendering-driver vulkan --resolution 1280x720 -s res://tools/scenario_photo.gd -- <folder> [scenario id ...]

## Where the camera stands: [distance / half the map, yaw, pitch, how far south it looks / half the map].
const VIEW := [0.95, 0.5, -36.0]
const OWN_VIEW := {"war": [0.6, 0.3, -29.0, 0.42], "siege": [0.72, 0.45, -30.0], "hold_the_fort": [0.68, 2.9, -30.0]}


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	Graphics.for_photo(root)
	(root.get_node("Screens") as CanvasLayer).visible = false
	var args := OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute(args[0])
	var b: BattleScene = (load("res://battle/battle.tscn") as PackedScene).instantiate()
	root.add_child(b)
	await process_frame
	for sc: Dictionary in GameData.read_json("res://data/common/scenarios.json")["scenarios"]:
		if args.size() > 1 and not String(sc["id"]) in args:
			continue
		b.start_battle([], "common/maps/%s.json" % sc["map"], sc)
		b._hud.hide_setup()
		b._hud.visible = false
		b._overlay.visible = false
		var view: Array = OWN_VIEW.get(sc["id"], VIEW)
		var half: float = b.sim.terrain.half()
		b._camera.max_distance = 400.0
		b._camera.distance = half * float(view[0])
		b._camera.yaw = float(view[1])
		b._camera.pitch = deg_to_rad(float(view[2]))
		b._camera.position = Vector3(0, 0, half * (float(view[3]) if view.size() > 3 else 0.05))
		for k in 4:
			await process_frame
		await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		img.resize(960, 540, Image.INTERPOLATE_LANCZOS)
		img.save_jpg(args[0].path_join(String(sc["id"]) + ".jpg"), 0.88)
		print("photo ", sc["id"])
	quit()
