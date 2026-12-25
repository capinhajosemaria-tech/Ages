class_name Beacon
extends Control
## Shows where to look: a gold frame that slowly breathes round a button, a card or a tag, with a small
## arrow beside it. Never flashes, never takes a click, and tells by its shape too, not only by colour.

const GOLD := Color(1.0, 0.78, 0.3)
const DARK := Color(0.2, 0.09, 0.03, 0.9)
## Breaths a second.
const PACE := 0.75

var _rects: Array[Rect2] = []
var _far: Array[Vector2] = []
var _time := 0.0
var _seen := 0.0
var _frame: StyleBoxFlat
var _glow: StyleBoxFlat


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_glow = StyleBoxFlat.new()
	_glow.draw_center = false
	_glow.set_corner_radius_all(11)
	_glow.set_border_width_all(2)
	_glow.shadow_size = 16
	_frame = StyleBoxFlat.new()
	_frame.draw_center = false
	_frame.set_corner_radius_all(9)
	_frame.set_border_width_all(3)


func light(rects: Array[Rect2], far: Array[Vector2] = []) -> void:
	## rects: what to frame. far: places out of sight; an arrow at the edge points to each.
	if rects.is_empty() and far.is_empty():
		_seen = 0.0
	var changed := rects.size() != _rects.size()
	_rects = rects
	_far = far
	visible = not (rects.is_empty() and far.is_empty())
	if changed:
		_seen = 0.0


func lit() -> int:
	return _rects.size() + _far.size()


func _process(delta: float) -> void:
	if not visible:
		return
	_time += delta
	_seen = minf(1.0, _seen + delta * 4.0)
	queue_redraw()


func _draw() -> void:
	var breath := 0.5 if Motion.still() else 0.5 - 0.5 * cos(_time * TAU * PACE)
	var view := size
	for r in _rects:
		# It closes in on the thing as it appears, then stays round it.
		var out := 5.0 + 3.0 * breath + 26.0 * (1.0 - _seen) * (1.0 - _seen)
		var box := r.grow(out)
		_glow.border_color = Color(GOLD, 0.35 * _seen)
		_glow.shadow_color = Color(GOLD, (0.22 + 0.2 * breath) * _seen)
		draw_style_box(_glow, box.grow(2))
		_frame.border_color = Color(DARK, 0.55 * _seen)
		draw_style_box(_frame, box.grow(1))
		_frame.border_color = Color(GOLD.lerp(Color.WHITE, 0.35 * breath), (0.8 + 0.2 * breath) * _seen)
		draw_style_box(_frame, box)
		_arrow_at(box, view, breath)
	for p in _far:
		var c := view * 0.5
		var d := (p - c).normalized()
		var reach := minf((c.x - 60.0) / maxf(0.001, absf(d.x)), (c.y - 130.0) / maxf(0.001, absf(d.y)))
		_arrow(c + d * (reach - 10.0 * breath), d, 1.5)


func _arrow_at(box: Rect2, view: Vector2, breath: float) -> void:
	## Beside the thing, on the side with more room, pointing at it.
	var c := box.get_center()
	var off := 12.0 + 9.0 * breath
	if box.size.x > box.size.y * 1.8:
		if c.x < view.x * 0.5:
			_arrow(Vector2(box.end.x + off, c.y), Vector2.LEFT)
		else:
			_arrow(Vector2(box.position.x - off, c.y), Vector2.RIGHT)
	elif c.y > view.y * 0.3:
		_arrow(Vector2(c.x, box.position.y - off), Vector2.DOWN)
	else:
		_arrow(Vector2(c.x, box.end.y + off), Vector2.UP)


func _arrow(tip: Vector2, to: Vector2, k := 1.0) -> void:
	var side := Vector2(-to.y, to.x)
	var pts := PackedVector2Array([tip, tip - to * 20.0 * k + side * 13.0 * k, tip - to * 14.0 * k, tip - to * 20.0 * k - side * 13.0 * k])
	var ring := pts.duplicate()
	ring.append(pts[0])
	draw_colored_polygon(PackedVector2Array([pts[0], pts[1], pts[2]]), Color(GOLD, _seen))
	draw_colored_polygon(PackedVector2Array([pts[0], pts[2], pts[3]]), Color(GOLD, _seen))
	draw_polyline(ring, Color(DARK, DARK.a * _seen), 2.5, true)
