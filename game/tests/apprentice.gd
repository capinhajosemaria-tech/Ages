class_name Apprentice
extends RefCounted
## Plays through the window like somebody who has never seen the game: he reads the Shaman's card, clicks
## what is lit and presses the keys drawn on it. He never touches the rules, so what he can't do a player
## can't do either. For the tests of the screens and for photographs.

## A BattleScene or CityScene with a teacher.
var scene: Node
## Seconds between two things he does.
var pace := 0.6
## What he did, for the log.
var did: Array[String] = []
## Every card he has seen, in order.
var cards: Array[String] = []

var _tree: SceneTree
var _left := 1.0
var _held: Key = KEY_NONE
var _held_for := 0.0
var _waited := 0.0


static func at(where: Node) -> Apprentice:
	var a := Apprentice.new()
	a.scene = where
	a._tree = where.get_tree()
	return a


func act(dt: float) -> void:
	## Call it every frame.
	if _held != KEY_NONE:
		_held_for -= dt
		if _held_for <= 0.0:
			_hold(_held, false)
			_held = KEY_NONE
		return
	var teacher: Node = scene.get("_teacher")
	if teacher == null:
		return
	var card: AdvisorCard = teacher.get("_card")
	var guide: Guide = teacher.get("guide")
	var id := card.shows()
	if id != "" and (cards.is_empty() or cards[-1] != id):
		cards.append(id)
		_left = maxf(_left, pace * 2.0)
	_left -= dt
	# A sheet that a lit button opened: he takes what it offers first.
	if _left <= 0.0 and scene is CityScene and (scene as CityScene)._hud.sheet_open():
		for sheet: Node in (scene as CityScene)._hud.find_children("*", "PanelContainer", true, false):
			if sheet is TechSheet and not (sheet as TechSheet)._go.disabled:
				_left = pace
				_click((sheet as TechSheet)._go.get_global_rect().get_center(), "learn")
				return
	if id == "" or guide.praising() or _left > 0.0:
		return
	_left = pace
	var tasks: Array = guide.now().get("tasks", [])
	var done := guide.ticked()
	for i in tasks.size():
		if i < done.size() and done[i]:
			continue
		_do(teacher, tasks[i])
		return


func _do(teacher: Node, task: Dictionary) -> void:
	var beacon: Beacon = teacher.get("_beacon")
	var rects: Array = beacon.get("_rects")
	if beacon.visible and not rects.is_empty():
		_click((rects[0] as Rect2).get_center(), "light")
		return
	for m: GroundMark in (teacher.get("_marks") as Dictionary).values():
		var cam := scene.get_viewport().get_camera_3d()
		var spot := Vector3(m.at.x, m.ground, m.at.y)
		if not cam.is_position_behind(spot) and scene.get_viewport().get_visible_rect().grow(-20).has_point(cam.unproject_position(spot)):
			_click(cam.unproject_position(spot), "ring")
			return
	if guide_points(teacher) and _waited < 5.0:
		# Something is to be clicked, but it is not in reach yet: he waits for the light.
		_waited += pace
		return
	_waited = 0.0
	for k: String in task.get("keys", []):
		if k == "Wheel":
			for i in 8:
				_mouse(Vector2(960, 540), MOUSE_BUTTON_WHEEL_UP if i < 5 else MOUSE_BUTTON_WHEEL_DOWN)
			_note("wheel")
		elif k == "Click":
			continue
		else:
			var code := OS.find_keycode_from_string(k)
			_note("key " + k)
			_hold(code, true)
			_held = code
			_held_for = 0.7 if k in ["W", "A", "S", "D", "Q", "E"] else 0.0
		return


static func guide_points(teacher: Node) -> bool:
	var p: Dictionary = (teacher.get("guide") as Guide).pointer()
	return p.has("glow") or p.has("marks")


func _click(at: Vector2, what: String) -> void:
	_waited = 0.0
	_note("%s %s" % [what, at.round()])
	_mouse(at, MOUSE_BUTTON_LEFT)


func _note(what: String) -> void:
	did.append("%s: %s" % [cards[-1], what])


func _mouse(at: Vector2, button: MouseButton) -> void:
	for down: bool in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = button
		e.position = at
		e.global_position = at
		e.pressed = down
		_tree.root.push_input(e, true)


func _hold(code: Key, down: bool) -> void:
	# Through Input, as the camera asks it which keys are down. Without a window that goes no farther.
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.pressed = down
	Input.parse_input_event(e)
	if DisplayServer.get_name() == "headless":
		_tree.root.push_input(e)
