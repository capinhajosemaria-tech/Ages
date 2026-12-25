extends TestCase
## The interface's plain parts: pictures that must exist, names, and motion that never hides anything
## when it is switched off.


func test_every_scenario_has_its_picture() -> void:
	for sc: Dictionary in GameData.read_json("res://data/common/scenarios.json")["scenarios"]:
		check(ScenarioCard.photo(String(sc["id"])) != null, "picture of %s (tools/scenario_photo.gd)" % sc["id"])


func test_motion_switched_off_leaves_things_in_place() -> void:
	## Headless runs and "Menu animations: off" take the same way.
	check(Motion.still(), "nothing moves in a headless run")
	var c := Control.new()
	c.modulate.a = 0.0
	Motion.rise(c, 5.0)
	check_eq(c.modulate.a, 1.0, "a panel is there at once")
	c.modulate.a = 0.0
	Motion.pop(c, 5.0)
	check_eq(c.modulate.a, 1.0, "a sheet is there at once")
	var gone := [false]
	Motion.leave(c, func() -> void: gone[0] = true)
	check(gone[0], "and what follows leaving happens at once")
	var l := Label.new()
	Motion.count(l, 34, 5.0)
	check_eq(l.text, "34", "a number shows its value")
	c.free()
	l.free()


func test_every_choice_of_the_settings_is_kept() -> void:
	var path := "user://test_settings_%d.cfg" % Time.get_ticks_usec()
	var was := [GameSettings.ui_size, GameSettings.camera_speed, GameSettings.edge_scroll, GameSettings.show_fps]
	GameSettings.ui_size = 1.2
	GameSettings.camera_speed = 1.5
	GameSettings.edge_scroll = false
	GameSettings.show_fps = false
	GameSettings.save(path)
	GameSettings.ui_size = 1.0
	GameSettings.camera_speed = 1.0
	GameSettings.edge_scroll = true
	GameSettings.show_fps = true
	GameSettings.load_saved(path)
	check(is_equal_approx(GameSettings.ui_size, 1.2) and is_equal_approx(GameSettings.camera_speed, 1.5), "size and camera")
	check(not GameSettings.edge_scroll and not GameSettings.show_fps, "and the switches")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	GameSettings.ui_size = was[0]
	GameSettings.camera_speed = was[1]
	GameSettings.edge_scroll = was[2]
	GameSettings.show_fps = was[3]


func test_every_button_of_the_bars_has_its_picture() -> void:
	for id in ["road", "scout", "pull_down", "fastest", "people", "menu", "stats", "advance_all"]:
		check(HudArt.icon(id) != null, "icon " + id)


func test_a_battle_goes_by_its_scenario_name() -> void:
	## Hold the Fort is fought on the map called Siege.
	var b := BattleScene.new()
	b._options = {"scenario": "Hold the Fort"}
	check_eq(b._title_of({"name": "Siege"}), "Hold the Fort", "the scenario's name first")
	b._options = {}
	check_eq(b._title_of({"name": "Siege"}), "Siege", "then the map's")
	b.free()


func test_a_screen_never_shown_leaves_nothing_behind() -> void:
	## When one change of screen overtakes another, the first is let go without ever having been in the tree.
	## Until 0.2.5.8 the village left its rain behind.
	for path: String in ["res://ui/main_menu.tscn", "res://story/story.tscn", "res://battle/battle.tscn", "res://city/city.tscn"]:
		var before := Node.get_orphan_node_ids().size()
		(load(path) as PackedScene).instantiate().free()
		check_eq(Node.get_orphan_node_ids().size(), before, path)
