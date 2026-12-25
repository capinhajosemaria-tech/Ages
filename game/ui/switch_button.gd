class_name SwitchButton
extends Button
## An on/off switch: a stone knob in a groove that lights up like embers when it is on.

const W := 84.0
const H := 42.0

var _at := 0.0


func _init() -> void:
	toggle_mode = true
	focus_mode = Control.FOCUS_NONE
	custom_minimum_size = Vector2(W, H)
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for st in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		add_theme_stylebox_override(st, StyleBoxEmpty.new())


func _ready() -> void:
	_at = 1.0 if button_pressed else 0.0


func _process(delta: float) -> void:
	var want := 1.0 if button_pressed else 0.0
	if _at == want:
		return
	_at = want if Motion.still() else move_toward(_at, want, delta * 6.0)
	queue_redraw()


func _pill(grow: float, col: Color) -> void:
	var s := StyleBoxFlat.new()
	s.bg_color = col
	s.set_corner_radius_all(int(H))
	draw_style_box(s, Rect2(0, 0, W, H).grow(grow))


func _draw() -> void:
	var e := smoothstep(0.0, 1.0, _at)
	_pill(0, Color(0.22, 0.12, 0.07))
	_pill(-2, Color(0.76, 0.56, 0.38))
	_pill(-5, Color(0.22, 0.12, 0.07))
	_pill(-7, Color(0.33, 0.29, 0.26).lerp(Color(0.93, 0.5, 0.14), e))
	if e > 0.0:
		for i in 4:
			draw_circle(Vector2(H * 0.62, H * 0.5), 13.0 - i * 3.0, Color(1.0, 0.8, 0.35, 0.22 * e), true, -1.0, true)
	var c := Vector2(lerpf(H * 0.5, W - H * 0.5, e), H * 0.5)
	draw_circle(c, 17.0, Color(0.22, 0.12, 0.07), true, -1.0, true)
	draw_circle(c, 15.0, Color(0.56, 0.52, 0.49), true, -1.0, true)
	draw_circle(c + Vector2(0, -0.5), 11.5, Color(0.67, 0.63, 0.59), true, -1.0, true)
