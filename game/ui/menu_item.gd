class_name MenuItem
extends Button
## One line of the main menu: its name in carved letters over the painting. Under the mouse (or picked
## with the arrow keys) it turns gold, moves in a little and gets a bronze mark. Not ready yet: dimmed, and it says so.

const HEIGHT := 62.0
const TEXT_X := 30.0
const SIZE := 34

var can_use := true
## 0..1, how lit it is.
var _lit := 0.0


static func make(words: String, ready: bool) -> MenuItem:
	var b := MenuItem.new()
	b.can_use = ready
	b.disabled = not ready
	b.set_meta("words", words)
	# Its own drawing answers the mouse, not the common growing (Motion.lively).
	b.set_meta("_lively", true)
	b.accessibility_name = words
	b.custom_minimum_size = Vector2(560, HEIGHT)
	b.focus_mode = Control.FOCUS_ALL if ready else Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if ready else Control.CURSOR_ARROW
	for st in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	b.mouse_entered.connect(func() -> void:
		if ready:
			b.grab_focus(true))
	return b


func _process(delta: float) -> void:
	var want := 1.0 if can_use and has_focus() else 0.0
	if want == _lit:
		return
	_lit = want if Motion.still() else move_toward(_lit, want, delta * 7.0)
	queue_redraw()


func _draw() -> void:
	var font := HudArt.title_font()
	var words := String(get_meta("words"))
	var e := 1.0 - pow(1.0 - _lit, 3.0)
	var down := 2.0 if is_pressed() else 0.0
	var mid := size.y * 0.5 + down
	if e > 0.0:
		# A brush of shadow behind the lit line, fading to the right.
		var w := size.x * (0.6 + 0.4 * e)
		var a := Color(0.12, 0.045, 0.02, 0.62 * e)
		draw_polygon(PackedVector2Array([Vector2(0, down + 4), Vector2(w, down + 4), Vector2(w, size.y - 4 + down), Vector2(0, size.y - 4 + down)]),
			PackedColorArray([a, Color(a, 0.0), Color(a, 0.0), a]))
		draw_rect(Rect2(0, down + 4, 4, size.y - 8), Color(HudArt.GOLD, e))
	var x := TEXT_X + 16.0 * e
	var y := mid + font.get_ascent(SIZE) * 0.5 - font.get_descent(SIZE) * 0.5
	var col := HudArt.CREAM.lerp(HudArt.GOLD.lightened(0.25), e)
	if not can_use:
		col = Color(HudArt.CREAM_SOFT, 0.55)
	draw_string_outline(font, Vector2(x + 2, y + 3), words, HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE, 6, Color(0.1, 0.03, 0.02, 0.35))
	draw_string_outline(font, Vector2(x, y), words, HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE, 7, Color(0.13, 0.05, 0.03, 0.85 if can_use else 0.5))
	draw_string(font, Vector2(x, y), words, HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE, col)
	if not can_use:
		var at := x + font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE).x + 20.0
		var small := HudArt.font()
		draw_string_outline(small, Vector2(at, y - 3), "Coming soon", HORIZONTAL_ALIGNMENT_LEFT, -1, 19, 5, Color(0.13, 0.05, 0.03, 0.6))
		draw_string(small, Vector2(at, y - 3), "Coming soon", HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Color(HudArt.GOLD, 0.8))
