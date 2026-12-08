extends SceneTree
## Headless test runner: godot --headless --path game -s res://tests/run_tests.gd
## Runs every test_* method in tests/test_*.gd, then opens the main scene (the battle) for a few frames.
## Prints PASS / FAIL lines and exits with code 1 if anything failed.

const SMOKE_FRAMES := 30

var _failed := 0
var _frames := 0
var _main: Node


func _initialize() -> void:
	print("== Ages tests ==")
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
			var case: TestCase = script.new()
			case.call(method_name)
			var label := "%s.%s" % [f.get_basename(), method_name]
			if case.failures.is_empty():
				print("PASS ", label)
			else:
				_failed += 1
				print("FAIL ", label, ": ", "; ".join(case.failures))
	var packed: PackedScene = load(ProjectSettings.get_setting("application/run/main_scene"))
	_main = packed.instantiate()
	root.add_child(_main)


func _process(_delta: float) -> bool:
	_frames += 1
	if _frames == SMOKE_FRAMES:
		var sim: BattleSim = _main.get("sim")
		var ok := sim != null and sim.groups.size() == 4 and sim.time > 0.0
		ok = ok and _main.get_node_or_null("World/Terrain") != null and _main.get_node_or_null("CameraRig/Camera") != null
		if ok:
			print("PASS main_scene: battle runs %d frames with terrain, camera and 4 groups" % SMOKE_FRAMES)
		else:
			_failed += 1
			print("FAIL main_scene: battle, terrain or camera missing")
		print("TESTS OK" if _failed == 0 else "TESTS FAILED: %d" % _failed)
		quit(1 if _failed > 0 else 0)
	return false
