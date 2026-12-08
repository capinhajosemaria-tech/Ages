extends SceneTree
func _initialize() -> void:
	var d := GameData.load_all()
	for f in ["common/test_battle.json", "common/maps/valley.json", "common/maps/hill_fort.json", "common/maps/river_crossing.json"]:
		var base := GameData.read_json(GameData.DATA_DIR + "/" + f)
		var units := {}
		for u: Dictionary in d.rosters["tribal"]:
			units[u["id"]] = u
		var t0 := Time.get_ticks_msec()
		var sim := BattleSim.create(d, BattleSetup.build(base, units, base["armies"]))
		var t1 := Time.get_ticks_msec()
		var steep := 0
		for b in sim.terrain._steep:
			steep += b
		var bad := 0
		for g in sim.groups:
			if not sim.terrain.walkable(g.anchor): bad += 1
		var r := sim.terrain.route(Vector2(0, 40), Vector2(0, -40))
		sim.start_battle()
		var t2 := Time.get_ticks_msec()
		sim.run(240)
		print("%s build %d ms, steep %d, unwalkable spawns %d, route %d pts, 240 s in %d ms -> result '%s' losses %s plan %s" % [f, t1 - t0, steep, bad, r.size(), Time.get_ticks_msec() - t2, sim.result, sim.losses, sim.ai.plan])
	quit()
