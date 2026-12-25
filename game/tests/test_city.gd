extends TestCase
## The village (0.2.1): roads, lots, work, people, warriors, the raid and saving, as pure rules.


func _rich() -> CitySim:
	var c := CitySim.load_new()
	# With room for all of it: what the stores can't hold would be lost.
	_wise(c)
	c.buildings[0].kind = c.buildings[0].kind.duplicate()
	c.buildings[0].kind["stores"] = {"food": 1e5, "wood": 1e5, "stone": 1e5, "hides": 1e5}
	c.stock.merge({"food": 5000.0, "wood": 5000.0, "stone": 500.0, "hides": 500.0}, true)
	return c


func _wise(c: CitySim) -> CitySim:
	## The elders know everything.
	c.known.assign(c.techs.keys())
	return c


func _spot(c: CitySim, id: String, near: Vector2) -> Vector2:
	## A point by the first road where that building fits.
	for r in range(0, 40, 2):
		for k in 16:
			var p := near + Vector2.from_angle(k * TAU / 16.0) * r
			if c.lot_at(id, p)["why"] == "":
				return p
	return Vector2.INF


func _place(c: CitySim, id: String, near := Vector2(36, -48)) -> CityBuilding:
	var p := _spot(c, id, near)
	check(p != Vector2.INF, "there is room for %s" % id)
	check_eq(c.place(id, p), "", "place " + id)
	return c.buildings[-1]


func test_the_start_stands_on_dry_land() -> void:
	var c := CitySim.load_new()
	check_eq(c.buildings.size(), 1, "the chief's hut")
	check(c.map.can_build(c.buildings[0].at), "on land")
	check(c.buildings[0].door().distance_to(c.roads.nearest(c.buildings[0].door())["at"]) < 3.5, "its door is on the road")
	check(c.map.to_water(Vector2(-120, 120)) < 0.0, "sea in the south-west")
	check(c.map.to_water(Vector2(-113, -125)) < 0.0, "river in the north-west")
	check(c.map.height(Vector2(-120, 120)) < CityMap.WATER_LEVEL and c.map.height(c.map.centre) > 0.5, "water low, village high")
	check(c.map.trees.size() > 500, "woods (%d trees)" % c.map.trees.size())


func test_roads_join_where_they_cross() -> void:
	var r := CityRoads.new()
	check(r.add(Vector2(-10, 0), Vector2(10, 0)), "first road")
	check(r.add(Vector2(0, -10), Vector2(0, 10)), "a road across it")
	check_eq(r.links.size(), 4, "cut in four at the crossing")
	check_eq(r.points.size(), 5, "one point in the middle")
	check(not r.add(Vector2(-10, 0), Vector2(0, 0)), "the same road twice is no road")
	check(r.add(Vector2(5, 0), Vector2(5, 8)), "a road from the middle of another")
	check_eq(r.links.size(), 6, "which is cut there")
	check_eq(r.reached_from(Vector2(-10, 1), 3.0).size(), 6, "all joined")
	r.add(Vector2(50, 50), Vector2(60, 50))
	check_eq(r.reached_from(Vector2(-10, 1), 3.0).size(), 6, "a far road is not")
	r.remove(r.nearest(Vector2(55, 50))["link"])
	check_eq(r.points.size(), 7, "loose points go")
	check_eq(r.snap(Vector2(9, 1), 4.0), Vector2(10, 0), "ends pull")
	check_eq(r.snap(Vector2(-6, 1), 4.0), Vector2(-6, 0), "so does the middle")


func test_road_rules() -> void:
	var c := _rich()
	var from: Vector2 = c.roads.points[1]
	check_eq(c.build_road(from, from + Vector2(1, 0)), "Too short", "too short")
	check_eq(c.build_road(Vector2(20, -48.5), Vector2(-120, 120)), "Roads can't cross water", "not over the sea")
	check(c.build_road(Vector2(30, -48.5), Vector2(36, -75)).contains("in the way"), "not through the hut")
	check_eq(c.build_road(Vector2(62, -48.5), Vector2(80, -30)), "", "a good road")


