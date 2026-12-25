class_name CityCamera
extends BattleCamera
## The free camera of the village: the battle's, which also moves when the mouse touches the edge of
## the window, and looks lower the closer it comes (like Anno or Cities).

const EDGE := 6.0
const LOW := -24.0
const HIGH := -60.0

## False while a sheet is open over the village.
var free := true
var _going: Tween


func _init() -> void:
	min_distance = 14.0
	max_distance = 190.0
	distance = 70.0
	pan_speed = 0.8


func _process(delta: float) -> void:
	if not free:
		return
	var view := get_viewport().get_visible_rect().size
	var m := get_viewport().get_mouse_position()
	if GameSettings.edge_scroll and get_window().has_focus() and Rect2(Vector2.ZERO, view).has_point(m):
		var push := Vector2(float(m.x > view.x - EDGE) - float(m.x < EDGE), float(m.y > view.y - EDGE) - float(m.y < EDGE))
		if push != Vector2.ZERO:
			var v := push.normalized().rotated(-yaw) * pan_speed * GameSettings.camera_speed * distance * delta
			position.x = clampf(position.x + v.x, -bounds, bounds)
			position.z = clampf(position.z + v.y, -bounds, bounds)
	super(delta)


func go_to(p: Vector2) -> void:
	## Glides over to a place (news the player clicked).
	var to := Vector3(clampf(p.x, -bounds, bounds), position.y, clampf(p.y, -bounds, bounds))
	if Motion.still():
		position = to
		return
	if _going != null:
		_going.kill()
	_going = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_going.tween_property(self, "position:x", to.x, 0.6)
	_going.tween_property(self, "position:z", to.z, 0.6)


func _apply() -> void:
	pitch = deg_to_rad(lerpf(LOW, HIGH, smoothstep(min_distance, 110.0, distance)))
	super()


func ground_point(screen: Vector2, ground: Callable) -> Variant:
	## Where the mouse ray meets the land. Long strides high up, short ones near the ground.
	var o := camera.project_ray_origin(screen)
	var n := camera.project_ray_normal(screen)
	var t := 0.0
	while t < 700.0:
		var p := o + n * t
		var over := p.y - maxf(0.0, float(ground.call(Vector2(p.x, p.z))))
		if over < 0.05:
			return Vector2(p.x, p.z)
		t += maxf(0.05, over * 0.7)
	return null
