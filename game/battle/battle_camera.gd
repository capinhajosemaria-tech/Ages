class_name BattleCamera
extends Node3D
## Rotating battle camera. WASD/arrows pan, Q/E or middle mouse rotate, wheel zooms.
## Uses real time, so it still moves while the battle is paused.

const FOV := 50.0

@export var pan_speed := 0.9
@export var rotate_speed := 1.6
@export var min_distance := 10.0
@export var max_distance := 90.0

var yaw := 0.0
var pitch := deg_to_rad(-52.0)
var distance := 48.0
var bounds := 40.0
var camera: Camera3D
## Height of the ground at a point (Vector2 -> float); the camera rides over hills and never dips under.
var height_at := Callable()
var _rotating := false
var _glide: Tween
var _going: Tween
## Where the opening sweep ends; empty when there is none.
var _sweep_to: Dictionary = {}
## The view the battle opened with.
var _opening: Dictionary = {}


func _ready() -> void:
	camera = get_node_or_null("Camera") as Camera3D
	if camera == null:
		camera = Camera3D.new()
		camera.name = "Camera"
		add_child(camera)
	camera.current = true
	camera.fov = FOV
	_apply()


func _process(delta: float) -> void:
	var real := delta
	# Typing a name (saving a battle) must not move the camera.
	if get_viewport().gui_get_focus_owner() is LineEdit:
		_apply()
		return
	var move := Vector2.ZERO
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		move.y -= 1
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		move.y += 1
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		move.x -= 1
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		move.x += 1
	if move != Vector2.ZERO:
		# The player's own hand on the camera comes first.
		end_sweep()
		stop_glide()
		var v := move.normalized().rotated(-yaw) * pan_speed * GameSettings.camera_speed * distance * real
		position.x = clampf(position.x + v.x, -bounds, bounds)
		position.z = clampf(position.z + v.y, -bounds, bounds)
	if Input.is_key_pressed(KEY_Q):
		yaw -= rotate_speed * GameSettings.camera_speed * real
	if Input.is_key_pressed(KEY_E):
		yaw += rotate_speed * GameSettings.camera_speed * real
	_apply()


func _unhandled_input(event: InputEvent) -> void:
	if (event is InputEventKey or event is InputEventMouseButton) and event.is_pressed():
		end_sweep()
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_MIDDLE]:
			stop_glide()
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			distance = maxf(min_distance, distance * 0.9)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			distance = minf(max_distance, distance * 1.1)
		elif mb.button_index == MOUSE_BUTTON_MIDDLE:
			_rotating = mb.pressed
	elif event is InputEventMouseMotion and _rotating:
		var mm := event as InputEventMouseMotion
		yaw += mm.relative.x * 0.006
		pitch = clampf(pitch - mm.relative.y * 0.004, deg_to_rad(-85.0), deg_to_rad(-20.0))


func _apply() -> void:
	rotation = Vector3(0, yaw, 0)
	if camera != null:
		var back := Vector3(0, 0, 1).rotated(Vector3.RIGHT, pitch)
		camera.position = back * distance
		if height_at.is_valid():
			position.y = lerpf(position.y, float(height_at.call(Vector2(position.x, position.z))), 0.12)
			var at := position + camera.position.rotated(Vector3.UP, yaw)
			camera.position.y += maxf(0.0, float(height_at.call(Vector2(at.x, at.z))) + 2.0 - at.y)
		camera.rotation = Vector3(pitch, 0, 0)


func frame(centre: Vector2, toward: Vector2, points: Array[Vector2]) -> void:
	## Low behind the points, looking over them toward a spot, far enough back to see them all.
	var ahead := (toward - centre).normalized() if toward.distance_to(centre) > 1.0 else Vector2(0, -1)
	var right := ahead.orthogonal()
	var wide := 8.0
	var deep := 0.0
	for p in points:
		wide = maxf(wide, absf((p - centre).dot(right)))
		deep = maxf(deep, -(p - centre).dot(ahead))
	yaw = atan2(-ahead.x, -ahead.y)
	pitch = deg_to_rad(-28.0)
	# The picture is widest at 16:9; the group cards take its left edge, so leave a margin.
	distance = clampf(wide * 1.45 / tan(deg_to_rad(FOV * 0.5) * 1.6) + deep + 8.0, 26.0, max_distance)
	var spot := centre + ahead * distance * 0.15
	position = Vector3(spot.x, float(height_at.call(spot)) if height_at.is_valid() else 0.0, spot.y)
	_opening = {"position": position, "distance": distance, "pitch": pitch, "yaw": yaw}
	_apply()


