extends TestCase
## The fort (0.2.4, zé 2026-12-24): only its defenders open the gate, men stand on the walls and climb
## up by the stairs, and the attackers break in with a battering ram.

static var _d: GameData
const GATE := Vector2(10, -3)


func _data() -> GameData:
	if _d == null:
		_d = GameData.load_all()
	return _d


func _fort(mine: Array = [], theirs: Array = [], turned := false) -> BattleSim:
	var setup := GameData.read_json(GameData.DATA_DIR + "/common/maps/siege.json")
	setup.erase("deploy_line")
	if turned:
		setup = BattleSetup.turned(setup)
		setup["enemy_posture"] = "attack"
	setup["teams"] = [{"groups": mine}, {"groups": theirs}]
	return BattleSim.create(_data(), setup)


func _put(unit: String, size: int, x: float, z: float, face := Vector2(0, -1)) -> Dictionary:
	return {"unit": unit, "size": size, "x": x, "z": z, "files": mini(5, size), "face": [face.x, face.y]}


func test_the_walls_have_room_and_stairs() -> void:
	var sim := _fort([_put("slinger", 8, 10, 40)], [_put("slinger", 8, 10, -14, Vector2(0, 1))])
	sim.ai = null
	var t := sim.terrain
	check(not t.reachable(Vector2(10, 40), Vector2(10, -14)), "the gate is shut")
	var up := t.walk_spot(Vector2(-1, -5))
	check(t.on_walk(up) and t.walkable(up), "there is a walk behind the parapet")
	check(t.reachable(Vector2(10, -14), up), "it is reached from the yard")
	check(not t.reachable(Vector2(10, 40), up), "but not from outside")
	check(t.height(up) - t.ground_height(up) > 3.0, "it lies high")
	var prev := Vector2(10, -14)
	var by_stairs := false
	for p in t.route(prev, up):
		check(t.clear_line(prev, p), "no leg of the way up goes through a wall")
		for k in 20:
			by_stairs = by_stairs or t.zone(prev.lerp(p, k / 20.0)) >= BattleWalls.STAIRS
		prev = p
	check(by_stairs and prev.distance_to(up) < 0.5, "the way up is by the stairs")
	for k in t.stairs.size():
		var s := t.stairs[k]
		check(t.reachable((s["top"] as Vector2) + (s["down"] as Vector2) * 9.0, s["top"]) and t.clear_line((s["top"] as Vector2) + (s["down"] as Vector2) * 8.5, (s["top"] as Vector2) - (s["down"] as Vector2)), "stairs %d are free from foot to top" % k)
	# A whole group goes up and lines the parapet, looking out.
	var g := sim.groups_of(BattleSim.ENEMY)[0]
	sim.order_move(g, Vector2(-1, -5))
	sim.run(30.0)
	var places := {}
	for s in g.soldiers:
		check(t.on_walk(s.pos), "every man stands on the wall (one at %s)" % s.pos)
		for o in g.soldiers:
			check(o == s or o.pos.distance_to(s.pos) > 0.7, "with room for himself")
		places[s] = s.pos
	check(g.facing.dot(Vector2(0, 1)) > 0.9, "they look out over the parapet")
	# And comes down again.
	sim.order_move(g, Vector2(10, -20))
	sim.run(30.0)
	for s in g.soldiers:
		check(t.zone(s.pos) == BattleWalls.GROUND and t.is_inside(s.pos), "back in the yard")


func test_two_groups_share_a_wall() -> void:
	var sim := _fort([], [_put("slinger", 8, 5, -16, Vector2(0, 1)), _put("hunter", 8, 15, -16, Vector2(0, 1))])
	sim.ai = null
	for g in sim.groups:
		sim.order_move(g, Vector2(-1, -5))
	sim.run(35.0)
	var men: Array[BattleSoldier] = []
	for g in sim.groups:
		men.append_array(g.soldiers)
	for a in men:
		check(sim.terrain.on_walk(a.pos), "all on the wall")
		for b in men:
			check(a == b or a.pos.distance_to(b.pos) > 0.6, "nobody stands on anybody")


