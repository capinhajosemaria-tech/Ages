extends SceneTree
## Close looks at the village's art, without the menus (run like ui_shot.gd): -- <folder> [name[@hour][~rain] ...]

const VIEWS := {
	"hero": [Vector2(31, -51), 25.0, 0.75], "hero2": [Vector2(28, -48), 24.0, 1.2],
	"close": [Vector2(35, -51), 27.0, 0.45], "shore": [Vector2(20, -44), 34.0, -0.5], "village": [Vector2(34, -50), 62.0, 0.2],
	"chief": [Vector2(36, -54), 12.5, 0.75], "hut": [Vector2(24, -43), 11.0, 0.3], "gatherers": [Vector2(74, -52), 13.0, 0.4],
	"woodcutter": [Vector2(56, -42), 13.0, 0.4], "war_camp": [Vector2(12, -62), 17.0, 0.4], "wood": [Vector2(60, -112), 40.0, 0.2], "far": [Vector2(0, 0), 190.0, 0.0],
	"edge": [Vector2(140, 10), 45.0, 0.6], "mist": [Vector2(-60, 90), 110.0, 0.4],
	"ruins": [Vector2(200, 40), 24.0, 0.5], "camp": [Vector2(150, -250), 26.0, 0.3],
	"front": [Vector2(36, -53), 13.0, 3.3], "hut_front": [Vector2(44, -35), 11.0, 0.0],
}


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	Graphics.for_photo(root)
	var args := OS.get_cmdline_user_args()
	(root.get_node("Screens") as CanvasLayer).visible = false
	var city: CityScene = (load("res://city/city.tscn") as PackedScene).instantiate()
	root.add_child(city)
	current_scene = city
	city._hud.close_sheet()
	city._hud.visible = false
	var s := city.sim
	s.stock.merge({"food": 900.0, "wood": 2000.0}, true)
	s.build_road(Vector2(62, -48.5), Vector2(80, -70))
	s.build_road(Vector2(14, -48.5), Vector2(8, -80))
	s.build_road(Vector2(36, -48.5), Vector2(42, -10))
	for x: Array in [["hut", Vector2(24, -43)], ["woodcutter", Vector2(54, -42)], ["hut", Vector2(46, -34)], ["gatherers", Vector2(56, -55)], ["war_camp", Vector2(16, -62)], ["hut", Vector2(33, -30)]]:
		var done := false
		for r in range(0, 30, 2):
			for k in 16:
				if not done and s.place(x[0], (x[1] as Vector2) + Vector2.from_angle(k * TAU / 16.0) * r) == "":
					done = true
	for b in s.buildings:
		b.built = 999.0
		print(b.kind["id"], " ", b.at)
	for i in 3:
		await process_frame
	city.set_process(false)
	s.fog.reveal(Vector2(200, 40), 60.0)
	s.fog.reveal(Vector2(150, -250), 60.0)
	for p: Dictionary in s.sites.list:
		p["found"] = true
	city._ground.refresh_roads(s)
	# Half a minute of village life, so its people are out and about.
	s.people = 24
	for i in 300:
		s.time += 0.1
		city._view.refresh()
	for shot: String in (args.slice(1) if args.size() > 1 else VIEWS.keys()):
		var wet := float(shot.get_slice("~", 1)) if shot.contains("~") else 0.0
		var v := shot.get_slice("~", 0).get_slice("@", 0)
		city._day.set_hour(float(shot.get_slice("~", 0).get_slice("@", 1)) if shot.contains("@") else 16.5)
		var at: Vector2 = VIEWS[v][0]
		for b in s.buildings:
			if b.kind["id"] == v or (v == "chief" and b.id == s.buildings[0].id):
				at = b.at
		city._camera.position = city._view.pos3(at)
		city._camera.distance = VIEWS[v][1]
		city._camera.yaw = VIEWS[v][2]
		city._weather.show_rain(wet, city._camera.position, city._camera.distance, city._day)
		city._day.set_hour(city._day.asked)
		for i in 3:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(args[0].path_join(shot + ".png"))
		print(shot, " draws ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " tris ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	quit()
