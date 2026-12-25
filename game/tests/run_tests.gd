extends SceneTree
## Headless test runner: godot --headless --path game -s res://tests/run_tests.gd
## Runs every test_* method in tests/test_*.gd, then opens the main scene (the battle) for a few frames.
## Prints PASS / FAIL lines and exits with code 1 if anything failed.
## After "--": shard=1/4 runs every fourth test (check_godot.sh runs the parts side by side; the
## scene checks go with part 1), only=text runs the tests whose name contains the text.

const SMOKE_FRAMES := 30

var _failed := 0
var _shard := 0
var _shards := 1
var _only := ""
var _frames := 0
var _menu: Node
var _main: Node
var _city: Node


func _initialize() -> void:
	print("== Ages tests ==")
	for a in OS.get_cmdline_user_args():
		if a.begins_with("shard="):
			_shard = int(a.get_slice("=", 1).get_slice("/", 0)) - 1
			_shards = int(a.get_slice("/", 1))
		elif a.begins_with("only="):
			_only = a.get_slice("=", 1)
	var k := -1
	var files: Array[String] = []
	for f in DirAccess.get_files_at("res://tests"):
		if f.begins_with("test_") and f.ends_with(".gd") and f != "test_case.gd":
			files.append(f)
	files.sort()
	for f in files:
		var script: GDScript = load("res://tests/" + f)
		for method: Dictionary in script.get_script_method_list():
			var method_name: String = method["name"]
			if not method_name.begins_with("test_"):
				continue
			if _only != "" and not ("%s.%s" % [f.get_basename(), method_name]).contains(_only):
				continue
			# Speed is measured with nothing else running: only when asked for by name.
			if f == "test_perf.gd" and _only == "":
				continue
			k += 1
			if k % _shards != _shard:
				continue
			var case: TestCase = script.new()
			case.call(method_name)
			var label := "%s.%s" % [f.get_basename(), method_name]
			if case.failures.is_empty():
				print("PASS ", label)
			else:
				_failed += 1
				print("FAIL ", label, ": ", "; ".join(case.failures))
	if _shard != 0 or _only != "":
		return
	# The game opens on the main menu; its Combat Simulator button loads the battle scene.
	var menu: Node = (load(ProjectSettings.get_setting("application/run/main_scene")) as PackedScene).instantiate()
	root.add_child(menu)
	_menu = menu
	var packed: PackedScene = load(MainMenu.BATTLE_SCENE)
	_main = packed.instantiate()
	root.add_child(_main)
	_main.call_deferred("start_battle")
	_city = (load(MainMenu.VILLAGE_SCENE) as PackedScene).instantiate()
	root.add_child(_city)


func _process(_delta: float) -> bool:
	_frames += 1
	if _main == null:
		print("TESTS OK" if _failed == 0 else "TESTS FAILED: %d" % _failed)
		quit(1 if _failed > 0 else 0)
		return true
	if _frames == SMOKE_FRAMES:
		var sim: BattleSim = _main.get("sim")
		var ok := sim != null and sim.groups.size() == 4 and sim.time > 0.0
		ok = ok and _main.get_node_or_null("World/Scenery/Terrain") != null and _main.get_node_or_null("CameraRig/Camera") != null
		if ok:
			print("PASS main_scene: battle runs %d frames with terrain, camera and 4 groups" % SMOKE_FRAMES)
		else:
			_failed += 1
			print("FAIL main_scene: battle, terrain or camera missing (groups %d, time %.2f, terrain %s)" % [
				sim.groups.size() if sim != null else -1, sim.time if sim != null else -1.0, _main.get_node_or_null("World/Scenery/Terrain") != null])
		var btns: Dictionary = _menu.get("buttons")
		var menu_ok := MainMenu.ITEMS.all(func(i: Array) -> bool: return btns.has(i[1])) and btns.has("continue") == (CitySave.newest() != "")
		print("PASS main_menu: every button there, Continue only with a village saved" if menu_ok else "FAIL main_menu: buttons missing or wrong")
		if not menu_ok:
			_failed += 1
		var ran: CitySim = _city.get("sim")
		var city_ok := ran != null and _city.get_node_or_null("Ground/Land") != null and _city.get_node_or_null("CameraRig/Camera") != null
		# A word of welcome: the Shaman's first steps, or the sheet for who knows them.
		city_ok = city_ok and ran.buildings.size() == 1 and _city.get("_hud").call("sheet_open") != _city.get("_teacher").call("teaches")
		print("PASS village_scene: opens with land, camera and the chief's hut" if city_ok else "FAIL village_scene: something is missing")
		if not city_ok:
			_failed += 1
		print("TESTS OK" if _failed == 0 else "TESTS FAILED: %d" % _failed)
		quit(1 if _failed > 0 else 0)
	return false
