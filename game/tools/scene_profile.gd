extends SceneTree
## What a battle costs beside the drawing itself: the time of each part of a frame, in ms, headless.
## godot --headless --path game -s res://tools/scene_profile.gd -- [scenario] [from s] [to s]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var id := args[0] if args.size() > 0 else "war"
	var b: BattleScene = (load("res://battle/battle.tscn") as PackedScene).instantiate()
	GameSettings.motion = false
	root.add_child(b)
	await process_frame
	for sc: Dictionary in GameData.read_json("res://data/common/scenarios.json")["scenarios"]:
		if sc["id"] == id:
			sc["control"] = "watch"
			b.start_battle([], "common/maps/%s.json" % sc["map"], sc)
	b._hud.hide_setup()
	b.sim.start_battle()
	b.set_process(false)
	var from := float(args[1]) if args.size() > 1 else 20.0
	var to := float(args[2]) if args.size() > 2 else 60.0
	var spent := {}
	var worst := {}
	var frames := 0
	while b.sim.time < to and b.sim.result == "":
		var parts := {}
		var t := Time.get_ticks_usec()
		for g in b.sim.groups:
			for s in g.soldiers:
				s.prev_pos = s.pos
		b._ai_player.update(b.sim)
		b.sim.step(b.sim.tick)
		t = _note(parts, "rules", t)
		for e in b.sim.events:
			b._on_event(e)
		b.sim.events.clear()
		t = _note(parts, "events", t)
		b._views.refresh(1.0 / 60.0, 1.0 / 60.0, 0.5, {}, [], false)
		t = _note(parts, "men", t)
		b._overlay.refresh()
		t = _note(parts, "marks on the ground", t)
		b._hud.refresh(b.sim, b.selected_groups(), b.speed_mode, b._camera.camera, "", false, "", false)
		_note(parts, "interface", t)
		if b.sim.time >= from:
			frames += 1
			for k: String in parts:
				spent[k] = float(spent.get(k, 0.0)) + parts[k]
				worst[k] = maxf(float(worst.get(k, 0.0)), parts[k])
	var line := "PROFILE %s %d men left:" % [id, b.sim.groups.reduce(func(n: int, g: BattleGroup) -> int: return n + g.alive_count(), 0)]
	for k: String in spent:
		line += "  %s %.2f (worst %.1f)" % [k, spent[k] / maxf(1, frames), worst[k]]
	print(line)
	quit()


static func _note(parts: Dictionary, what: String, since: int) -> int:
	var now := Time.get_ticks_usec()
	parts[what] = (now - since) / 1000.0
	return now
