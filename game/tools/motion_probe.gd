extends SceneTree
## Measures how smoothly groups walk (zé 0.1.23: "a blob that shakes its way"). Run:
## godot --headless --path game -s res://tools/motion_probe.gd
## Prints per case: heading jitter (mean |turn| per step while walking, degrees), back-steps (share of
## steps a walking man moved against his last step) and seconds to arrive.

func _init() -> void:
	var d := GameData.load_all()
	for case in ["straight", "turn", "two_groups", "through_friends"]:
		var setup := GameData.read_json("res://data/common/test_battle.json")
		setup["teams"] = []
		setup.erase("deploy_line")
		var sim := BattleSim.create(d, setup)
		sim.ai = null
		sim.phase = "battle"
		var gs: Array[BattleGroup] = []
		gs.append(sim.add_group(BattleSim.PLAYER, d.units["spear_warrior"], Vector2(-10, 30), 20))
		sim.add_group(BattleSim.ENEMY, d.units["spear_warrior"], Vector2(0, -80), 1)
		var goal := Vector2(-10, -20)
		match case:
			"straight":
				sim.order_move(gs[0], goal)
			"turn":
				sim.order_move(gs[0], Vector2(25, 20), Vector2(1, 0))
			"two_groups":
				gs.append(sim.add_group(BattleSim.PLAYER, d.units["slinger"], Vector2(4, 30), 16))
				sim.order_move(gs[0], Vector2(-4, -20))
				sim.order_move(gs[1], Vector2(-4, -12))
			"through_friends":
				var b := sim.add_group(BattleSim.PLAYER, d.units["spear_warrior"], Vector2(-10, 10), 20)
				sim.order_hold(b)
				sim.order_move(gs[0], goal)
		var last := {}
		var turn_sum := 0.0
		var turns := 0
		var back := 0
		var steps := 0
		var arrived := -1.0
		for i in int(40.0 / sim.tick):
			var before := {}
			for g in gs:
				for s in g.soldiers:
					before[s] = s.pos
			sim.step(sim.tick)
			var moving := false
			for g in gs:
				for s in g.soldiers:
					var mv: Vector2 = s.pos - before[s]
					if mv.length() < 0.01:
						last.erase(s)
						continue
					moving = true
					steps += 1
					if last.has(s):
						var a := absf(rad_to_deg((last[s] as Vector2).angle_to(mv)))
						turn_sum += a
						turns += 1
						if (last[s] as Vector2).dot(mv) < 0.0:
							back += 1
					last[s] = mv
			if i % int(5.0 / sim.tick) == 0 and i > 0:
				var mov := 0
				var mx := 0.0
				for g in gs:
					for s in g.soldiers:
						var m: float = (s.pos - before[s]).length()
						if m > 0.01:
							mov += 1
						mx = maxf(mx, m)
				print("  t=%.0f moving %d, max step %.3f" % [sim.time, mov, mx])
			if not moving and arrived < 0.0 and i > 10:  # (nobody moved 1 cm this step)
				arrived = sim.time
		var off := 0.0
		var spd := 0.0
		var cnt := 0
		for g in gs:
			for s in g.soldiers:
				off += s.pos.distance_to(g.slots.get(s, s.pos))
				spd += s.vel.length()
				cnt += 1
		print("end: mean off-slot %.2f m, mean speed %.3f m/s" % [off / cnt, spd / cnt])
		print("%-16s jitter %.2f deg/step  back-steps %.1f%%  settled %.1f s" % [case, turn_sum / maxf(1, turns), 100.0 * back / maxf(1, steps), arrived])
	quit()
