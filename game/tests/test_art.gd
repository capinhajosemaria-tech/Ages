extends TestCase
## The models made in blender/: all there, and every part has its paint.


func test_every_building_has_its_model() -> void:
	for id: String in CitySim.load_new().kinds:
		var m := Painted.mesh("tribal/" + id)
		check(m != null and m.get_surface_count() > 0, "model of " + id)
		for i in m.get_surface_count():
			check(m.surface_get_material(i) is ShaderMaterial, "paint on %s, part %d" % [id, i])


func test_every_tree_has_a_far_version() -> void:
	for kind: String in Plants.all_trees():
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


# --- Day and night (0.2.4.3) ----------------------------------------------------

func test_village_hours_go_round() -> void:
	var r: Dictionary = DayCycle.rules()["village"]
	var day := float(r["minutes"]) * 60.0
	check(absf(DayCycle.village_hour(0.0, r) - float(r["start"])) < 0.01, "a new village starts at the hour in day.json")
	check(absf(DayCycle.village_hour(day, r) - float(r["start"])) < 0.01, "a day later it is the same hour")
	var before := DayCycle.village_hour(0.0, r)
	var most := 0.0
	var dark := 0
	for i in range(1, int(day)):
		var h := DayCycle.village_hour(i, r)
		most = maxf(most, fposmod(h - before, 24.0))
		before = h
		if h >= float(r["night_from"]) or h < float(r["night_to"]):
			dark += 1
	check(most < 0.2, "time never jumps (most in a second: %.2f h)" % most)
	check(absf(dark / day - float(r["night_share"])) < 0.01, "the night takes its share of the day")


func test_every_hour_has_light() -> void:
	for i in 240:
		var h := i * 0.1
		var l := DayCycle.look(h)
		check(float(l[2]) + float(l[4]) > 0.5, "somebody can see at %.1f" % h)
		check(DayCycle.sun_at(h).y > -0.001, "what lights the land at %.1f stands over it" % h)
	check(str(DayCycle.look(0.0).slice(1)) == str(DayCycle.look(23.99999).slice(1)) or absf(float(DayCycle.look(0.0)[2]) - float(DayCycle.look(23.999)[2])) < 0.01, "midnight has no seam")
	# The sun and the moon share one light: it must be out when one hands over to the other.
	for h: float in [DayCycle.DAWN, DayCycle.DUSK]:
		check(float(DayCycle.look(h)[2]) < 0.01, "the light is out when sun and moon change over")


func test_fires_belong_to_models() -> void:
	var spots := GameData.read_json("res://data/common/spots.json")
	for model: String in spots:
		if model != "_note":
			check(ResourceLoader.exists("res://assets/models/%s.glb" % model), "spots.json: %s exists" % model)
			for s: Array in spots[model]:
				check(s.size() == 5 and s[0] in ["fire", "torch", "window", "smoke"], "spots.json: a good spot in " + model)
	for which in 3:
		check(ResourceLoader.exists("res://assets/models/%s.glb" % CityModels.model("hut", which)), "hut %d exists" % which)


func test_a_turned_map_keeps_its_hour() -> void:
	var siege := GameData.read_json("res://data/common/maps/siege.json")
	check(BattleSetup.turned(siege).get("hour") == siege["hour"], "the fort turned round keeps its hour")


# --- The graphics round (0.2.5.5) ---------------------------------------------

func test_groves_turn_with_the_season() -> void:
	var early := 0
	var late := 0
	for i in 200:
		early += int(Plants.tree(true, 0.1, i / 200.0) in Plants.TURNED)
		late += int(Plants.tree(true, 0.9, i / 200.0) in Plants.TURNED)
		check(Plants.tree(false, 0.9, i / 200.0) in Plants.PINES, "pines stay green")
	check(early < 40 and late > 160, "few turned trees where it is early, most where it is late (%d, %d)" % [early, late])
	for kind: String in Plants.BUSHES + Plants.TURNED_BUSHES + ["boulder_0", "boulder_1", "driftwood", "shells", "grass_dry"]:
		check(ResourceLoader.exists("res://assets/models/nature/%s.glb" % kind), kind + " exists")