func test_only_the_defenders_open_the_gate() -> void:
	var sim := _fort([_put("spear_warrior", 10, 10, 4)], [_put("spear_warrior", 10, 10, -14, Vector2(0, 1))])
	sim.ai = null
	check_eq(sim.fort_team, BattleSim.ENEMY, "the men inside hold the fort")
	check(sim.work_gate(BattleSim.PLAYER, 0) != "", "the attackers can't open it")
	check(sim.gate_shut(0), "so it stays shut")
	check_eq(sim.work_gate(BattleSim.ENEMY, 0), "", "the defenders can")
	check(sim.terrain.reachable(Vector2(10, 40), Vector2(10, -20)), "an open gate lets everybody through")
	var g := sim.groups_of(BattleSim.PLAYER)[0]
	sim.order_move(g, GATE)
	sim.run(6.0)
	check(sim.work_gate(BattleSim.ENEMY, 0) != "", "no shutting it on a man in the gateway")
	# Nobody near: it can't be worked.
	var far := _fort([_put("spear_warrior", 10, 10, 40)], [_put("spear_warrior", 10, 10, -36, Vector2(0, 1))])
	far.ai = null
	check(far.work_gate(BattleSim.ENEMY, 0) != "", "somebody has to be at the gate")


func test_shut_gate_stops_men_and_blows() -> void:
	var sim := _fort([_put("spear_warrior", 10, 10, 6)], [_put("spear_warrior", 10, 10, -7, Vector2(0, 1)), _put("slinger", 6, -1, -5, Vector2(0, 1))])
	sim.ai = null
	var g := sim.groups_of(BattleSim.PLAYER)[0]
	sim.order_move(g, Vector2(10, -20))
	sim.run(12.0)
	for s in g.soldiers:
		check(not sim.terrain.is_inside(s.pos), "nobody walks through the shut gate")
	# Right under the wall and against the gate, no spear reaches the other side.
	sim.order_move(g, Vector2(-1, -0.8))
	var inside := sim.groups_of(BattleSim.ENEMY)[0]
	sim.run(12.0)
	check(g.last_contact < 0.0 and inside.last_contact < 0.0, "no blows through walls or up onto them")


func test_ram_breaks_the_gate_in_about_forty_seconds() -> void:
	var sim := _fort([_put("battering_ram", 8, 10, 14)], [_put("spear_warrior", 10, 10, -30, Vector2(0, 1))])
	sim.ai = null
	var ram := sim.groups_of(BattleSim.PLAYER)[0]
	sim.order_attack(ram, sim.groups_of(BattleSim.ENEMY)[0])
	check_eq(ram.order, "breach", "sent at men behind a shut gate, it goes for the gate")
	var began := -1.0
	var ended := -1.0
	for i in 3000:
		sim.step(sim.tick)
		if began < 0.0 and float(sim.terrain.gates[0]["hp"]) < float(sim.terrain.gates[0]["max_hp"]):
			began = sim.time
		if sim.gate_broken(0):
			ended = sim.time
			break
	check(ended > 0.0 and ended - began > 30.0 and ended - began < 50.0, "about 40 s of blows (%.0f to %.0f)" % [began, ended])
	check(sim.terrain.reachable(Vector2(10, 14), Vector2(10, -20)), "the way in is open")
	check(sim.work_gate(BattleSim.ENEMY, 0) != "", "a broken gate can't be shut again")


func test_spears_break_the_gate_slowly() -> void:
	var sim := _fort([_put("spear_warrior", 10, 10, 8)], [_put("slinger", 4, 10, -36, Vector2(0, 1))])
	sim.ai = null
	sim.order_breach(sim.groups_of(BattleSim.PLAYER)[0], 0)
	sim.run(60.0)
	check(float(sim.terrain.gates[0]["hp"]) < float(sim.terrain.gates[0]["max_hp"]) * 0.8, "they get somewhere")
	check(not sim.gate_broken(0), "but not in a minute")
	sim.run(140.0)
	check(sim.gate_broken(0), "without a ram the fort can still be taken")


