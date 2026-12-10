extends SceneTree
## One group attacks one standing group (same troop, same size); prints per-side blows, blocks,
## crits and losses. godot --headless --path game -s res://tools/duel_probe.gd -- [seeds] [stance] [swap]

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var seeds := int(args[0]) if args.size() > 0 else 4
	var stance := String(args[1]) if args.size() > 1 else "guard"
	var swap := args.size() > 2 and args[2] == "swap"
	var data := GameData.load_all()
	var tot := {"lost": [0, 0], "hit": [0, 0], "block": [0, 0], "swing": [0, 0], "flank": [0, 0]}
	for i in seeds:
		var sim := BattleSim.create(data, {"seed": i + 1, "map": {"size": 120}, "teams": []})
		sim.ai = null
		var unit := sim._unit_record(data, "tribal", "spear_warrior")
		var dteam := 1 if swap else 0
		var d := sim.add_group(dteam, unit, Vector2(0, -10 if swap else 10), 10)
		var a := sim.add_group(1 - dteam, unit, Vector2(0, 10 if swap else -10), 10)
		match stance:
			"wall": sim.use_ability(d, "shield_wall")
			"hold": sim.order_defend(d)
			"both": sim.order_attack(d, a)
		sim.order_attack(a, d)
		var charge := args.size() > 3 and args[3] == "charge"
		while sim.result == "" and sim.time < 200:
			if charge and sim.cooldown_left(a, "charge") <= 0.0 and not a.charging:
				sim.use_ability(a, "charge", d)
			sim.step(sim.tick)
			for e in sim.events:
				if e["type"] in ["hit", "block", "death"]:
					var t: BattleSoldier = e["soldier"] if e.has("soldier") else null
					if t == null:
						continue
					var victim_def := t.group == d
					var k := 0 if victim_def else 1  # 0 = blows landing on the defender
					if e["type"] == "block":
						tot["block"][k] += 1
					else:
						tot["hit"][k] += 1
						if int(e.get("side", 0)) != 0:
							tot["flank"][k] += 1
				if e["type"] == "ability" and e["group"] == d and stance == "wall" and not d.shield_wall:
					print("  wall broken at %.1fs, order %s, waypoints %d" % [sim.time, d.order, d.waypoints.size()])
			sim.events.clear()
		tot["lost"][0] += 10 - d.alive_count()
		tot["lost"][1] += 10 - a.alive_count()
	print("%s %s | defender lost %.1f, attacker lost %.1f | blows landed on def %d (side/rear %d), blocked %d | on att %d (side/rear %d), blocked %d" % [
		stance, "swap" if swap else "", tot["lost"][0] / float(seeds), tot["lost"][1] / float(seeds),
		tot["hit"][0], tot["flank"][0], tot["block"][0], tot["hit"][1], tot["flank"][1], tot["block"][1]])
	quit()
