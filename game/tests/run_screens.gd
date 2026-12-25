extends SceneTree
## Opens every screen of the game as a player would, presses what can be pressed and watches for errors
## and for things that hang over the edge of the window.
## godot --headless --path game -s res://tests/run_screens.gd -- <menus|story|battles|village> [1/2 (every second check) | text a check's name contains]
## tools/check_godot.sh runs the parts side by side. It writes saves, so it only runs with a player's folder of
## its own (XDG_DATA_HOME, as check_godot.sh does).

const SAFE := "strata-test"
## Seconds after which a check that waits for something in vain is given up.
const PATIENCE := 240.0

var _label := ""
var _since := 0


class Ears extends Logger:
	## Hears every error the engine reports, also those from inside a scene.
	var heard: Array[String] = []
	var _lock := Mutex.new()

	func _log_error(_function: String, file: String, line: int, code: String, rationale: String, _editor: bool, type: int, _back: Array[ScriptBacktrace]) -> void:
		if type == ERROR_TYPE_WARNING:
			return
		_lock.lock()
		heard.append("%s (%s:%d)" % [rationale if rationale != "" else code, file, line])
		_lock.unlock()


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if not OS.get_user_data_dir().contains(SAFE):
		print("FAIL screens: run it through tools/check_godot.sh, or it would write over real saves")
		quit(1)
		return
	var ears := Ears.new()
	OS.add_logger(ears)
	Motion.even_headless = true
	var failed := 0
	var k := -1
	var script: GDScript = load("res://tests/screens/screens_%s.gd" % args[0])
	for method: Dictionary in script.get_script_method_list():
		var name := String(method["name"])
		if not name.begins_with("test_"):
			continue
		k += 1
		if args.size() > 1:
			if args[1].contains("/"):
				if k % int(args[1].get_slice("/", 1)) != int(args[1].get_slice("/", 0)) - 1:
					continue
			elif not name.contains(args[1]):
				continue
		_label = "screens_%s.%s" % [args[0], name]
		_since = Time.get_ticks_msec()
		var case: ScreenCase = script.new()
		case.tree = self
		ears.heard.clear()
		await case.call(name)
		for e in ears.heard:
			if not case.failures.has(e):
				case.failures.append(e)
		if case.failures.is_empty():
			print("PASS ", _label)
		else:
			failed += 1
			print("FAIL ", _label, ": ", "; ".join(case.failures.slice(0, 12)))
	OS.remove_logger(ears)
	# The last scene goes before the engine does, or it is counted as a leak now and then.
	if current_scene != null:
		current_scene.queue_free()
	for i in 3:
		await process_frame
	print("TESTS OK" if failed == 0 else "TESTS FAILED: %d" % failed)
	quit(1 if failed > 0 else 0)


func _process(_delta: float) -> bool:
	if _label != "" and Time.get_ticks_msec() - _since > PATIENCE * 1000.0:
		print("FAIL ", _label, ": still not done after %d s" % int(PATIENCE))
		quit(1)
		return true
	return false