func test_lots_face_the_road() -> void:
	var c := _rich()
	var hut := _place(c, "hut")
	var near := c.roads.nearest(hut.door())
	check(near["d"] < 2.5, "door by the road (%.1f m)" % near["d"])
	check(hut.front().dot(((near["at"] as Vector2) - hut.at).normalized()) > 0.95, "looking at it")
	check(c.place_problem("hut", hut.at, hut.angle).contains("in the way"), "not on top of another")
	var wild := c.lot_at("hut", Vector2(80, -30))
	check(not wild["road"] and wild["why"] == "" and wild["at"] == Vector2(80, -30), "away from the roads it stands where it is put (%s)" % wild["why"])
	c.stock["wood"] = 3.0
	check(String(c.lot_at("hut", _spot_free(c))["why"]).begins_with("Needs 30 wood"), "wood is asked for")


func _spot_free(c: CitySim) -> Vector2:
	var had: float = c.stock["wood"]
	c.stock["wood"] = 1000.0
	var p := _spot(c, "hut", Vector2(36, -48))
	c.stock["wood"] = had
	return p


func test_building_costs_and_takes_time() -> void:
	var c := _rich()
	var hut := _place(c, "hut")
	check_eq(c.stock["wood"], 4970.0, "paid")
	check_eq(c.homes(), 8, "no homes before it stands")
	c.run(13)
	check(hut.done(), "it stands")
	check_eq(c.homes(), 13, "5 more homes")
	check_eq(c.demolish(hut), "", "pulled down")
	check_eq(c.stock["wood"], 4985.0, "half the wood back")
	check(c.demolish(c.buildings[0]) != "", "the chief stays")


func test_work_needs_road_people_and_trees() -> void:
	var c := _rich()
	c.build_road(Vector2(62, -48.5), Vector2(80, -95))
	var camp := _place(c, "gatherers", Vector2(78, -90))
	c.run(17)
	check_eq(camp.workers, 4, "filled by itself")
	check(c.makes(camp)["food"] > 30.0, "among the trees it makes food (%.0f)" % c.makes(camp)["food"])
	check_eq(c.problem(camp), "", "all well")
	c.toggle_work(camp)
	check_eq(c.problem(camp), "Work stopped", "stopped by hand")
	check_eq(camp.workers, 0, "and the workers are free")
	c.toggle_work(camp)
	for l in c.roads.links.duplicate():
		if c.roads.points[l.x].x > 60 or c.roads.points[l.y].x > 65:
			c.remove_road(l)
	check_eq(c.hint(camp), "No road: half the work", "cut off")
	check_eq(c.problem(camp), "", "but the work goes on")
	check(absf(c.makes(camp)["food"] - 20.0 * 1.25 * camp.woods * c.spirit()) < 0.1, "at half")


func test_food_comes_before_wood() -> void:
	var c := _rich()
	c.build_road(Vector2(62, -48.5), Vector2(80, -95))
	var wood := _place(c, "woodcutter", Vector2(78, -90))
	var camp := _place(c, "gatherers", Vector2(80, -80))
	c.run(40)
	check_eq([camp.workers, wood.workers], [4, 3], "hands enough for both")
	c.people = 4
	c.stock["food"] = 20.0
	c.refresh()
	check(camp.workers >= 2 and wood.workers >= 1 and camp.workers + wood.workers == 4, "few people: fed first, then wood (%d, %d)" % [camp.workers, wood.workers])


func test_a_village_of_warriors_still_cuts_wood() -> void:
	## Found by tools/village_probe.gd: with most men under arms everybody else gathered food for ever.
	var c := _rich()
	c.build_road(Vector2(62, -48.5), Vector2(80, -95))
	var wood := _place(c, "woodcutter", Vector2(78, -90))
	var camp := _place(c, "gatherers", Vector2(80, -80))
	var other := _place(c, "gatherers", Vector2(70, -110))
	for b: CityBuilding in [wood, camp, other]:
		b.built = 999.0
	c.people = 18
	c.groups.assign([{"id": 90, "unit": "spear_warrior", "size": 6}, {"id": 91, "unit": "spear_warrior", "size": 6}])
	c.stock["food"] = 50.0
	c.refresh()
	check_eq(wood.workers, 0, "little food: everybody gathers")
	c.stock["food"] = 320.0
	c.refresh()
	check(wood.workers >= 1, "food put by: somebody cuts wood (%d)" % wood.workers)


func test_woodcutters_fell_trees_that_grow_back() -> void:
	var c := _rich()
	c.build_road(Vector2(62, -48.5), Vector2(80, -95))
	var w := _place(c, "woodcutter", Vector2(78, -90))
	c.run(16)
	var trees := c.map.trees_near(w.at, 34)
	c.run(120)
	var left := c.map.trees_near(w.at, 34)
	check(left <= trees - 5, "trees fell (%d -> %d)" % [trees, left])
	w.open = false
	c.run(440)
	check_eq(c.map.trees_near(w.at, 34), trees, "and grew back")


