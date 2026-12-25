extends SceneTree
## Where a step of a big battle spends its time, part by part (ms per step), plus the worst steps.
## godot --headless --path game -s res://tools/sim_profile.gd -- <scenario index | load> [from s] [seconds]
## Times are the machine's: compare before and after a change on the same one.


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var which := args[0] if not args.is_empty() else "load"
	var from := float(args[1]) if args.size() > 1 else 15.0
	var secs := float(args[2]) if args.size() > 2 else 20.0
	var sim := BattleSim.create(GameData.load_all(), setup_of(which))
	var mine := BattleAI.new(BattleSim.PLAYER)
	mine.posture = "attack" if sim.ai.posture == "defend" else "defend"
	sim.start_battle()
	while sim.time < from:
		mine.update(sim)
		sim.step(sim.tick)
	var t := {}
	var worst: Array[float] = []
	var peak := 0.0
	var peak_parts := {}
	var steps := int(secs / sim.tick)
	for i in steps:
		var t0 := Time.get_ticks_usec()
		var one := {}
		_timed_step(sim, mine, one)
		var ms := (Time.get_ticks_usec() - t0) / 1000.0
		worst.append(ms)
		for k: String in one:
			t[k] = float(t.get(k, 0.0)) + one[k]
		if ms > peak:
			peak = ms
			peak_parts = one
	worst.sort()
	var men := 0
	for g in sim.groups:
		men += g.alive_count()
	var sum := 0.0
	for k: String in t:
		sum += t[k]
	print("PROFILE %s, %.0f-%.0f s, %d men left: %.2f ms a step; median %.2f, 99%% under %.1f, worst %.1f" % [
		which, from, sim.time, men, sum / steps / 1000.0, worst[steps / 2], worst[int(steps * 0.99)], worst[-1]])
	for k: String in t:
		print("  %-12s %6.2f ms   in the worst step %6.2f" % [k, t[k] / steps / 1000.0, peak_parts[k] / 1000.0])
	_questions(sim)
	quit()


static func setup_of(which: String) -> Dictionary:
	if which == "load":
		return GameData.read_json("res://data/common/load_battle.json")
	var sc: Dictionary = GameData.read_json("res://data/common/scenarios.json")["scenarios"][int(which)]
	var setup := GameData.read_json("res://data/common/maps/%s.json" % sc["map"])
	if sc.get("turned", false):
		setup = BattleSetup.turned(setup)
	setup["teams"] = [{"groups": sc["teams"][0]}, {"groups": sc["teams"][1]}]
	setup["enemy_posture"] = "defend" if sc["attacker"] == "player" else "attack"
	return setup


func _timed_step(sim: BattleSim, mine: BattleAI, t: Dictionary) -> void:
	## BattleSim.step, with a clock between its parts.
	var c := Time.get_ticks_usec()
	mine.update(sim)
	sim.time += sim.tick
	sim._read_rules()
	sim.ai.update(sim)
	c = _lap(t, "ai", c)
	sim._resolve_hits()
	sim._build_grid()
	c = _lap(t, "grid, hits", c)
	sim._engaged_last = sim._engaged
	sim._engaged = {}
	for g in sim.groups:
		sim._update_group(g, sim.tick)
	c = _lap(t, "groups", c)
	sim._keep_apart()
	c = _lap(t, "keep apart", c)
	sim._steps += 1
	sim._claim_foes()
	c = _lap(t, "claim foes", c)
	var n := sim.groups.size()
	for k in n:
		var g := sim.groups[k if sim._steps % 2 == 0 else n - 1 - k]
		if g.on_field():
			g.now_pace = sim.pace(g)
			g.now_follow = g.now_pace * sim._formation_speed(g) * sim._r("catch_up", 1.3)
			g.now_reach = sim._reach(g)
			for s in g.soldiers:
				sim._update_soldier(s, g, sim.tick)
	c = _lap(t, "soldiers", c)
	sim._separate()
	c = _lap(t, "separate", c)
	sim._strike_gates(sim.tick)
	sim._check_result()
	sim.events.clear()
	_lap(t, "end", c)


static func _lap(t: Dictionary, part: String, since: int) -> int:
	var now := Time.get_ticks_usec()
	t[part] = float(t.get(part, 0.0)) + now - since
	return now


func _questions(sim: BattleSim) -> void:
	## The dearest questions a soldier asks, each put once by every man (ms for the whole army).
	var men: Array[BattleSoldier] = []
	for g in sim.groups:
		for s in g.soldiers:
			if s.on_field():
				men.append(s)
	sim._build_grid()
	var ask := {
		"nearest 3 m": func(s: BattleSoldier) -> void: sim._nearest_enemy(s, 3.0),
		"nearest 9 m": func(s: BattleSoldier) -> void: sim._nearest_enemy(s, 9.0),
		"free 9 m": func(s: BattleSoldier) -> void: sim._free_enemy(s, 9.0),
		"men round": func(s: BattleSoldier) -> void: sim._men_round(s.pos),
		"flow": func(s: BattleSoldier) -> void: sim._flow(s, sim._friends_round(s.pos, s.team)),
		"sidestep": func(s: BattleSoldier) -> void: sim._sidestep(s, Vector2.UP, sim._friends_round(s.pos, s.team)),
		"shoot target": func(s: BattleSoldier) -> void: sim._shoot_target(s, s.group),
		"route to place": func(s: BattleSoldier) -> void: sim.terrain.route(s.pos, s.group.slots.get(s, s.pos)),
		"speed": func(s: BattleSoldier) -> void: sim._terrain_speed(s.group, s.pos),
		"walkable": func(s: BattleSoldier) -> void: sim.terrain.walkable(s.pos),
	}
	for q: String in ask:
		var t0 := Time.get_ticks_usec()
		for i in 20:
			for s in men:
				ask[q].call(s)
		print("  ask %-15s %6.2f ms" % [q, (Time.get_ticks_usec() - t0) / 20000.0])
