extends SceneTree
## Plays the opening of the village quickly and photographs it (run like ui_shot.gd): -- <folder>

var out := "/tmp/shots"
var city: CityScene


func _initialize() -> void:
	if not OS.get_cmdline_user_args().is_empty():
		out = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(out)
	_run.call_deferred()


func _put(id: String, near: Vector2) -> void:
	for r in range(0, 40, 2):
		for k in 16:
			if city.sim.place(id, near + Vector2.from_angle(k * TAU / 16.0) * r) == "":
				return
	print("no room for ", id)


func _run() -> void:
	Graphics.for_photo(root)
	var t := Time.get_ticks_msec()
	city = (load("res://city/city.tscn") as PackedScene).instantiate()
	root.add_child(city)
	current_scene = city
	print("open ms ", Time.get_ticks_msec() - t)
	await _shot("city_welcome")
	city._hud.close_sheet()
	var s := city.sim
	s.stock.merge({"food": 400.0, "wood": 2000.0}, true)
	print(s.build_road(Vector2(62, -48.5), Vector2(80, -95)), s.build_road(Vector2(14, -48.5), Vector2(14, -112)), s.build_road(Vector2(36, -48.5), Vector2(44, 10)))
	for x: Array in [["gatherers", Vector2(80, -92)], ["woodcutter", Vector2(16, -108)], ["hut", Vector2(50, -40)], ["hut", Vector2(20, -42)], ["hut", Vector2(46, -20)], ["war_camp", Vector2(8, -76)], ["hut", Vector2(36, -20)]]:
		_put(x[0], x[1])
	s.run(110)
	s.train(s.buildings[6])
	s.run(32)
	s.train(s.buildings[6])
	s.run(10)
	_put("hut", Vector2(36, 0))
	s.run(5)
	city.picked = s.buildings[6]
	await _shot("city_village")
	city._camera.distance = 26
	city._camera.position = city._view.pos3(s.buildings[6].at)
	await _shot("city_near")
	city.picked = null
	city._camera.distance = 190
	city._camera.position = Vector3(0, 0, 0)
	await _shot("city_far")
	city._camera.distance = 60
	city._camera.position = Vector3(14, 0, -70)
	city.take_tool("gatherers")
	city._view.ghost("gatherers", s.lot_at("gatherers", Vector2(24, -70)))
	s.time = 400.0
	s.raid = "warning"
	await _shot("city_build")
	s.raid = "arrived"
	city._hud.show_raid(s)
	await _shot("city_raid")
	city._hud.show_menu()
	await _shot("city_menu")
	quit()


func _shot(name: String) -> void:
	for i in 8 if name != "city_build" else 2:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join(name + ".png"))
