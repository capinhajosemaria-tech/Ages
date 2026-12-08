class_name RoundButton
extends Control
## A round action button in the Bad North spirit: a dark disc with a drawn icon, the shortcut
## letter on a small badge, a sweep while the ability cools down, and a tooltip.
## Icons are drawn with lines and polygons, so no image files are needed yet.

signal pressed

const GOLD := Color(0.96, 0.83, 0.48)
const IVORY := Color(0.95, 0.92, 0.84)

@export var icon := "defend"
@export var key := ""
@export var diameter := 56.0
## Accent colour of the ring: gold for orders, warm orange for abilities.
var accent := GOLD
## 0..1 of the cooldown still to run (drawn as a dark sweep).
var cooldown := 0.0
var cooldown_text := ""
## Toggled on (Shield Wall up, chosen speed) or armed (waiting for a target).
var active := false
var disabled := false
## Not yet unlocked at this rank: drawn faded with a small lock.
var locked := false
var _hover := false
var _down := false


func _init() -> void:
	focus_mode = Control.FOCUS_NONE
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


func _ready() -> void:
	custom_minimum_size = Vector2(diameter, diameter + 6)
	mouse_entered.connect(func() -> void: _hover = true; queue_redraw())
	mouse_exited.connect(func() -> void: _hover = false; _down = false; queue_redraw())


func set_state(cd: float, cd_text: String, is_active: bool, is_disabled: bool, is_locked := false) -> void:
	if cd == cooldown and cd_text == cooldown_text and is_active == active and is_disabled == disabled and is_locked == locked:
		return
	cooldown = cd
	cooldown_text = cd_text
	active = is_active
	disabled = is_disabled
	locked = is_locked
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if mb == null or mb.button_index != MOUSE_BUTTON_LEFT:
		return
	if mb.pressed:
		_down = true
		queue_redraw()
	elif _down:
		_down = false
		queue_redraw()
		if not disabled and not locked:
			pressed.emit()
	accept_event()


func _draw() -> void:
	var r := diameter * 0.5
	var c := Vector2(r, r + (2.0 if _down else 0.0))
	var faded := disabled or locked
	# Shadow, disc and rings.
	draw_circle(c + Vector2(0, 3), r, Color(0, 0, 0, 0.35))
	var base := Color(0.13, 0.12, 0.11) if not _hover or faded else Color(0.2, 0.18, 0.15)
	draw_circle(c, r, base)
	draw_circle(c, r - 4.0, base.lightened(0.06))
	var ring := accent if not faded else Color(0.45, 0.42, 0.38)
	if active:
		ring = Color(1.0, 0.95, 0.6)
		draw_circle(c, r - 4.0, Color(accent.r, accent.g, accent.b, 0.28))
	draw_arc(c, r - 1.5, 0.0, TAU, 48, ring, 3.0 if active or _hover else 2.0, true)
	# Icon.
	var col := IVORY if not faded else Color(0.55, 0.52, 0.48)
	if active:
		col = Color(1, 1, 0.85)
	draw_set_transform(c, 0.0, Vector2.ONE * (r / 28.0))
	_draw_icon(icon, col)
	draw_set_transform(Vector2.ZERO)
	# Cooldown sweep.
	if cooldown > 0.0:
		var pts := PackedVector2Array([c])
		var steps := 32
		for i in steps + 1:
			var a := -PI * 0.5 + TAU * cooldown * float(i) / steps
			pts.append(c + Vector2(cos(a), sin(a)) * (r - 3.0))
		draw_colored_polygon(pts, Color(0, 0, 0, 0.6))
		if cooldown_text != "":
			var font := get_theme_default_font()
			var sz := font.get_string_size(cooldown_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16)
			draw_string_outline(font, c + Vector2(-sz.x * 0.5, 6), cooldown_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, 4, Color(0, 0, 0, 0.8))
			draw_string(font, c + Vector2(-sz.x * 0.5, 6), cooldown_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(1, 1, 1))
	if locked:
		_draw_lock(c + Vector2(r * 0.55, -r * 0.55))
	# Shortcut badge.
	if key != "":
		var font := get_theme_default_font()
		var fs := 13 if key.length() == 1 else 10
		var sz := font.get_string_size(key, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
		var bc := c + Vector2(r * 0.68, r * 0.68)
		var half := maxf(0.0, sz.x * 0.5 - 4.0)
		bc.x -= half
		var badge := Rect2(bc - Vector2(10.5 + half, 10.5), Vector2(21 + half * 2.0, 21))
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.07, 0.06, 0.05)
		sb.border_color = ring
		sb.set_border_width_all(1)
		sb.set_corner_radius_all(11)
		draw_style_box(sb, badge)
		draw_string(font, bc + Vector2(-sz.x * 0.5, 4.5 if fs == 13 else 3.5), key, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, IVORY if not faded else Color(0.6, 0.58, 0.55))


