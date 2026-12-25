extends SceneTree
## Follows a siege with the AI on both sides, a line every 10 s: who does what, the gate, the speed.
## godot --headless --path game -s res://tools/siege_probe.gd -- <scenario id> [seconds]


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var data := GameData.load_all()
	var sc: Dictionary = {}
	for s: Dictionary in GameData.read_json("res://data/common/scenarios.json")["scenarios"]:
		if s["id"] == args[0]:
			sc = s
	var setup := GameData.read_json("res://data/common/maps/%s.json" % sc["map"])
	if sc.get("turned", false):
		setup = BattleSetup.turned(setup)
	setup["teams"] = [{"groups": sc["teams"][0]}, {"groups": sc["teams"][1]}]
	setup["enemy_posture"] = "defend" if sc["attacker"] == "player" else "attack"
	var from := Time.get_ticks_msec()
	var sim := BattleSim.create(data, setup)
	print("map made in %d ms" % (Time.get_ticks_msec() - from))
	var mine := BattleAI.new(BattleSim.PLAYER)
	mine.posture = "attack" if sc["attacker"] == "player" else "defend"
	sim.start_battle()
	from = Time.get_ticks_msec()
	var worst := 0
	for i in int((float(args[1]) if args.size() > 1 else 200.0) / sim.tick):
		var t0 := Time.get_ticks_usec()
		mine.update(sim)
		sim.step(sim.tick)
		worst = maxi(worst, Time.get_ticks_usec() - t0)
		for e in sim.events:
			if e["type"] in ["gate", "gate_broken"]:
				print("  %.0f s: %s" % [sim.time, "gate broken" if e["type"] == "gate_broken" else "gate open" if e["open"] else "gate shut"])
		sim.events.clear()
		if i % 300 == 299 or sim.result != "":
			var line := "%3.0f s gate %4.0f lost %s, %.1f ms (worst %.0f)" % [sim.time, sim.terrain.gates[0]["hp"], str(sim.losses), (Time.get_ticks_msec() - from) / 300.0, worst / 1000.0]
			for g in sim.groups:
				if g.on_field():
					line += " | %d %s%d %s/%s %.0f,%.0f" % [g.team, String(g.unit["id"]).left(3), g.alive_count(), g.order, g.ai_state, g.centroid().x, g.centroid().y]
			print(line)
			from = Time.get_ticks_msec()
			worst = 0
		if sim.result != "":
			print("RESULT ", sim.result)
			break
	quit()
