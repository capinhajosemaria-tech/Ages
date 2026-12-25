class_name Motion
extends RefCounted
## How the interface moves: sheets that rise in, lists that arrive one piece after the other, buttons
## that answer the mouse. Everything runs on offset transforms, so containers keep their layout and
## what can be clicked never moves away from the mouse.
## Nothing moves in headless runs, or when the player turns "Menu animations" off.

const QUICK := 0.12
const RISE := 0.32
const LEAVE := 0.16

## The tests of the screens let everything move, as on the player's PC (tests/run_screens.gd).
static var even_headless := false


static func still() -> bool:
	return not GameSettings.motion or (DisplayServer.get_name() == "headless" and not even_headless)


static func _new_tween(node: Control, key: String) -> Tween:
	## One tween per node and purpose: a new one takes over from where the last one was.
	var old: Tween = node.get_meta(key) if node.has_meta(key) else null
	if old != null and old.is_valid():
		old.kill()
	var t := node.create_tween().set_parallel()
	# Menus move at the same pace whatever the battle's clock does.
	t.set_ignore_time_scale(true)
	node.set_meta(key, t)
	return t


static func _ready_to_move(node: Control) -> void:
	node.offset_transform_enabled = true
	node.offset_transform_visual_only = true
	node.offset_transform_pivot_ratio = Vector2(0.5, 0.5)


static func rise(node: Control, delay := 0.0, from := Vector2(0, 22), time := RISE) -> void:
	## Fades in while it slides to its place.
	if still():
		node.modulate.a = 1.0
		return
	_ready_to_move(node)
	node.modulate.a = 0.0
	node.offset_transform_position = from
	var t := _new_tween(node, "_rise")
	t.tween_property(node, "modulate:a", 1.0, time).set_delay(delay)
	t.tween_property(node, "offset_transform_position", Vector2.ZERO, time).set_delay(delay) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


static func rise_all(nodes: Array, step := 0.05, delay := 0.0, from := Vector2(0, 22)) -> void:
	for i in nodes.size():
		rise(nodes[i] as Control, delay + step * i, from)


static func pop(node: Control, delay := 0.0) -> void:
	## A sheet arrives: a touch smaller, then full size.
	if still():
		node.modulate.a = 1.0
		return
	_ready_to_move(node)
	node.modulate.a = 0.0
	node.offset_transform_scale = Vector2(0.94, 0.94)
	node.offset_transform_position = Vector2(0, 14)
	var t := _new_tween(node, "_rise")
	t.tween_property(node, "modulate:a", 1.0, 0.18).set_delay(delay)
	for p: Array in [["offset_transform_scale", Vector2.ONE], ["offset_transform_position", Vector2.ZERO]]:
		t.tween_property(node, String(p[0]), p[1], RISE).set_delay(delay).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


static func fade(node: Control, to: float, time := 0.25) -> void:
	if still():
		node.modulate.a = to
		return
	_new_tween(node, "_rise").tween_property(node, "modulate:a", to, time)


static func present(node: Control, on: bool, from: Vector2) -> void:
	## For a panel that comes and goes: slides in when it comes.
	if on and not node.visible:
		rise(node, 0.0, from, 0.22)
	node.visible = on


static func leave(node: Control, then: Callable, shrink := true, time := LEAVE) -> void:
	## Fades out, then does the rest (hide it, free it).
	if still() or not node.is_inside_tree():
		then.call()
		return
	_ready_to_move(node)
	var t := _new_tween(node, "_rise")
	t.tween_property(node, "modulate:a", 0.0, time)
	if shrink:
		t.tween_property(node, "offset_transform_scale", Vector2(0.97, 0.97), time)
	t.chain().tween_callback(func() -> void:
		node.offset_transform_scale = Vector2.ONE
		then.call())


static func grow(node: Control, to: float, time := QUICK) -> void:
	## Hover and press: a little larger, a little smaller.
	if still():
		return
	_ready_to_move(node)
	_new_tween(node, "_grow").tween_property(node, "offset_transform_scale", Vector2(to, to), time) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


static func beat(node: Control, to := 1.14) -> void:
	## One beat, to draw the eye: an ability is ready again, a number changed.
	if still():
		return
	_ready_to_move(node)
	var t := _new_tween(node, "_grow").set_parallel(false)
	t.tween_property(node, "offset_transform_scale", Vector2(to, to), 0.1).set_ease(Tween.EASE_OUT)
	t.tween_property(node, "offset_transform_scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


static func lively(b: BaseButton) -> void:
	## Every button of the game answers the mouse (the Flow autoload calls this for each new one).
	if b.has_meta("_lively"):
		return
	b.set_meta("_lively", true)
	b.mouse_entered.connect(func() -> void:
		if not b.disabled:
			grow(b, _reach(b)))
	b.mouse_exited.connect(func() -> void: grow(b, 1.0))
	b.button_down.connect(func() -> void: grow(b, 0.97, 0.06))
	b.button_up.connect(func() -> void: grow(b, _reach(b) if b.is_hovered() else 1.0))


static func _reach(b: Control) -> float:
	## Small buttons grow more than wide ones: about 5 px each side at most.
	return 1.0 + clampf(10.0 / maxf(b.size.x, 40.0), 0.012, 0.06)


static func count(label: Label, to: int, delay := 0.0, time := 0.7) -> void:
	## A number that runs up to its value.
	if still() or to == 0:
		label.text = str(to)
		return
	label.text = "0"
	_new_tween(label, "_count").tween_method(func(v: float) -> void: label.text = str(roundi(v)), 0.0, float(to), time) \
		.set_delay(delay).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