func test_people_come_and_go() -> void:
	var c := _rich()
	_place(c, "hut")
	c.run(100)
	check_eq(c.people, 13, "families fill the homes")
	c.stock["food"] = 0.0
	c.run(65)
	check(c.people <= 11, "hungry people leave (%d)" % c.people)
	check_eq(c.stock["food"], 0.0, "no food below nothing")


func test_training_takes_people() -> void:
	var c := _rich()
	var camp := _place(c, "war_camp")
	check_eq(c.train(camp), "Still being built", "not before it stands")
	c.run(51)
	check_eq(c.train(camp), "", "trains")
	check_eq(c.idle(), 4, "four left their work")
	check_eq(c.train(camp), "Already training", "one at a time")
	c.run(31)
	check_eq(c.groups.size(), 1, "one group")
	check_eq(c.warriors(), 4, "of four")
	c.people = 14
	check_eq(c.train(camp), "Too few would be left to work", "somebody has to feed them")
	c.people = 60
	for i in 2:
		check_eq(c.train(camp), "", "another")
		c.run(31)
	check_eq(c.groups.map(func(g: Dictionary) -> int: return g["size"]), [8, 4], "they fill a band before they begin another")
	for i in 3:
		check_eq(c.train(camp), "", "more men for them")
		c.run(31)
	check_eq(c.groups.map(func(g: Dictionary) -> int: return g["size"]), [8, 8, 8], "eight in each")
	check(c.train(camp).contains("can keep 3 bands of 8") and c.train(camp, "slinger").contains("can keep 3"), "which is all the tribe keeps")
	c.disband(c.groups[1]["id"])
	check_eq([c.groups.size(), c.warriors()], [2, 16], "one laid down its weapons")
	check_eq(c.train(camp, "slinger"), "", "so slingers can take its place")
	c.run(31)
	check_eq(c.groups[-1]["unit"], "slinger", "and there they are")


func test_raid_comes_with_warning_and_goes_home() -> void:
	var c := _rich()
	c.groups.assign([{"id": 90, "unit": "spear_warrior", "size": 4}, {"id": 91, "unit": "spear_warrior", "size": 4}])
	c.people = 20
	var seen: Array = []
	for i in 920:
		c.run(1)
		for e in c.events:
			if e["type"] == "raid":
				seen.append(e["stage"])
				check(e["words"] != "" or e["stage"] == "arrived", "words for " + String(e["stage"]))
		c.events.clear()
	check_eq(seen, ["rumour", "warning", "arrived"], "a sign, a warning, then they are here")
	check_eq(c.raiders(), 5, "a small band first")
	var at := c.time
	c.run(10)
	check_eq(c.time, at, "the village waits for the battle")
	var enc := c.encounter()
	check_eq(enc["teams"][0].size(), 2, "both groups fight")
	var food: float = c.stock["food"]
	var people := c.people
	var rep := c.raid_over(true, 5)
	check_eq(rep["dead"], 3, "three dead")
	check_eq(c.people, people - 3, "gone from the village")
	check_eq(c.groups.map(func(g: Dictionary) -> int: return g["size"]), [5], "survivors close ranks")
	check_eq(c.stock["food"], food + 40.0, "loot")
	c.raid_over(true, 5)
	check_eq(c.stock["food"], food + 40.0, "only once")
	c.run(1)
	check(c.time > at, "life goes on")
	check_eq([c.raid, c.raids_past], ["quiet", 1], "and the next raid is still to come")
	check(c.raiders() >= 20 and absf(c.raid_in() - (1800.0 - c.time)) < 1.0, "the great one, at half an hour (%d men)" % c.raiders())


func test_in_a_raid_only_your_own_can_be_placed() -> void:
	## While deploying in the simulator both armies can be moved about; the raiders can't.
	var b := BattleScene.new()
	var setup := GameData.read_json("res://data/common/maps/outskirts.json")
	var enc := _rich().encounter()
	setup["teams"] = [{"groups": [{"unit": "spear_warrior", "size": 4, "x": 0, "z": 24}]}, {"groups": enc["teams"][1]}]
	b.sim = BattleSim.create(GameData.load_all(), setup)
	check_eq(b.sim.phase, "deploy", "it starts with deployment")
	check(b.can_command(BattleSim.ENEMY), "the simulator lets you place both")
	b.raid = true
	check(b.can_command(BattleSim.PLAYER) and not b.can_command(BattleSim.ENEMY), "a raid only your own")
	check_eq(b.sim.groups_of(BattleSim.ENEMY).size(), 2, "two groups of raiders")
	b.free()


