extends SceneTree
## Photographs a siege scenario as the player sees it (run like ui_shot.gd):
## -- <folder> <scenario id> <seconds>:<distance>:<yaw>:<x,z|fight>:<pitch>[:hud] ...   The AI commands both sides.


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	Graphics.for_photo(root)
	var args := OS.get_cmdline_user_args()
	(root.get_node("Screens") as CanvasLayer).visible = false
	var b: BattleScene = (load("res://battle/battle.tscn") as PackedScene).instantiate()
	root.add_child(b)
	await process_frame
	var sc: Dictionary = {}
	for s: Dictionary in GameData.read_json("res://data/common/scenarios.json")["scenarios"]:
		if s["id"] == args[1]:
			sc = s.duplicate(true)
	sc["control"] = "watch"
	b.start_battle([], "common/maps/%s.json" % sc["map"], sc)
	b._hud.hide_setup()
	b.sim.start_battle()
	b.speed_mode = "pause"
	for i in range(2, args.size()):
		var a := args[i].split(":")
		while b.sim.time < float(a[0]) and b.sim.result == "":
			for g in b.sim.groups:
				for s in g.soldiers:
					s.prev_pos = s.pos
			b._ai_player.update(b.sim)
			b.sim.step(b.sim.tick)
			if int(b.sim.time * 30.0) % 6 == 0:
				for e in b.sim.events:
					b._on_event(e)
				b.sim.events.clear()
				b._views.refresh(0.2, 0.2, 1.0, {}, [], false)
		b._hud.visible = a.size() > 5
		if a.size() > 5:
			b.control = "both"
			b._select_group(b.sim.groups_of(b.sim.fort_team)[2], false)
			b._aiming = false
		b._camera.distance = float(a[1])
		b._camera.yaw = float(a[2])
		var at := a[3].split_floats(",")
		if a[3] == "fight":
			at = PackedFloat64Array([b.sim.groups[0].centroid().x, b.sim.groups[0].centroid().y])
			# Wherever men are at each other's throats.
			for g in b.sim.groups:
				for s in g.soldiers:
					if s.alive and s.swing < 0.6 and not g.is_ranged():
						at = PackedFloat64Array([s.pos.x, s.pos.y])
		b._camera.position = Vector3(at[0], 0, at[1])
		b._camera.pitch = deg_to_rad(float(a[4]))
		for k in 3:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(args[0].path_join("%s_%d.png" % [args[1], i - 1]))
		print(args[i], " at ", b.sim.time, " gate ", "none" if b.sim.terrain.gates.is_empty() else b.sim.terrain.gates[0]["hp"])
	quit()