func glide_in() -> void:
	## The opening of a battle: the camera comes down to its place behind the army. Any key or the wheel
	## simply carries on from there.
	if Motion.still():
		return
	var goal := distance
	var tilt := pitch
	distance = goal * 1.35
	pitch = tilt - deg_to_rad(9.0)
	var t := create_tween().set_parallel().set_ignore_time_scale(true)
	_glide = t
	t.tween_property(self, "distance", goal, 1.8).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	t.tween_property(self, "pitch", tilt, 1.8).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func sweep(from: Vector2, near: float, aside: float, time: float) -> void:
	## A longer opening: from a spot the player should see first, low and close, round and over to the place
	## behind the army. Any key or click cuts to the end of it.
	if Motion.still():
		return
	_sweep_to = _opening.duplicate()
	position = Vector3(from.x, float(height_at.call(from)) if height_at.is_valid() else 0.0, from.y)
	distance = near
	pitch = deg_to_rad(-14.0)
	yaw += aside
	var t := create_tween().set_parallel().set_ignore_time_scale(true)
	_glide = t
	t.finished.connect(func() -> void: _sweep_to = {})
	for what: String in _sweep_to:
		t.tween_property(self, what, _sweep_to[what], time).set_delay(1.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func end_sweep() -> void:
	if _sweep_to.is_empty():
		return
	stop_glide()
	for what: String in _sweep_to:
		set(what, _sweep_to[what])
	_sweep_to = {}


func go_back() -> void:
	## Glides back to the view the battle opened with.
	if _opening.is_empty():
		return
	stop_glide()
	yaw = wrapf(yaw, float(_opening["yaw"]) - PI, float(_opening["yaw"]) + PI)
	if Motion.still():
		for what: String in _opening:
			set(what, _opening[what])
		return
	_going = create_tween().set_parallel().set_ignore_time_scale(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	for what: String in _opening:
		_going.tween_property(self, what, _opening[what], 1.0)


func hand_on() -> bool:
	## The player is moving the view at this moment.
	return _rotating or [KEY_W, KEY_A, KEY_S, KEY_D, KEY_Q, KEY_E, KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT].any(Input.is_key_pressed)


func gliding() -> bool:
	return _glide != null and _glide.is_valid() and _glide.is_running()


func led() -> bool:
	## The view moves by itself: the opening, or on its way to a place.
	return gliding() or (_going != null and _going.is_valid() and _going.is_running())


func stop_glide() -> void:
	for t: Tween in [_glide, _going]:
		if t != null:
			t.kill()
	_glide = null
	_going = null


func go_to(p: Vector2) -> void:
	## Glides over to a place (news the player clicked, a group picked twice).
	var to := Vector3(clampf(p.x, -bounds, bounds), position.y, clampf(p.y, -bounds, bounds))
	if Motion.still():
		position = to
		return
	stop_glide()
	_going = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_going.tween_property(self, "position:x", to.x, 0.6)
	_going.tween_property(self, "position:z", to.z, 0.6)


func ground_point(screen: Vector2, height_at: Callable) -> Variant:
	## Where the mouse ray meets the terrain, as Vector2(x, z), or null.
	var o := camera.project_ray_origin(screen)
	var n := camera.project_ray_normal(screen)
	var prev := 0.0
	var t := 0.0
	while t < 400.0:
		var p := o + n * t
		if p.y <= float(height_at.call(Vector2(p.x, p.z))):
			var lo := prev
			var hi := t
			for i in 8:
				var mid := (lo + hi) * 0.5
				var q := o + n * mid
				if q.y <= float(height_at.call(Vector2(q.x, q.z))):
					hi = mid
				else:
					lo = mid
			var hit := o + n * hi
			return Vector2(hit.x, hit.z)
		prev = t
		t += 0.5
	return null