func test_walls_give_cover() -> void:
	## The same shooters at the same distance: fewer hit men on the wall than men on the ground.
	var fell := []
	for spot: Vector2 in [Vector2(-1, -5), Vector2(-1, 0)]:
		var sim := _fort([_put("slinger", 10, -1, 16)], [_put("spear_warrior", 10, spot.x, spot.y, Vector2(0, 1))])
		sim.ai = null
		sim.order_hold(sim.groups[1])
		sim.run(25.0)
		var hurt := 0.0
		for s in sim.groups[1].soldiers:
			hurt += s.max_hp - s.hp
		fell.append(hurt)
	check(fell[0] < fell[1] * 0.75, "the parapet stops many stones (%.0f on the wall, %.0f below)" % fell)


func test_ai_takes_a_fort() -> void:
	## The enemy comes with a ram, the player's garrison only stands there: gate down, enemy inside.
	var sim := _fort([_put("spear_warrior", 6, -10, 25, Vector2(0, -1))], [_put("battering_ram", 8, -10, -40, Vector2(0, 1)),
		_put("spear_warrior", 10, -22, -45, Vector2(0, 1)), _put("spear_warrior", 10, 2, -45, Vector2(0, 1)), _put("slinger", 8, -10, -55, Vector2(0, 1))], true)
	check_eq(sim.fort_team, BattleSim.PLAYER, "the turned map gives the player the fort")
	for i in int(170.0 / sim.tick):
		sim.step(sim.tick)
		if sim.result != "":
			break
	check(sim.gate_broken(0), "the ram broke the gate")
	check_eq(sim.result, "defeat", "and the rest stormed in (%s)" % str(sim.losses))


func test_ai_holds_a_fort() -> void:
	var sim := _fort([_put("battering_ram", 8, 10, 60), _put("slinger", 8, 0, 60)], [_put("spear_warrior", 10, 10, -22, Vector2(0, 1)), _put("slinger", 8, 0, -22, Vector2(0, 1)), _put("slinger", 8, 16, -22, Vector2(0, 1))])
	sim.run(40.0)
	for g in sim.groups_of(BattleSim.ENEMY):
		if g.is_ranged():
			check(sim.terrain.on_walk(g.centroid()), "%s up on the wall (at %s)" % [g.display_name(), g.centroid()])
		else:
			check(sim.terrain.is_inside(g.centroid()) and g.centroid().distance_to(GATE) < 18.0, "the spears wait behind the gate")
	check(sim.gate_shut(0), "the gate stays shut")
	# A ram that comes up alone meets a sortie.
	sim.order_breach(sim.groups[0], 0)
	var opened := false
	for i in int(80.0 / sim.tick):
		sim.step(sim.tick)
		opened = opened or (not sim.gate_shut(0) and not sim.gate_broken(0))
	check(opened, "they open the gate and come out for a ram left alone")
	check(sim.groups[0].alive_count() < 8, "and it costs its crew")


func test_scenarios_put_everyone_in_place() -> void:
	for sc: Dictionary in GameData.read_json(GameData.DATA_DIR + "/common/scenarios.json")["scenarios"]:
		if sc["map"] != "siege":
			continue
		var mine: Array = sc["teams"][0]
		var sim := _fort(mine, sc["teams"][1], sc.get("turned", false))
		var fort := 0 if sc["attacker"] == "enemy" else 1
		check_eq(sim.fort_team, fort, "%s: the defender holds the fort" % sc["name"])
		for g in sim.groups:
			check_eq(sim.terrain.is_inside(g.anchor), g.team == fort, "%s: %s on its side of the wall" % [sc["name"], g.display_name()])
			for s in g.soldiers:
				check(sim.terrain.walkable(s.pos) and (not g.is_ranged() or g.team != fort or sim.terrain.on_walk(s.pos)), "%s: %s stands well at %s" % [sc["name"], g.display_name(), s.pos])


func test_the_player_works_only_his_own_gate() -> void:
	## The button and [O]: the attacker has none, not even while he places the enemy's troops.
	var b := BattleScene.new()
	b.sim = _fort([_put("spear_warrior", 8, 10, 40)], [_put("spear_warrior", 8, 10, -12, Vector2(0, 1))])
	check(not b.holds_fort(), "the player attacks: no gate button")
	b.control = "both"
	check(b.holds_fort(), "commanding both sides he has it")
	b._work_gate(0)
	check(not b.sim.gate_shut(0), "and it opens the gate")
	b.control = "player"
	b.sim = _fort([_put("spear_warrior", 8, -10, 12)], [_put("spear_warrior", 8, -10, -40, Vector2(0, 1))], true)
	check(b.holds_fort(), "the player defends: the gate is his")
	b.control = "watch"
	check(not b.holds_fort(), "watching, it is the AI's")
	b.free()


