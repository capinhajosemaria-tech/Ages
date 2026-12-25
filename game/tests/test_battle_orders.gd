extends TestCase
## Regression tests for Alpha 0.1.28: Join, drawn lines, Encircle, firm ground, the AI on open ground
## and against a line on Hold.


func _sim(map := "") -> BattleSim:
	## No groups and no AI, on the small test map or on flat open ground ("open").
	var setup := GameData.read_json("res://data/common/test_battle.json")
	if map == "open":
		setup["map"] = {"size": 120}
	setup["teams"] = []
	setup.erase("deploy_line")
	var sim := BattleSim.create(GameData.load_all(), setup)
	sim.ai = null
	sim.phase = "battle"
	return sim


func _add(sim: BattleSim, team: int, unit: String, at: Vector2, men: int) -> BattleGroup:
	return sim.add_group(team, sim._unit_record(GameData.load_all(), "tribal", unit), at, men)


func _walk(sim: BattleSim, g: BattleGroup, seconds: float) -> Dictionary:
	## Metres each man walked in that time.
	var out := {}
	var last := {}
	for s in g.soldiers:
		out[s] = 0.0
		last[s] = s.pos
	for i in int(seconds / sim.tick):
		sim.step(sim.tick)
		for s in g.soldiers:
			out[s] += s.pos.distance_to(last[s])
			last[s] = s.pos
	return out


func test_join_makes_one_group_per_troop() -> void:
	var sim := _sim()
	var a := _add(sim, BattleSim.PLAYER, "spear_warrior", Vector2(-10, 24), 6)
	var b := _add(sim, BattleSim.PLAYER, "spear_warrior", Vector2(4, 26), 8)
	var c := _add(sim, BattleSim.PLAYER, "slinger", Vector2(12, 28), 6)
	var out := sim.join_groups([a, b, c] as Array[BattleGroup])
	check_eq(out.size(), 2, "one group of spears and one of slingers")
	var spears := out[0] if String(out[0].unit["id"]) == "spear_warrior" else out[1]
	check_eq(spears.alive_count(), 14, "all the spears are in it")
	var live := 0
	for g in sim.groups_of(BattleSim.PLAYER):
		if g.on_field():
			live += 1
	check_eq(live, 2, "no empty group is left on the field")
	sim.run(15)
	var c0 := spears.centroid()
	for s in spears.soldiers:
		check(s.pos.distance_to(c0) < 14.0, "they formed up together (%s)" % s.pos)


func test_a_band_the_ai_pulls_out_leaves_the_field() -> void:
	## Two men left of ten and no heart: they were called back every second and walked to and fro (0.1.15 to 0.2.5.8).
	var setup := GameData.read_json("res://data/common/test_battle.json")
	setup["map"] = {"size": 100}
	setup["teams"] = [{"groups": [{"unit": "spear_warrior", "size": 10, "x": 0, "z": 30}]},
		{"groups": [{"unit": "spear_warrior", "size": 10, "x": 0, "z": -10}, {"unit": "spear_warrior", "size": 10, "x": 20, "z": -20}, {"unit": "spear_warrior", "size": 10, "x": -20, "z": -20}]}]
	setup.erase("deploy_line")
	var sim := BattleSim.create(GameData.load_all(), setup)
	sim.start_battle()
	var g := sim.groups[1]
	for i in range(2, g.soldiers.size()):
		g.soldiers[i].alive = false
	g.morale = 0.1 * g.max_morale
	sim.run(1)
	check_eq(g.order, "retreat", "the AI pulls them out")
	var back := 0
	for i in int(35.0 / sim.tick):
		sim.step(sim.tick)
		back += int(g.on_field() and g.order != "retreat")
	check_eq(back, 0, "and never calls them back")
	check_eq(g.soldiers.filter(func(s: BattleSoldier) -> bool: return s.left).size(), 2, "both got away")
	check(sim.groups[2].order != "retreat", "the others fight on")


func test_drawn_line_takes_the_short_way() -> void:
	## zé 0.1.27: men wandered on long odd paths into a line drawn beside or behind them.
	var sim := _sim()
	var g := _add(sim, BattleSim.PLAYER, "spear_warrior", Vector2(0, 24), 12)
	var from := {}
	for s in g.soldiers:
		from[s] = s.pos
	sim.order_formation([g] as Array[BattleGroup], Vector2(8, 20), Vector2(8, 34), "line", Vector2(40, 27))
	var walked := _walk(sim, g, 14.0)
	for s in g.soldiers:
		var straight: float = (from[s] as Vector2).distance_to(s.pos)
		check(walked[s] <= straight * 1.35 + 1.5, "walked %.1f m for a place %.1f m away" % [walked[s], straight])
		check(absf(s.pos.x - 8.0) < 3.5, "stands in the line (%s)" % s.pos)