func test_a_lost_raid_costs() -> void:
	var c := _rich()
	_place(c, "hut")
	c.run(13)
	c.raids_past = 1  # the great raid
	c.raid = "arrived"
	c.groups.assign([{"id": 90, "unit": "spear_warrior", "size": 4}])
	c.stock.merge({"food": 100.0, "wood": 50.0}, true)
	c.raid_over(false, 0)
	check_eq([c.stock["food"], c.stock["wood"]], [60.0, 30.0], "40% carried off")
	check_eq(c.buildings.size(), 1, "a hut burned")
	check_eq(c.groups.size(), 0, "no warriors left")


func test_save_brings_it_all_back() -> void:
	var c := _rich()
	c.build_road(Vector2(62, -48.5), Vector2(80, -95))
	_place(c, "woodcutter", Vector2(78, -90))
	_place(c, "hut")
	var camp := _place(c, "war_camp")
	c.run(90)
	c.train(camp)
	c.run(10)
	c.buildings[0].kind = c.kinds["chief_hut"]
	c.stock.merge({"food": 300.0, "wood": 300.0, "stone": 100.0, "hides": 80.0}, true)
	var path := "user://villages/test.json"
	check_eq(CitySave.write(c, path), "", "written")
	var back := CitySave.from_dict(CitySave.read(path))
	DirAccess.remove_absolute(path)
	# Both go on alike: nothing the rules use was left out.
	c.run(120)
	back.run(120)
	# The save time is read once per dict: reading it again could cross a second and break the match.
	var before := CitySave.to_dict(c)
	var after := CitySave.to_dict(back)
	check_eq(JSON.stringify(after), JSON.stringify(before).replace(String(before["saved"]), String(after["saved"])), "the same village two minutes later")
	check(CitySave.from_dict({"format": 99}) == null, "another format is refused")


func test_a_plain_opening_meets_the_raid_with_warriors() -> void:
	## A simple way to play the slice: it must be possible to feed the village and have an army in time.
	var c := _wise(CitySim.load_new())
	c.stock["stone"] = 60.0
	check_eq(c.build_road(Vector2(62, -48.5), Vector2(80, -95)), "", "road to the wood")
	check_eq(c.build_road(Vector2(14, -48.5), Vector2(14, -112)), "", "road to the other wood")
	var todo := [["gatherers", Vector2(80, -92)], ["woodcutter", Vector2(16, -108)], ["hut", Vector2(36, -48)], ["hut", Vector2(36, -48)], ["gatherers", Vector2(80, -92)],
		["war_camp", Vector2(20, -80)], ["hut", Vector2(36, -48)], ["woodcutter", Vector2(16, -108)], ["hut", Vector2(36, -48)], ["hut", Vector2(20, -80)]]
	var log := ""
	while c.raid != "arrived":
		c.run(5)
		if not todo.is_empty() and c.missing(c.kinds[todo[0][0]]["cost"]) == "":
			var p := _spot(c, todo[0][0], todo[0][1])
			if p != Vector2.INF:
				c.place(todo[0][0], p)
				todo.pop_front()
		for b in c.buildings:
			if b.kind.has("trains") and c.people >= 14:
				c.train(b)
		if int(c.time) % 60 < 5:
			log += "%d:%dp %df %dw %dg | " % [c.time, c.people, c.stock["food"], c.stock["wood"], c.warriors()]
	print("INFO opening: ", log, todo.size(), " left")
	check(c.warriors() >= 8, "at least two groups (%d men)" % c.warriors())
	check(c.stock["food"] > 0.0, "nobody starves")


func test_the_map_is_900_metres_and_the_village_sees_only_its_part() -> void:
	var c := CitySim.load_new()
	check_eq(c.map.size, 900.0, "the whole map")
	check(c.fog.seen(c.map.centre), "the village's own ground is known")
	check(not c.fog.seen(c.map.centre + Vector2(300, 0)), "300 m away is not known yet")


func test_nothing_is_built_in_the_unknown() -> void:
	var c := _rich()
	var far := c.map.centre + Vector2(300, 0)
	check(not c.fog.seen(far), "the spot is unknown")
	check(c.place_problem("hut", far, 0.0) != "", "no house in the fog")