func test_leaves_lie_under_the_tree_that_shed_them() -> void:
	var map := Plants.litter_map([[Vector2(10, -20), 1.0, 5.0]], 100.0).get_image()
	check(map.get_pixel(61, 30).r > 0.7, "leaves under it")
	check_eq(map.get_pixel(30, 70).r, 0.0, "none far away")


func test_every_kind_of_man_has_both_models() -> void:
	for kind: String in Men.KINDS:
		for far in ["", "_far"]:
			check(ResourceLoader.exists("res://assets/models/troops/%s%s.glb" % [kind, far]), kind + far)


func test_puffs_and_arrows_never_run_out() -> void:
	var p := BattlePuffs.new()
	for i in BattlePuffs.MOST + 50:
		p.puff(BattlePuffs.DUST, Vector3(i, 0, 0), 0.5)
	for i in BattlePuffs.ARROWS + 20:
		p.land(Vector3(i, 0, 0), Vector3(1, -0.5, 0), true, false)
		p.land(Vector3(i, 0, 0), Vector3(0, -1, 0), true, true)
	check_eq(p._puffs.visible_instance_count, BattlePuffs.MOST, "the oldest puffs make way")
	check_eq(p._arrows.visible_instance_count, BattlePuffs.ARROWS, "the oldest arrows make way")
	p.free()


func test_showers_come_and_go() -> void:
	var r := Weather.rules()
	var wet := 0
	var most := 0.0
	var before := 0.0
	for i in 36000:
		var now := Weather.rain_at(i, r)
		if now < 0.0 or now > 1.0:
			check(false, "between dry and pouring")
		most = maxf(most, absf(now - before))
		before = now
		wet += int(now > 0.05)
	check(most < 0.1, "rain never starts all at once (%.2f)" % most)
	check(wet > 36000 * 0.05 and wet < 36000 * 0.3, "a shower now and then (%d s in ten hours)" % wet)
	check_eq(Weather.rain_at(200.0, r), 0.0, "a new village starts dry")


func test_what_is_set_for_all_plants_leaves_the_banners_alone() -> void:
	## The reach of the grass once stretched every banner across the village when the quality changed.
	var code := (preload("res://nature/banner.gdshader") as Shader).code + FileAccess.get_file_as_string("res://nature/painted.gdshaderinc")
	check(code.contains("float swing"), "the banner has a swing of its own")
	for shared: String in ["reach", "ground_color", "ground_size"]:
		check(RegEx.create_from_string("uniform[^;]*\\b%s\\b" % shared).search(code) == null, "only the grass has a setting called " + shared)


func test_a_cliff_goes_on_past_the_edge_of_the_map() -> void:
	## The rock of the valley once turned into smooth stretched earth where the battlefield ends.
	var t := BattleTerrain.from_dict(GameData.read_json("res://data/common/maps/vale_defense.json")["map"], GameData.read_json("res://data/common/battle_rules.json"))
	var rock := 0.0
	var edge := t.half() + 1.0
	for i in range(-int(t.half()), int(t.half())):
		for p: Vector2 in [Vector2(i, edge), Vector2(i, -edge), Vector2(edge, i), Vector2(-edge, i)]:
			rock = maxf(rock, BattleScenery.cliff(t, p))
	check(rock > 0.9, "bare rock past the edge (%.2f)" % rock)
	check(BattleScenery.cliff(t, Vector2(0, t.half() + 90.0)) < 0.1, "and none on the flat land far away")


func test_trees_have_leaves_and_a_light_model_for_far_away() -> void:
	for kind: String in Plants.all_trees() + Plants.BUSHES + Plants.TURNED_BUSHES:
		var near := Painted.mesh("nature/" + kind, true)
		check(_leaves(near) > 0, kind + " has leaves cut out of the picture")
		if Plants.is_tree(kind):
			var far := Painted.mesh("nature/" + kind + "_far", true)
			check(_leaves(far) > 0 and _leaves(far) * 3 < _leaves(near), kind + " is light from afar")
			check(absf(far.get_aabb().size.y / near.get_aabb().size.y - 1.0) < 0.2, kind + " keeps its height from afar")


func _leaves(m: Mesh) -> int:
	## Corners drawn with the shader of the leaves.
	var n := 0
	for i in m.get_surface_count():
		if (m.surface_get_material(i) as ShaderMaterial).shader == preload("res://nature/foliage.gdshader"):
			n += (m.surface_get_arrays(i)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	return n
