extends SceneTree
## Proof that a change to the code leaves the battles exactly as they were: fights a battle with the AI
## on both sides and prints a fingerprint of every man's place, life and order every 10 seconds.
## godot --headless --path game -s res://tools/sim_hash.gd -- <scenario index | load | duel> [seconds]


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var which := args[0] if not args.is_empty() else "0"
	var secs := int(args[1]) if args.size() > 1 else 60
	var data := GameData.load_all()
	var setup: Dictionary
	if which == "load":
		setup = GameData.read_json("res://data/common/load_battle.json")
	elif which == "duel":
		setup = GameData.read_json("res://data/common/test_battle.json")
	else:
		var sc: Dictionary = GameData.read_json("res://data/common/scenarios.json")["scenarios"][int(which)]
		setup = GameData.read_json("res://data/common/maps/%s.json" % sc["map"])
		setup["teams"] = [{"groups": sc["teams"][0]}, {"groups": sc["teams"][1]}]
		setup["enemy_posture"] = "defend" if sc["attacker"] == "player" else "attack"
	var sim := BattleSim.create(data, setup)
	var mine := BattleAI.new(BattleSim.PLAYER)
	mine.posture = "attack" if String(setup.get("enemy_posture", "")) == "defend" else "defend"
	sim.start_battle()
	var line := ""
	var t0 := Time.get_ticks_msec()
	for i in int(secs / sim.tick):
		mine.update(sim)
		sim.step(sim.tick)
		# The player's side also uses its abilities, so they are covered too.
		if i % 150 == 75:
			for g in sim.groups_of(BattleSim.PLAYER):
				for a in sim.abilities_of(g):
					if not a.get("targeted", false) and sim.can_use(g, a["id"]) == "":
						sim.use_ability(g, a["id"])
						break
		if (i + 1) % int(10.0 / sim.tick) == 0:
			var h := 17
			for g in sim.groups:
				h = hash([h, g.order, g.morale, g.anchor])
				for s in g.soldiers:
					h = hash([h, s.pos, s.hp, s.facing])
			line += " %x" % h
	print("HASH %s%s losses %s" % [which, line, str(sim.losses)])
	print("TIME %s %d ms" % [which, Time.get_ticks_msec() - t0])
	quit()