func test_a_building_shows_what_is_round_it() -> void:
	var c := _rich()
	var b := _place(c, "hut")
	check(c.fog.seen(b.at + Vector2(50, 0)), "50 m round a new house is known")
	check(c.fog.version > 0, "the picture changes when the map does")


func test_a_loaded_village_still_knows_the_land_round_its_houses() -> void:
	var c := _rich()
	# On the edge of what is known at the start, so its own ring reaches further.
	var b: CityBuilding = null
	for k in 64:
		var at := c.map.centre + Vector2.from_angle(k * TAU / 64.0) * 115.0
		if b == null and c.fog.seen(at) and c.map.can_build(at):
			b = c._raise("hut", at, 0.0)
	check(b != null, "a house near the edge")
	var again := CitySave.from_dict(JSON.parse_string(JSON.stringify(CitySave.to_dict(c), "", true, true)))
	check_eq(again.fog.picture(), c.fog.picture(), "the same land is known after loading")


func test_the_unknown_is_told_by_area() -> void:
	var f := CityFog.new(900.0)
	f.reveal(Vector2(100, 100), 20.0)
	check(f.any_seen(Rect2(60, 60, 45, 45)), "a corner of it is known")
	check(not f.any_seen(Rect2(-100, -100, 45, 45)), "nothing of it is known")
	check(not f.any_seen(Rect2(440, 440, 45, 45)), "past the edge of the map")


func _dry_point(c: CitySim, r: float) -> Vector2:
	## A point of dry land r metres from the village, or INF.
	for i in 24:
		var p: Vector2 = c.map.centre + Vector2.RIGHT.rotated(TAU * i / 24.0) * r
		if c.map.to_water(p) > CityMap.SHORE and absf(p.x) < c.map.half() - 10.0 and absf(p.y) < c.map.half() - 10.0:
			return p
	return Vector2.INF


func _sea_point(c: CitySim) -> Vector2:
	## A point in the sea within 440 m of the village, or INF.
	for r in range(100, 440, 10):
		for i in 24:
			var p: Vector2 = c.map.centre + Vector2.RIGHT.rotated(TAU * i / 24.0) * float(r)
			if c.map.to_water(p) < 0.0 and absf(p.x) < c.map.half() and absf(p.y) < c.map.half():
				return p
	return Vector2.INF


func test_the_scout_walks_and_shows_the_fog_as_he_goes() -> void:
	var c := CitySim.load_new()
	var p := _dry_point(c, 170.0)
	check(p != Vector2.INF, "there is dry land 170 m out")
	check_eq(c.scout_to(p), "", "the scout is sent")
	check(not c.fog.seen(p), "the place is not known before he gets there")
	c.run(30.0)
	check(c.scout.at.distance_to(p) < 0.01, "he has arrived")
	check(c.fog.seen(p), "the place is known once he has walked there")


func test_the_scout_cannot_walk_on_water() -> void:
	var c := CitySim.load_new()
	var wet := _sea_point(c)
	check(wet != Vector2.INF, "there is sea within 440 m")
	check(c.scout_to(wet) != "", "he is not sent into the sea")
	check_eq(c.scout.moving, false, "and he does not move")


func test_every_site_is_on_dry_land_and_still_unknown() -> void:
	var c := CitySim.load_new()
	check(c.sites.list.size() >= 2, "there are sites to find")
	for s: Dictionary in c.sites.list:
		check(c.map.to_water(s["at"]) > CityMap.SHORE, "%s is on dry land" % s["id"])
		check(not c.fog.seen(s["at"]), "%s is in the unknown" % s["id"])


func test_a_ruin_gives_its_treasure_as_the_scout_finds_it() -> void:
	var c := CitySim.load_new()
	var ruin := c.sites.get_site("ruins_east")
	var wood: float = c.stock["wood"]
	c.scout.at = ruin["at"]
	c.step(0.1)
	check(ruin["found"], "the scout found the ruin")
	check(ruin["done"], "the ruin is looted")
	check_eq(c.stock["wood"] - wood, 120.0, "its wood came home")
	check(c.events.any(func(e: Dictionary) -> bool: return e["type"] == "found"), "the village is told")