func _draw_lock(p: Vector2) -> void:
	draw_circle(p, 9.0, Color(0.07, 0.06, 0.05))
	draw_rect(Rect2(p + Vector2(-4.5, -1), Vector2(9, 7)), Color(0.8, 0.75, 0.65))
	draw_arc(p + Vector2(0, -1.5), 3.2, PI, TAU, 10, Color(0.8, 0.75, 0.65), 1.6, true)


# --- Icons, drawn in a box from -16 to 16 -------------------------------------

func _line(a: Vector2, b: Vector2, col: Color, w := 2.6) -> void:
	draw_line(a, b, col, w, true)


func _arrow(a: Vector2, b: Vector2, col: Color, head := 6.0, w := 2.6) -> void:
	_line(a, b, col, w)
	var d := (b - a).normalized()
	var n := Vector2(-d.y, d.x)
	draw_colored_polygon(PackedVector2Array([b + d * 2.0, b - d * head + n * head * 0.7, b - d * head - n * head * 0.7]), col)


func _shield(c: Vector2, s: float, col: Color, filled := false) -> void:
	var pts := PackedVector2Array([c + Vector2(-8, -9) * s, c + Vector2(8, -9) * s, c + Vector2(8, 0) * s,
		c + Vector2(0, 10) * s, c + Vector2(-8, 0) * s])
	if filled:
		draw_colored_polygon(pts, col)
	else:
		pts.append(pts[0])
		draw_polyline(pts, col, 2.4, true)


