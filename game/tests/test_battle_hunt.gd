extends TestCase
## Regression tests for what the bug hunt found (tools/bug_hunt.gd, 2026-12-24).

static var _d: GameData


func _data() -> GameData:
	if _d == null:
		_d = GameData.load_all()
	return _d


func _sim(groups: Array, map := {"size": 120}) -> BattleSim:
	## groups: [team, unit, x, z, men]. No AI.
	var sim := BattleSim.create(_data(), {"map": map, "teams": []})
	sim.ai = null
	for g: Array in groups:
		sim.add_group(g[0], _data().units[g[1]], Vector2(g[2], g[3]), g[4])
	return sim


func test_nobody_dies_twice() -> void:
	## Two blows landing on one man in the same step counted him twice in the losses and the morale.
	var sim := _sim([[0, "spear_warrior", 0, 5, 4], [1, "spear_warrior", 0, -5, 4]])
	var victim := sim.groups[1].soldiers[0]
	victim.hp = 1.0
	for i in 5:
		sim._apply_damage(Vector2(0, 5), sim.groups[0], victim, 200.0)
	check(not victim.alive, "he falls")
	check_eq(sim.losses[1], 1, "and is counted once")
	check_eq(sim.groups[0].kills, 1, "one kill")


func test_melee_troops_deploy_in_front() -> void:
	## Spears have a reach, so they were taken for missile troops: the rows came out in list order.
	var army := [{"unit": "slinger", "groups": 2, "size": 8}, {"unit": "spear_warrior", "groups": 2, "size": 8}]
	var setup := BattleSetup.build({"map": {"size": 120}}, _data().units, [army, army], ["deep", "deep"])
	for team in 2:
		var side := 1.0 if team == 0 else -1.0
		for a: Dictionary in setup["teams"][team]["groups"]:
			for b: Dictionary in setup["teams"][team]["groups"]:
				if a["unit"] == "spear_warrior" and b["unit"] == "slinger":
					check(float(a["z"]) * side < float(b["z"]) * side, "spears stand nearer the enemy than slingers")


func test_no_corner_of_the_fort_is_cut_off() -> void:
	## Behind the hall lay a yard shut in by the stairs: groups set down there never came out.
	for turned in [false, true]:
		var setup := GameData.read_json("res://data/common/maps/siege.json")
		if turned:
			setup = BattleSetup.turned(setup)
		var t := BattleTerrain.from_dict(setup["map"], BattleSim.load_rules())
		var parts := {}
		for r in t._region:
			if r > 0:
				parts[r] = true
		check_eq(parts.size(), 2, "only inside and outside the walls")


func test_a_man_behind_a_field_wall_walks_round_it() -> void:
	## Standing in a nav cell the wall runs through, he was sent to a cell on the far side of it.
	var map: Dictionary = GameData.read_json("res://data/common/maps/farmstead.json")["map"]
	var sim := _sim([[0, "spear_warrior", 0.1, 24.3, 1], [1, "spear_warrior", 50, 50, 1]], map)
	var g := sim.groups[0]
	g.soldiers[0].pos = Vector2(0.1, 24.3)
	sim.order_move(g, Vector2(13, 3))
	sim.run(20.0)
	check(g.soldiers[0].pos.distance_to(Vector2(13, 3)) < 1.5, "he gets there (at %s)" % g.soldiers[0].pos)


func test_a_place_nobody_can_reach_is_approached_not_walked_through() -> void:
	## Sent up a cliff, the formation marched on through the rock and left its men at the foot.
	var map: Dictionary = GameData.read_json("res://data/common/maps/valley.json")["map"]
	var sim := _sim([[0, "spear_warrior", 26, 44, 10], [1, "spear_warrior", 0, -50, 1]], map)
	var g := sim.groups[0]
	var t := sim.terrain
	check(not t.reachable(g.anchor, Vector2(60, 32.7)), "the rim can't be reached")
	sim.order_move(g, Vector2(60, 32.7))
	sim.run(25.0)
	check(t.reachable(g.anchor, Vector2(26, 44)) and t.walkable(g.anchor), "they stay on ground they can walk")
	check_eq(g.order, "guard", "and know they have arrived")
	for s in g.soldiers:
		check(s.pos.distance_to(g.slots[s]) < 2.0, "each in his place")