func test_a_camp_guards_stone_until_our_warriors_beat_it() -> void:
	var c := CitySim.load_new()
	var camp := c.sites.get_site("camp_north")
	c.scout.at = camp["at"]
	c.step(0.1)
	check(camp["found"] and not camp["done"], "the camp is found and not yet cleared")
	check(not c.camp_at(camp["at"]).is_empty(), "the player can point at it")
	check(c.attack_problem(camp) != "", "with no warriors it is not attacked")
	c.groups.append({"id": 9, "unit": "spear_warrior", "size": 4})
	check_eq(c.attack_problem(camp), "", "with warriors it is attacked")
	var enc := c.site_encounter(camp)
	check_eq(enc["attacker"], "player", "our warriors are the attackers")
	check_eq(c.attacking, "camp_north", "the camp is the one out")
	check_eq(c.attack_problem(camp), "Your warriors are already out", "and no second attack starts")
	var wood: float = c.stock["wood"]
	var r := c.site_over(true, 3)
	check(camp["done"], "a won camp is cleared")
	check_eq(c.attacking, "", "nothing is out any more")
	check_eq(int(r["dead"]), 1, "one of the four fell")
	check_eq(c.stock["wood"] - wood, 40.0, "the camp's wood came home")


func test_the_scout_and_the_camps_come_back_from_a_save() -> void:
	var c := CitySim.load_new()
	var ruin := c.sites.get_site("ruins_east")
	c.scout.at = ruin["at"]
	c.step(0.1)
	c.groups.append({"id": 9, "unit": "spear_warrior", "size": 4})
	var camp := c.sites.get_site("camp_north")
	c.scout.at = camp["at"]
	c.step(0.1)
	c.site_encounter(camp)
	var back := CitySave.from_dict(CitySave.to_dict(c))
	check(back.sites.get_site("ruins_east")["done"], "the ruin stays looted")
	check(back.sites.get_site("camp_north")["found"], "the camp stays found")
	check_eq(back.attacking, "camp_north", "the camp that is out is still out")
	check(back.fog.seen(camp["at"]), "the ground round the scout is known")


func test_land_the_scout_has_walked_over_stays_known_in_a_save() -> void:
	## Until 0.2.5.9 only the ground round the houses and where he stood came back.
	var c := CitySim.load_new()
	var p := _dry_point(c, 190.0)
	c.scout.at = p
	c.step(0.1)
	c.scout.at = c.map.centre
	var back := CitySave.from_dict(JSON.parse_string(JSON.stringify(CitySave.to_dict(c), "", true, true)))
	check(back.fog.seen(p), "he has gone home, and the land he saw is still known")
	check_eq(back.fog.picture(), c.fog.picture(), "all of it")


func test_a_house_turns_in_hand_and_where_it_stands() -> void:
	## José, 2026-12-25: not being able to turn a building is a stupid thing for a game like this.
	var c := _rich()
	for id: String in c.kinds:
		if not c.kinds[id].has("key"):
			continue
		for turn in 8:
			var lot := c.lot_at(id, Vector2(20, -44), turn)
			lot["why"] = ""
			var b := CityBuilding.new()
			b.kind = c.kinds[id]
			b.at = lot["at"]
			b.angle = lot["angle"]
			var gap := b.to_road(Vector2(36, -48.5), Vector2(14, -48.5)) - 1.5
			check(lot["road"] and gap > 0.3 and gap < 1.0, "%s turned %d stands beside the road, not on it (%.2f m)" % [id, turn, gap])
	var hut := _place(c, "hut")
	var was := hut.angle
	check_eq(c.turn(hut), "", "it turns")
	check(absf(angle_difference(was, hut.angle)) > 0.1, "to another side")
	check_eq(c._room_problem("hut", hut.at, hut.angle, hut), "", "and stands on nothing")
	var back := CitySave.from_dict(CitySave.to_dict(c))
	check_eq(back.buildings[1].angle, hut.angle, "a save keeps it")


func test_a_road_drawn_by_hand() -> void:
	var c := _rich()
	var drawn := PackedVector2Array()
	for i in 41:
		drawn.append(Vector2(62.0 + i, -48.5 - sin(i / 40.0 * PI) * 9.0 + (0.3 if i % 2 == 1 and i < 40 else 0.0)))
	var way := CityBuild.eased(drawn)
	check(way.size() >= 4 and way.size() <= 14, "a bend in few points (%d)" % way.size())
	for p in drawn:
		var d := INF
		for i in range(1, way.size()):
			d = minf(d, p.distance_to(Geometry2D.get_closest_point_to_segment(p, way[i - 1], way[i])))
		check(d <= 1.0, "it follows the hand (%.2f)" % d)
	var n := c.roads.links.size()
	check_eq(c.build_path(way), "", "laid")
	check_eq(c.roads.links.size(), n + way.size() - 1, "stretch by stretch")
	check_eq(c.roads.reached_from(c.buildings[0].door(), 3.5).size(), c.roads.links.size(), "joined to the first road")
	n = c.roads.links.size()
	check(c.build_path(PackedVector2Array([Vector2(62, -48.5), Vector2(50, -60), Vector2(-120, 120)])) != "", "not into the sea")
	check_eq(c.roads.links.size(), n, "and nothing of it is laid")


