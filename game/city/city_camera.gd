class_name CityCamera
extends BattleCamera
## The free camera of the village: the battle's, which also moves when the mouse touches the edge of
## the window, and looks lower the closer it comes (like Anno or Cities).

const EDGE := 6.0
const LOW := -24.0
const HIGH := -60.0

## False while a sheet is open over the village.
var free := true
var _pushed := false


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
	_pushed = false
	if GameSettings.edge_scroll and get_window().has_focus() and Rect2(Vector2.ZERO, view).has_point(m):
		var push := Vector2(float(m.x > view.x - EDGE) - float(m.x < EDGE), float(m.y > view.y - EDGE) - float(m.y < EDGE))
		if push != Vector2.ZERO:
			_pushed = true
			var v := push.normalized().rotated(-yaw) * pan_speed * GameSettings.camera_speed * distance * delta
			position.x = clampf(position.x + v.x, -bounds, bounds)
			position.z = clampf(position.z + v.y, -bounds, bounds)
	super(delta)


func hand_on() -> bool:
	return _pushed or super()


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