func _draw_icon(id: String, col: Color) -> void:
	match id:
		"defend":
			_shield(Vector2(0, -1), 1.25, col)
			_line(Vector2(0, -8), Vector2(0, 8), col, 2.0)
		"retreat":
			_arrow(Vector2(10, -8), Vector2(-8, 8), col, 7.0)
			_line(Vector2(-12, 13), Vector2(12, 13), col, 2.0)
		"line":
			for i in 5:
				draw_circle(Vector2(-12 + i * 6, 2), 2.6, col)
			_line(Vector2(-14, -6), Vector2(14, -6), col, 2.0)
		"column":
			for i in 5:
				draw_circle(Vector2(2, -12 + i * 6), 2.6, col)
			_line(Vector2(-6, -14), Vector2(-6, 14), col, 2.0)
		"split":
			_arrow(Vector2(-2, 4), Vector2(-12, -8), col, 6.0)
			_arrow(Vector2(2, 4), Vector2(12, -8), col, 6.0)
			_line(Vector2(0, 4), Vector2(0, 14), col)
		"rank":
			for i in 3:
				var y := 8.0 - i * 7.0
				draw_polyline(PackedVector2Array([Vector2(-10, y + 4), Vector2(0, y - 3), Vector2(10, y + 4)]), col, 2.8, true)
		"charge":
			_arrow(Vector2(-12, 10), Vector2(10, -10), col, 7.0, 3.2)
			_line(Vector2(-14, 2), Vector2(-4, -8), col, 2.0)
			_line(Vector2(-4, 14), Vector2(6, 4), col, 2.0)
		"shield_wall":
			for i in 3:
				_shield(Vector2(-10 + i * 10, 0), 0.62, col, i == 1)
		"rally":
			_line(Vector2(-8, 14), Vector2(-8, -13), col, 2.6)
			draw_colored_polygon(PackedVector2Array([Vector2(-8, -13), Vector2(12, -8), Vector2(-8, -1)]), col)
			_line(Vector2(-14, 14), Vector2(-2, 14), col)
		"volley":
			for i in 3:
				var x := -10.0 + i * 10.0
				_arrow(Vector2(x - 4, -12), Vector2(x + 2, 6), col, 5.0, 2.0)
			_line(Vector2(-14, 13), Vector2(14, 13), col, 2.0)
		"aimed_shot":
			draw_arc(Vector2.ZERO, 10, 0, TAU, 28, col, 2.4, true)
			draw_circle(Vector2.ZERO, 2.8, col)
			for d in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
				_line(d * 7.0, d * 15.0, col, 2.4)
		"fall_back":
			_arrow(Vector2(12, 0), Vector2(-8, 0), col, 7.0, 3.0)
			for i in 3:
				_line(Vector2(6 + i * 4, -8), Vector2(6 + i * 4, 8), Color(col, 0.6), 1.6)
		"rapid_fire":
			_arrow(Vector2(-12, 4), Vector2(10, 4), col, 6.0)
			_arrow(Vector2(-12, -6), Vector2(10, -6), col, 6.0)
			draw_polyline(PackedVector2Array([Vector2(-4, 14), Vector2(0, 9), Vector2(-2, 9), Vector2(2, 4)]), col, 2.0, true)
		"hide":
			draw_arc(Vector2(0, 6), 14, PI * 1.1, PI * 1.9, 16, col, 2.4, true)
			draw_arc(Vector2(0, -10), 14, PI * 0.1, PI * 0.9, 16, col, 2.4, true)
			draw_circle(Vector2(0, -2), 4.0, col)
			_line(Vector2(-13, 11), Vector2(13, -13), col, 2.6)
		"advance":
			for i in 3:
				var y := 10.0 - i * 9.0
				draw_polyline(PackedVector2Array([Vector2(-12, y + 3), Vector2(0, y - 5), Vector2(12, y + 3)]), Color(col, 0.45 + 0.27 * i), 3.0, true)
		"flank":
			draw_rect(Rect2(-4, -12, 8, 10), Color(col, 0.5))
			draw_polyline(PackedVector2Array([Vector2(-12, 12), Vector2(-12, -2), Vector2(-6, -14), Vector2(8, -14), Vector2(12, -6)]), col, 2.6, true)
			draw_colored_polygon(PackedVector2Array([Vector2(12, -1), Vector2(7, -8), Vector2(16, -8)]), col)
		"fury":
			draw_colored_polygon(PackedVector2Array([Vector2(0, -15), Vector2(5, -4), Vector2(11, -9), Vector2(9, 5),
				Vector2(4, 13), Vector2(-4, 13), Vector2(-9, 5), Vector2(-11, -9), Vector2(-5, -4)]), Color(col, 0.35))
			_line(Vector2(-8, 10), Vector2(8, -8), col, 3.0)
			draw_colored_polygon(PackedVector2Array([Vector2(4, -12), Vector2(12, -4), Vector2(10, -12)]), col)
		"pause":
			draw_rect(Rect2(-9, -11, 6, 22), col)
			draw_rect(Rect2(3, -11, 6, 22), col)
		"play", "normal":
			draw_colored_polygon(PackedVector2Array([Vector2(-7, -12), Vector2(12, 0), Vector2(-7, 12)]), col)
		"slow":
			draw_colored_polygon(PackedVector2Array([Vector2(-11, -10), Vector2(4, 0), Vector2(-11, 10)]), Color(col, 0.55))
			draw_arc(Vector2(6, 2), 8, PI * 1.5, PI * 3.4, 16, col, 2.2, true)
			_line(Vector2(6, 2), Vector2(6, -4), col, 2.0)
		"stats":
			for i in 3:
				var h := 8.0 + i * 6.0
				draw_rect(Rect2(-12 + i * 9, 12 - h, 6, h), col)
		"armies":
			for i in 3:
				var x := -10.0 + i * 10.0
				draw_circle(Vector2(x, -5), 3.6, col)
				draw_colored_polygon(PackedVector2Array([Vector2(x - 5, 11), Vector2(x - 4, 1), Vector2(x + 4, 1), Vector2(x + 5, 11)]), col)
		_:
			draw_circle(Vector2.ZERO, 6, col)
