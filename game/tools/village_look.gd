extends SceneTree
## Photographs a village that has everything: its sheets, a fire, a building in hand, the raid (run like
## ui_shot.gd): -- <folder> [ui size] [night] [part ...]. Parts: town, fire, turn, stores, lore, chief, bands, camp,
## last, raid, report, menu, settings; all of them when none is named.

const PARTS := ["town", "fire", "turn", "stores", "lore", "chief", "bands", "camp", "last", "raid", "report", "menu", "settings"]

var out := ""
var city: CityScene


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	Graphics.for_photo(root)
	var args := Array(OS.get_cmdline_user_args())
	out = args.pop_front()
	DirAccess.make_dir_recursive_absolute(out)
	var parts := args.filter(func(a: String) -> bool: return a in PARTS)
	if parts.is_empty():
		parts = PARTS
	for a: String in args:
		if a.is_valid_float():
			GameSettings.ui_size = float(a)
			root.content_scale_factor = GameSettings.ui_size
	GameSettings.tips = false
	GameSettings.edge_scroll = false
	(root.get_node("Screens") as CanvasLayer).visible = false
	city = (load("res://city/city.tscn") as PackedScene).instantiate()
	root.add_child(city)
	city._hud.close_sheet()
	_build()
	if "night" in args:
		city.sim.time = 380.0
	for part: String in parts:
		call("_" + part)
		await _shot(part)
		city._hud._drop()
		city.take_tool("")
		city.picked = null
	quit()


func _build() -> void:
	var s := city.sim
	s.known.assign(s.techs.keys())
	s.stock.merge({"food": 900.0, "wood": 3000.0, "stone": 500.0, "hides": 90.0}, true)
	s.people = 34
	s.build_road(Vector2(62, -48.5), Vector2(80, -70))
	s.build_road(Vector2(14, -48.5), Vector2(8, -80))
	var rock := s.sites.get_site("stone_north")
	rock["found"] = true
	s.fog.reveal(rock["at"], 50.0)
	for id: String in ["hut", "hut", "hut", "hut", "elders_fire", "war_camp", "gatherers", "woodcutter", "watch_tower", "provision_shelter", "hut", "well", "quarry"]:
		_put(id, rock["at"] if s.kinds[id].has("digs") else Vector2(40, -50))
	for b in s.buildings:
		b.built = 999.0
	s._muster("spear_warrior", 8)
	s._muster("slinger", 8)
	s.run(2)
	s.events.clear()


func _put(id: String, near: Vector2) -> void:
	for r in range(4, 60, 2):
		for k in 16:
			if city.sim.place(id, near + Vector2.from_angle(k * TAU / 16.0) * r) == "":
				return
	print("no room for ", id)


func _look(at: Vector2, distance: float) -> void:
	city._camera.position = city._view.pos3(at)
	city._camera.distance = distance


func _town() -> void:
	_look(Vector2(40, -50), 62.0)
	city.picked = city.sim.buildings.filter(func(b: CityBuilding) -> bool: return b.kind["id"] == "war_camp")[0]


func _fire() -> void:
	var hut: CityBuilding = city.sim.buildings.filter(func(b: CityBuilding) -> bool: return b.kind["id"] == "hut")[0]
	city.sim.set_fire(hut)
	hut.fire = 0.7
	_look(hut.at, 30.0)


func _turn() -> void:
	for b in city.sim.buildings:
		b.fire = 0.0
	_look(Vector2(40, -20), 50.0)
	city.take_tool("hut")
	city.turn_it(1)
	Input.warp_mouse(root.get_visible_rect().size * 0.5)


func _stores() -> void:
	city._hud.show_stores(city.sim)


func _lore() -> void:
	city.sim.known.assign(["stone_working", "spears"])
	city._hud.show_lore(city.sim)


func _chief() -> void:
	city._hud.show_chief(city.sim)


func _bands() -> void:
	city._hud.show_bands(city.sim)


func _camp() -> void:
	city._hud.show_camp(city.sim, _site(false))


func _last() -> void:
	city._hud.show_camp(city.sim, _site(true))


func _site(ends: bool) -> Dictionary:
	var s: Dictionary = city.sim.sites.get_site("red_village") if ends else city.sim.sites.list.filter(func(x: Dictionary) -> bool: return x["kind"] == "camp" and x["id"] != "red_village")[0]
	s["found"] = true
	return s


func _raid() -> void:
	city._hud.show_raid(city.sim)


func _report() -> void:
	city._hud.show_report({"id": "scouts", "won": true, "dead": 3, "survivors": 13, "goods": {}, "burned": "", "chief_fell": false})


func _menu() -> void:
	city._hud.show_menu()


func _settings() -> void:
	city._hud.show_settings()


func _shot(name: String) -> void:
	for i in 5:
		await process_frame
	await create_timer(0.5).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join(name + ".png"))
	print("shot ", name)