func test_encircle_does_not_walk_back_and_forth() -> void:
	## zé 0.1.27: men in an Encircle walked to and fro in a loop.
	var sim := _sim()
	var g := _add(sim, BattleSim.PLAYER, "spear_warrior", Vector2(0, 26), 16)
	var foe := _add(sim, BattleSim.ENEMY, "spear_warrior", Vector2(0, 12), 6)
	foe.facing = Vector2(0, 1)
	sim.order_hold(foe)
	for s in foe.soldiers:
		s.hp = 100000.0
	sim.order_encircle(g, foe)
	var turns := {}
	var way := {}
	var angle := {}
	for i in int(14.0 / sim.tick):
		sim.step(sim.tick)
		var c := foe.centroid()
		for s in g.soldiers:
			if not s.on_field():
				continue
			var a := (s.pos - c).angle()
			if not angle.has(s):
				angle[s] = a
			var d := wrapf(a - float(angle[s]), -PI, PI)
			if absf(d) > 0.5:  # half a radian: a real walk round, not a step in the fight
				if way.has(s) and signf(d) != way[s]:
					turns[s] = int(turns.get(s, 0)) + 1
				way[s] = signf(d)
				angle[s] = a
	var all := 0
	for s: BattleSoldier in turns:
		all += turns[s]
		check(turns[s] <= 2, "a man turned back %d times on the ring" % turns[s])
	check(all <= 8, "%d turns back in all" % all)


func test_nobody_is_posted_on_a_valley_wall() -> void:
	## zé 0.1.27: AI soldiers stood on the steep sides of Vale Defense.
	for map: String in ["vale_defense", "valley"]:
		var setup := GameData.read_json("res://data/common/maps/%s.json" % map)
		var data := GameData.load_all()
		if (setup.get("teams", []) as Array).is_empty():
			continue
		var sim := BattleSim.create(data, setup)
		sim.start_battle()
		var steep := 0
		for i in 40:
			sim.run(1)
			for g in sim.groups_of(BattleSim.ENEMY):
				if not g.can_fight():
					continue
				for s in g.soldiers:
					if s.on_field() and sim.terrain.slope_at(s.pos) > sim.terrain.stand_slope + 0.25:
						steep += 1
		check(steep <= 6, "%s: men seen on steep walls %d times in 40 s" % [map, steep])


func test_defending_ai_matches_the_attackers_width() -> void:
	## Audit: on open ground it put two groups in line and was flanked by any wider army.
	var sim := _sim("open")
	var enemy: Array[BattleGroup] = []
	for i in 4:
		_add(sim, BattleSim.PLAYER, "spear_warrior", Vector2(-24 + i * 16, 34), 10)
		enemy.append(_add(sim, BattleSim.ENEMY, "spear_warrior", Vector2(-9 + i * 6, -28), 10))
	sim.ai = BattleAI.new(BattleSim.ENEMY)
	sim.ai.posture = "defend"
	sim.run(18)
	var lo := INF
	var hi := -INF
	var depth_lo := INF
	var depth_hi := -INF
	for g in enemy:
		lo = minf(lo, g.anchor.x)
		hi = maxf(hi, g.anchor.x)
		depth_lo = minf(depth_lo, g.anchor.y)
		depth_hi = maxf(depth_hi, g.anchor.y)
	check(hi - lo > 24.0, "the line is wide (%.0f m between its end groups)" % (hi - lo))
	check(depth_hi - depth_lo < 16.0, "and it is one line (%.0f m deep)" % (depth_hi - depth_lo))


func test_ai_does_not_charge_a_line_on_hold() -> void:
	## Audit: the AI threw its charge at braced spears, which costs it the fight.
	var sim := _sim()
	var mine := _add(sim, BattleSim.PLAYER, "spear_warrior", Vector2(-20, 24), 12)
	mine.facing = Vector2(0, -1)
	mine.desired_facing = mine.facing
	sim.order_defend(mine)
	var foe := _add(sim, BattleSim.ENEMY, "spear_warrior", Vector2(-20, 2), 12)
	sim.ai = BattleAI.new(BattleSim.ENEMY)
	sim.ai.style = "aggressive"
	var charged := false
	for i in int(25.0 / sim.tick):
		sim.step(sim.tick)
		charged = charged or foe.charging
	check(not charged, "no charge into the front of a line on Hold")
	check(sim.losses[BattleSim.PLAYER] + sim.losses[BattleSim.ENEMY] > 0, "but it still came and fought")


func test_an_open_flank_is_announced_once() -> void:
	var sim := _sim()
	var g := _add(sim, BattleSim.PLAYER, "spear_warrior", Vector2(0, 24), 10)
	g.facing = Vector2(0, -1)
	sim.order_hold(g)
	var foe := _add(sim, BattleSim.ENEMY, "spear_warrior", Vector2(16, 24), 10)
	sim.order_attack(foe, g)
	var told := 0
	for i in int(8.0 / sim.tick):
		sim.step(sim.tick)
		for e in sim.events:
			if e["type"] == "flanked" and e["group"] == g:
				told += 1
		sim.events.clear()
	check(told >= 1 and told <= 3, "the flank is called when it opens, not every step (%d)" % told)
