extends SceneTree
## Reference renders of the 0.1.26 soldier figures (needs a window: xvfb-run ... --rendering-driver opengl3).
## godot --path game --rendering-driver opengl3 --resolution 1600x900 -s res://tools/soldier_ref.gd -- <out_dir>

const BLUE := Color(0.22, 0.4, 0.85)
const RED := Color(0.78, 0.2, 0.14)
var out := "/tmp"


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out = args[0]
	_render.call_deferred()


func _scene(ground_col: Color) -> Node3D:
	var w := Node3D.new()
	root.add_child(w)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.72, 0.8, 0.86)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.75, 0.78, 0.85)
	env.ambient_light_energy = 0.35
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	w.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -35, 0)
	sun.light_energy = 0.85
	sun.shadow_enabled = true
	w.add_child(sun)
	var g := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(80, 80)
	g.mesh = pm
	var gm := StandardMaterial3D.new()
	gm.albedo_color = ground_col
	gm.roughness = 1.0
	g.material_override = gm
	w.add_child(g)
	return w


func _shot(file: String) -> void:
	for i in 6:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out + "/" + file)


func _render() -> void:
	# 1: pose sheet. Spear warrior: idle, walk, attack, block, shield wall, falling; then slinger and hunter.
	var w := _scene(Color(0.22, 0.34, 0.13))
	var cam := Camera3D.new()
	cam.fov = 36
	w.add_child(cam)
	cam.position = Vector3(0.0, 2.8, 12.5)
	cam.look_at(Vector3(0.0, 0.6, 0))
	var poses := [["spear_warrior", "idle", 0.0], ["spear_warrior", "walk", 0.25], ["spear_warrior", "attack", 0.0],
		["spear_warrior", "block", 0.0], ["spear_warrior", "wall", 0.0], ["spear_warrior", "fall", 0.55],
		["slinger", "attack", 0.0], ["hunter", "attack", 0.0]]
	for i in poses.size():
		var p: Array = poses[i]
		var f := SoldierFigures.build(p[0], BLUE if i < 6 else (BLUE if i == 6 else BLUE))
		SoldierFigures.pose(f, p[1], p[2])
		var r: Node3D = f["root"]
		r.position = Vector3(-5.6 + i * 1.6, 0, 0)
		r.rotation.y = PI + 0.55
		var lb := Label3D.new()
		lb.text = ["idle", "walk", "attack", "block", "shield wall", "fall", "slinger", "hunter"][i]
		lb.font_size = 40
		lb.outline_size = 10
		lb.position = Vector3(-5.6 + i * 1.6, 0.05, 0.9)
		lb.rotation.x = -0.25
		w.add_child(lb)
		w.add_child(r)
	await _shot("soldados-poses.png")
	w.queue_free()
	await process_frame
	# 2: two groups clashing, seen from the battle camera height, men mixed Bad North style.
	w = _scene(Color(0.22, 0.34, 0.13))
	cam = Camera3D.new()
	cam.fov = 40
	w.add_child(cam)
	cam.position = Vector3(13, 8, 3)
	cam.look_at(Vector3(0, 0.4, 0))
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	for team in 2:
		for i in 12:
			var unit := "spear_warrior"
			var f := SoldierFigures.build(unit, BLUE if team == 0 else RED)
			var r: Node3D = f["root"]
			var x := rng.randf_range(-4.5, 4.5)
			var z := (1.0 if team == 0 else -1.0) * rng.randf_range(0.3, 3.2)
			r.position = Vector3(x, 0, z)
			var look := Vector3(x + rng.randf_range(-1.5, 1.5), 0, -z * 0.5)
			r.rotation.y = atan2(-(look.x - x), -(look.z - z))
			var pz := ["attack", "block", "attack", "walk", "idle", "wall"]
			var pose_name: String = pz[rng.randi() % pz.size()]
			if i == 11 and team == 1:
				pose_name = "fall"
			SoldierFigures.pose(f, pose_name, rng.randf() if pose_name == "walk" else 0.8)
			w.add_child(r)
	# Slingers behind the blue line.
	for i in 5:
		var f := SoldierFigures.build("slinger", BLUE)
		SoldierFigures.pose(f, "attack" if i % 2 == 0 else "idle")
		var r: Node3D = f["root"]
		r.position = Vector3(-3 + i * 1.5, 0, 6.5 + (i % 2) * 0.6)
		w.add_child(r)
	await _shot("soldados-grupo.png")
	quit()
