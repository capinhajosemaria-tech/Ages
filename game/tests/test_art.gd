extends TestCase
## The models made in blender/: all there, and every part has its paint.


func test_every_building_has_its_model() -> void:
	for id: String in CitySim.load_new().kinds:
		var m := Painted.mesh("tribal/" + id)
		check(m != null and m.get_surface_count() > 0, "model of " + id)
		for i in m.get_surface_count():
			check(m.surface_get_material(i) is ShaderMaterial, "paint on %s, part %d" % [id, i])


func test_every_tree_has_a_far_version() -> void:
	for kind: String in CityFlora.LEAFY + CityFlora.PINES:
		var near := Painted.mesh("nature/" + kind, true)
		var far := Painted.mesh("nature/" + kind + "_far", true)
		check(far.get_aabb().size.y > near.get_aabb().size.y * 0.75, kind + " is as tall far away")


func test_a_yard_wears_the_grass_away() -> void:
	var w := WornMap.new(100.0)
	w.yard(Vector2(10, 5), Vector2(8, 6), 0.4)
	check(w.at(Vector2(10, 5)).g > 0.9, "bare earth under the hut")
	check(w.at(Vector2(30, 5)).g < 0.1, "grass 20 m away")
	w.road(Vector2(-40, 0), Vector2(0, 0), 1.0)
	check(w.at(Vector2(-20, 0)).r > 0.8, "a road")


func test_battle_maps_are_dressed() -> void:
	## Every map: its bridges, walls and huts have models, none turned inside out (they came out black).
	var rules := GameData.read_json("res://data/common/battle_rules.json")
	for m: Dictionary in GameData.read_json("res://data/common/battle_maps.json")["maps"]:
		var t := BattleTerrain.from_dict(GameData.read_json("res://data/" + String(m["file"]))["map"], rules)
		var b := BattleBuilt.new()
		b.build(t, WornMap.new(t.size))
		for path: String in b._sets:
			for at: Transform3D in b._sets[path]:
				if at.basis.determinant() <= 0.0:
					check(false, "%s inside out on %s" % [path, m["id"]])
		check_eq(b._sets.is_empty(), t.rocks.is_empty() and t.walls.is_empty() and t.huts.is_empty(), "things stand on " + String(m["id"]))
		b.free()


func test_the_drawn_ground_is_the_ground_of_the_rules() -> void:
	var t := BattleTerrain.from_dict(GameData.read_json("res://data/common/maps/first_blood.json")["map"], GameData.read_json("res://data/common/battle_rules.json"))
	for p: Vector2 in [Vector2(0, 0), Vector2(31, -22), Vector2(-59, 59)]:
		check_eq(BattleScenery.land_height(t, p), t.ground_height(p), "same height at %s" % p)
	var x := t.half() + 30.0
	check(BattleScenery.land_height(t, Vector2(x, t.river_center(x))) < BattleTerrain.WATER_LEVEL, "the river runs on past the edge")
	check_eq(BattleScenery.meadow(t, Vector2(0, t.river_center(0.0))), 0.0, "no grass in the river")