func test_builders_raise_houses() -> void:
	var c := _rich()
	c.people = 6
	var a := _place(c, "war_camp")
	var b := _place(c, "hut")
	check_eq([a.workers, b.workers], [2, 0], "two may build when so few live here; the older site first")
	check(c.idle() > 0 and c.problem(b) == "" and c.hint(b) == "Waits for the builders", "the next only waits for its turn")
	c.toggle_first(b)
	check_eq([a.workers, b.workers], [0, 2], "or the one the player wants")
	c.people = 30
	c.refresh()
	check_eq([a.workers, b.workers], [4, 2], "a third of many")
	c.run(26)
	check(a.done() and b.done(), "both stand")
	c.people = 0
	var d := _place(c, "hut")
	c.run(20)
	check(d.built == 0.0 and c.problem(d) == "Nobody free to build it", "without hands nothing goes up")


func test_without_a_road_everything_takes_twice_as_long() -> void:
	var c := _rich()
	c.people = 40
	check_eq(c.place("war_camp", Vector2(80, -30)), "", "a camp in the open")
	var camp := c.buildings[-1]
	c.run(26)
	check(not camp.done(), "half as fast to build")
	c.run(26)
	check(camp.done(), "but it stands in the end")
	check_eq(c.train(camp), "", "it trains")
	c.run(31)
	check_eq(c.groups.size(), 0, "slowly")
	c.run(31)
	check_eq(c.groups.size(), 1, "too")


func test_the_player_says_who_gets_hands_first() -> void:
	var c := _rich()
	c.stock["food"] = 60.0
	c.build_road(Vector2(62, -48.5), Vector2(80, -95))
	var camp := _place(c, "gatherers", Vector2(80, -80))
	var wood := _place(c, "woodcutter", Vector2(78, -90))
	c.run(35)
	c.people = 3
	c.stock["food"] = 10.0
	c.refresh()
	check(camp.workers > wood.workers, "food first")
	c.toggle_first(wood)
	check_eq([camp.workers, wood.workers], [0, 3], "unless he says otherwise")
	check(CitySave.from_dict(CitySave.to_dict(c)).buildings[2].first, "a save keeps it")


func test_full_stores_lose_what_nobody_can_keep() -> void:
	## José, 2026-12-25: with full stores people live on what has just been brought in, and the rest is lost.
	var c := CitySim.load_new()
	c.build_road(Vector2(62, -48.5), Vector2(80, -95))
	var camp := _place(c, "gatherers", Vector2(78, -90))
	camp.built = 999.0
	c.stock["food"] = c.limit("food")
	c.refresh()
	check(c.made("food") > c.used("food") and c.lost("food") >= 0.0, "more comes in than is eaten")
	c.run(10)
	check_eq(c.stock["food"], c.limit("food"), "still full")
	camp.kind = camp.kind.duplicate(true)
	camp.kind["makes"]["food"] = 5.0
	c.run(30)
	check(c.stock["food"] < c.limit("food"), "when less comes in than is eaten the stores go down")


func test_morale_follows_how_people_live() -> void:
	var c := CitySim.load_new()
	c.run(60)
	check(c.morale > 60.0, "fed and warm they are content (%.0f)" % c.morale)
	var good := c.spirit()
	c.stock["food"] = 0.0
	c.stock["hides"] = 0.0
	c.run(400)
	check(c.morale < 25.0 and c.spirit() < good, "hungry and cold they are not (%.0f)" % c.morale)
	check(not c.content(), "and nobody new wants to come")


