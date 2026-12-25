extends SceneTree
## Films a battle a frame at a time, on one sheet, to look at how the men move (run like ui_shot.gd):
## -- <out.png> <first_blood|siege|... scenario id, or bronze> <start s> <frames> <seconds between> [distance] [yaw] [x,z] [pitch]
## Start 0: once a good fight is on; below 0: that long after the end. Without x,z the camera looks at the thick of the fight. The AI commands both sides. The size of a
## picture is that of the window (--resolution 480x300), five to a row.


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	Graphics.for_photo(root)
	var args := OS.get_cmdline_user_args()
	var b: BattleScene = (load("res://battle/battle.tscn") as PackedScene).instantiate()
	GameSettings.motion = false
	root.add_child(b)
	await process_frame
	var sc: Dictionary = {}
	for s: Dictionary in GameData.read_json("res://data/common/scenarios.json")["scenarios"]:
		if s["id"] == args[1]:
			sc = s.duplicate(true)
	if not sc.is_empty():
		sc["control"] = "watch"
	if sc.is_empty():
		# bronze: two armies of that age in the open.
		var army := []
		for unit: String in ["bronze_spearman", "axeman", "archer"]:
			army.append({"unit": unit, "groups": 2, "size": 9, "era": args[1]})
		b.start_battle([army, army.duplicate(true)], "common/maps/farmstead.json", {"control": "watch"})
	else:
		b.start_battle([], "common/maps/%s.json" % sc["map"], sc)
	b._hud.hide_setup()
	b._hud.visible = false
	b.sim.start_battle()
	b.set_process(false)
	b._camera.set_process(false)
	var start := float(args[2])
	var frames := int(args[3])
	var gap := float(args[4])
	while b.sim.result == "" and (start < 0.0 or b.sim.time < start if start != 0.0 else _fighting(b.sim).size() < (6 if sc.is_empty() else 14)):
		_advance(b, 1.0 / 30.0)
	for i in int(-start * 30.0):
		_advance(b, 1.0 / 30.0)
	b._camera.distance = float(args[5]) if args.size() > 5 else 9.0
	b._camera.yaw = float(args[6]) if args.size() > 6 else 0.6
	b._camera.pitch = deg_to_rad(float(args[8]) if args.size() > 8 else -24.0)
	var at := _thick(b.sim)
	if start < 0.0:
		var left := b.sim.groups.filter(func(g: BattleGroup) -> bool: return g.on_field())
		at = (left[0] as BattleGroup).centroid()
	if args.size() > 7 and args[7] != "-":
		var xz := args[7].split_floats(",")
		at = Vector2(xz[0], xz[1])
	b._camera.position = Vector3(at.x, 0, at.y)
	b._camera.set_process(true)
	var cell: Vector2i = root.size
	print("filming at ", at, ", ", b.sim.time, " s, ", _fighting(b.sim).size(), " men fighting")
	for i in 6:   # the screen comes out of the dark, and the shadows settle
		await process_frame
	var sheet := Image.create(cell.x * 5, cell.y * ceili(frames / 5.0), false, Image.FORMAT_RGB8)
	for i in frames:
		await process_frame
		await process_frame
		await RenderingServer.frame_post_draw
		var shot := root.get_texture().get_image()
		shot.convert(Image.FORMAT_RGB8)
		sheet.blit_rect(shot, Rect2i(Vector2i.ZERO, cell), Vector2i((i % 5) * cell.x, int(i / 5.0) * cell.y))
		var left := gap
		while left > 0.0001:
			_advance(b, minf(left, 1.0 / 60.0))
			left -= 1.0 / 60.0
	print("ended at ", b.sim.time, " s")
	sheet.save_png(args[0])
	quit()


func _advance(b: BattleScene, dt: float) -> void:
	b._process(dt / float(BattleScene.SPEEDS[b.speed_mode]))


static func _thick(sim: BattleSim) -> Vector2:
	## Where most blows fall: the man in a fight with the most fighting men round him.
	var best := Vector2.ZERO
	var most := -1
	var men := _fighting(sim)
	for s in men:
		var n := 0
		for o in men:
			if o.pos.distance_squared_to(s.pos) < 16.0:
				n += 1
		if n > most:
			most = n
			best = s.pos
	return best


static func _fighting(sim: BattleSim) -> Array[BattleSoldier]:
	var men: Array[BattleSoldier] = []
	for g in sim.groups:
		for s in g.soldiers:
			if s.on_field() and s.swing < 2.0 and not g.is_ranged():
				men.append(s)
	return men
