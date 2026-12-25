extends SceneTree
## Screenshot of a live battle for checking looks (cloud: xvfb-run ... --rendering-driver opengl3).
## godot --path game --rendering-driver opengl3 --resolution 1600x900 -s res://tools/battle_shot.gd -- <out.png> [seconds]

var out := "/tmp/battle.png"
var secs := 14.0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out = args[0]
	if args.size() > 1:
		secs = float(args[1])
	_run.call_deferred()


func _run() -> void:
	Graphics.for_photo(root)
	var b: Node = (load("res://battle/battle.tscn") as PackedScene).instantiate()
	root.add_child(b)
	await process_frame
	var armies := [[{"unit": "spear_warrior", "groups": 2, "size": 10, "era": "tribal"}, {"unit": "slinger", "groups": 1, "size": 8, "era": "tribal"},
		{"unit": "hunter", "groups": 1, "size": 8, "era": "tribal"}],
		[{"unit": "spear_warrior", "groups": 2, "size": 10, "era": "tribal"}, {"unit": "hunter", "groups": 1, "size": 8, "era": "tribal"}]]
	b.call("start_battle", armies, "common/maps/war.json", {"attacker": "both", "control": "watch", "difficulty": "even", "layouts": ["line", "line"]})
	var hud: Node = b.get("_hud")
	hud.call("hide_setup")
	var sim: BattleSim = b.get("sim")
	if sim.phase == "deploy":
		sim.start_battle()
	var cam: Node3D = b.get("_camera")
	cam.set("distance", float(OS.get_environment("SHOT_DIST")) if OS.get_environment("SHOT_DIST") != "" else 48.0)
	while sim.time < secs:
		await process_frame
		var c := Vector2.ZERO
		var n := 0
		for g in sim.groups:
			if g.on_field() and not g.is_ranged():
				c += g.centroid()
				n += 1
		if n > 0:
			cam.position = Vector3(c.x / n, 0, c.y / n)
	# Select a slinger group and arm its Volley, to see the target rings.
	for g in sim.groups:
		if g.team == 0 and String(g.unit["id"]) == "slinger" and g.on_field():
			b.set("control", "both")
			b.call("_select_group", g, false)
			b.set("_armed_key", "F")
	for i in 8:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out)
	quit()
