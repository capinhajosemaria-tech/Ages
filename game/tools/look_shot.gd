extends SceneTree
## Close looks at the village's art, without the menus (run like ui_shot.gd): -- <folder> [name ...]

const VIEWS := {
	"hero": [Vector2(31, -51), 25.0, 0.75], "hero2": [Vector2(28, -48), 24.0, 1.2],
	"close": [Vector2(35, -51), 27.0, 0.45], "shore": [Vector2(20, -44), 34.0, -0.5], "village": [Vector2(34, -50), 62.0, 0.2],
	"chief": [Vector2(36, -54), 12.5, 0.75], "hut": [Vector2(24, -43), 11.0, 0.3], "gatherers": [Vector2(74, -52), 13.0, 0.4],
	"woodcutter": [Vector2(56, -42), 13.0, 0.4], "war_camp": [Vector2(12, -62), 17.0, 0.4], "wood": [Vector2(60, -112), 40.0, 0.2], "far": [Vector2(0, 0), 190.0, 0.0],
}


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var city: CityScene = (load("res://city/city.tscn") as PackedScene).instantiate()
	root.add_child(city)
	current_scene = city
	city._hud.close_sheet()
	city._hud.visible = false
	var s := city.sim
	s.stock = {"food": 900.0, "wood": 2000.0}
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
	for v: String in VIEWS:
		if args.size() > 1 and not args.slice(1).has(v):
			continue
		var at: Vector2 = VIEWS[v][0]
		for b in s.buildings:
			if b.kind["id"] == v or (v == "chief" and b.id == s.buildings[0].id):
				at = b.at
		city._camera.position = city._view.pos3(at)
		city._camera.distance = VIEWS[v][1]
		city._camera.yaw = VIEWS[v][2]
		for i in 3:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(args[0].path_join(v + ".png"))
		print(v, " draws ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " tris ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	quit()