func test_a_quarry_stands_beside_stone_that_was_found() -> void:
	var c := _rich()
	var rock := c.sites.get_site("stone_north")
	c.fog.reveal(rock["at"], 60.0)
	check_eq(_spot(c, "quarry", rock["at"]), Vector2.INF, "nobody knows of the stone yet")
	rock["found"] = true
	var q := _place(c, "quarry", rock["at"])
	check(q != null and q.at.distance_to(rock["at"]) <= 20.0, "beside the outcrop")
	q.built = 999.0
	c.people = 20
	var had: float = c.stock["stone"]
	c.run(60)
	check(c.stock["stone"] > had, "it brings stone")
	check(c.lot_at("quarry", Vector2(40, -60))["why"] != "", "none in the village")


func test_raids_after_the_great_one_keep_coming() -> void:
	var c := _rich()
	c.raids_past = 2
	c.raid_ended = c.time
	var first := c.raiders()
	check_eq(c.raid_in(), 780.0, "after a rest")
	c.raids_past = 5
	check(c.raiders() > first, "and each is a little stronger (%d, %d)" % [first, c.raiders()])


func test_the_elders_learn_one_thing_at_a_time() -> void:
	var c := _rich()
	c.known.clear()
	check_eq(c.place("quarry", Vector2(40, -60)), "The elders must learn Stone Working first", "nobody knows how to break stone")
	check_eq(c.study("stone_working"), "Build the Elders' Fire first", "and nobody thinks about it")
	_place(c, "elders_fire").built = 999.0
	check_eq(c.place("elders_fire", Vector2(40, -20)), "One is enough", "one fire")
	check(c.study_problem("stone_working").contains("The scout has found stone"), "the elders ask for a stone to look at")
	c.sites.get_site("stone_north")["found"] = true
	check_eq(c.study("stone_working"), "", "they begin")
	c.run(20)
	var share := c.studied_share("stone_working")
	check(share > 0.2 and share < 0.6, "a third of the way (%.2f)" % share)
	c.people = 15
	check_eq(c.study("storage_pits"), "", "they may turn to another")
	c.run(5)
	check_eq(c.studied_share("stone_working"), share, "and forget nothing")
	c.study("stone_working")
	c.run(60)
	check("stone_working" in c.known and c.opened("quarry") and c.studying == "", "learned")
	check(not c.opened("war_camp") and c.study_problem("spears").begins_with("Needs"), "spears want a quarry at work")


func test_every_tech_can_be_reached() -> void:
	## Nothing asks for what only comes after it, and every building and troop that is locked has a key.
	var c := _rich()
	c.known.clear()
	_place(c, "elders_fire").built = 999.0
	c.people = 200
	for s in c.sites.list:
		s["found"] = true
		s["done"] = true
	c.fog.reveal(Vector2(-45, -186), 60.0)
	for i in 12:
		for id: String in ["hut", "hut", "quarry", "war_camp", "palisade", "watch_tower"]:
			if c.opened(id) and (id == "hut" or c.buildings.all(func(b: CityBuilding) -> bool: return b.kind["id"] != id)):
				c.stock.merge({"wood": 5000.0, "stone": 500.0, "food": 5000.0}, true)
				_place(c, id, Vector2(-45, -186) if id == "quarry" else Vector2(36, -48)).built = 999.0
		c.refresh()
		for id: String in c.can_study():
			c.known.append(id)
	check_eq(c.known.size(), c.techs.size(), "all of them (%s)" % [c.known])


func test_a_palisade_and_a_tower_help_in_a_raid() -> void:
	var c := _rich()
	var plain := c.warned_at()
	var map := String(c.encounter()["map_file"])
	_place(c, "watch_tower").built = 999.0
	_place(c, "palisade").built = 999.0
	check_eq(c.warned_at(), plain - 120.0, "the tower sees them two minutes earlier")
	check(c.encounter()["map_file"] != map, "and they fight behind the stakes")
	var t := BattleSim.create(GameData.load_all(), GameData.read_json("res://data/" + String(c.encounter()["map_file"]))).terrain
	check(t.route(Vector2(0, -20), Vector2(0, 30), 1.0).size() > 0, "through the gap in the middle")


func test_who_fell_is_remembered_by_troop() -> void:
	var c := _rich()
	c.people = 30
	c.groups.assign([{"id": 90, "unit": "spear_warrior", "size": 8}, {"id": 91, "unit": "slinger", "size": 8}])
	c.raid = "arrived"
	c.raid_over(true, 9, {"spear_warrior": 2, "slinger": 7})
	check_eq(c.groups.map(func(g: Dictionary) -> Array: return [g["unit"], g["size"]]), [["spear_warrior", 2], ["slinger", 7]], "the spears took the blow")
