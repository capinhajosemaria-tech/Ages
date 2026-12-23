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
	var s := CitySim.load_new()
	var g := CityGround.new()
	g.map = s.map
	g._worn = Image.create_empty(int(s.map.size / CityGround.WORN), int(s.map.size / CityGround.WORN), false, Image.FORMAT_RG8)
	g._wear_yard(s.buildings[0])
	var px := Vector2i((s.buildings[0].at + Vector2.ONE * s.map.half()) / CityGround.WORN)
	check(g._worn.get_pixelv(px).g > 0.9, "bare earth under the hut")
	check(g._worn.get_pixelv(px + Vector2i(60, 0)).g < 0.1, "grass 30 m away")
	g.free()