func test_groups_sent_to_a_wall_stand_along_it() -> void:
	var b := BattleScene.new()
	b.sim = _fort([_put("slinger", 6, 10, 40)], [_put("slinger", 6, 6, -14, Vector2(0, 1)), _put("slinger", 6, 14, -14, Vector2(0, 1))])
	b.sim.ai = null
	b.sim.start_battle()
	b.control = "both"
	for g in b.sim.groups_of(BattleSim.ENEMY):
		b.selected_soldiers.append_array(g.soldiers)
	b._give_move(b.sim.terrain.walk_spot(Vector2(-1, -5)))
	b.sim.run(45.0)
	var at: Array[Vector2] = []
	for g in b.sim.groups_of(BattleSim.ENEMY):
		check(b.sim.terrain.on_walk(g.centroid()), "%s stands on the wall" % g.centroid())
		at.append(g.centroid())
	check(at.size() == 2 and at[0].distance_to(at[1]) > 5.0, "beside each other, not on top of each other")
	b.free()


func test_nobody_fights_through_a_wall() -> void:
	## Found by the bug hunt: spears sent at men on the wall stopped at its foot, and the reserve of the
	## fort ran up behind the shut gate to strike at men outside, where the slingers killed it.
	var sim := _fort([_put("spear_warrior", 20, -1, 0)], [_put("slinger", 6, -1, -5, Vector2(0, 1))])
	sim.ai = null
	sim._swing_gate(0, true)
	var g := sim.groups_of(BattleSim.PLAYER)[0]
	var foe := sim.groups_of(BattleSim.ENEMY)[0]
	for s in g.soldiers:
		s.hp = 5000.0  # (the slingers would shoot them all down on the way)
	sim.order_attack(g, foe)
	sim.run(75.0)
	check(foe.alive_count() < 6 or not foe.on_field(), "they go in by the gate, up the stairs and reach them")
	sim = _fort([_put("spear_warrior", 8, 10, 3), _put("spear_warrior", 8, 14, 3)],
		[_put("spear_warrior", 8, 10, -12, Vector2(0, 1)), _put("spear_warrior", 8, 10, -16, Vector2(0, 1)), _put("spear_warrior", 6, 18, -14, Vector2(0, 1))])
	sim.ai.style = "cautious"
	for i in 20:
		sim.run(1.0)
		for d in sim.groups_of(BattleSim.ENEMY):
			check(d.order != "attack", "nobody inside goes for men behind the shut gate")


func test_encircle_breaks_the_gate_first() -> void:
	var sim := _fort([_put("spear_warrior", 8, 10, 12)], [_put("slinger", 6, 10, -14, Vector2(0, 1))])
	var g := sim.groups_of(BattleSim.PLAYER)[0]
	sim.order_encircle(g, sim.groups_of(BattleSim.ENEMY)[0])
	check_eq(g.order, "breach", "the gate is in the way")


func test_the_enemy_storms_the_gate_all_together() -> void:
	## zé, 2026-12-24: once the gate is down every melee group goes in at once, no reserve and no second wave.
	var spears: Array = []
	for k in 4:
		spears.append(_put("spear_warrior", 10, -6 + k * 11, 30))
	var sim := _fort(spears, [_put("spear_warrior", 10, 10, -14, Vector2(0, 1)), _put("spear_warrior", 10, 10, -20, Vector2(0, 1))])
	sim.ai = null
	var ai := BattleAI.new(0)
	ai.posture = "attack"
	sim.start_battle()
	while sim.time < 3.0:
		ai.update(sim)
		sim.step(sim.tick)
	sim._hurt_gate(0, 99999.0, sim.groups[0])
	var until := sim.time + 3.0
	while sim.time < until:
		ai.update(sim)
		sim.step(sim.tick)
	for g in sim.groups:
		if g.team == 0:
			check(g.order in ["attack", "flank", "encircle"], "group %d goes in (%s, %s)" % [g.id, g.order, g.ai_state])
			check(not g.ai_state in ["second_wave", "reserve", "detach"], "group %d is not kept back" % g.id)
