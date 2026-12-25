class_name RoundButton
extends Control
## An action button: a carved stone tile with a painted ink icon (HudArt), the shortcut letter on a
## small badge, a sweep while the ability cools down, its name underneath, and a tooltip.
## Ids without a painted icon fall back to an icon drawn with lines.

signal pressed

const GOLD := Color(0.93, 0.71, 0.52)
const IVORY := Color(0.98, 0.91, 0.82)
## The tile's frame is ~19% of its side on every edge (kit 2); nothing is drawn over it.
const FRAME := 0.19
const BADGE := 19.0
const LABEL_SIZE := 17
## Room under the tile for the key badge and the name.
const LABEL_ROW := 24.0
const PRICE_ROW := 21.0
const PRICE_ICON := 22.0
const PRICE_GAP := 7.0

@export var icon := "defend"
@export var key := ""
@export var diameter := 56.0
## Short name drawn under the tile (empty: none).
@export var label := ""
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
## What it costs, in a line of its own under the name: [[icon, words], ...], "" for no icon (red when
## there is not enough of it).
var prices: Array = []
## How much stands under the tile, for a bar that is too long: 0 name and price, 1 no name, 2 only the key.
var spare := 0
var _short := false
var _hover := false
var _down := false


func _init() -> void:
	focus_mode = Control.FOCUS_NONE
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


func _ready() -> void:
	_fit_size()
	mouse_entered.connect(func() -> void:
		_hover = true
		if not disabled and not locked:
			Motion.grow(self, 1.08)
		queue_redraw())
	mouse_exited.connect(func() -> void:
		_hover = false
		_down = false
		Motion.grow(self, 1.0)
		queue_redraw())


func set_label(text: String) -> void:
	if text == label:
		return
	label = text
	_fit_size()
	queue_redraw()


func set_price(list: Array) -> void:
	if prices == list:
		return
	prices = list
	_fit_size()
	queue_redraw()


func set_short(on: bool) -> void:
	if on != _short:
		_short = on
		queue_redraw()


func set_spare(level: int) -> void:
	if level != spare:
		spare = level
		_fit_size()
		queue_redraw()


func _fit_size() -> void:
	var w := diameter
	if label != "" and spare == 0:
		var font := HudArt.font()
		w = maxf(w, font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, LABEL_SIZE).x + (BADGE + 4.0 if key != "" else 0.0) + 2.0)
	if spare < 2:
		w = maxf(w, _price_width() + 2.0)
	custom_minimum_size = Vector2(w, diameter + (LABEL_ROW if label != "" or key != "" else 4.0) + (PRICE_ROW if not prices.is_empty() and spare < 2 else 0.0))


func _price_width() -> float:
	var w := -PRICE_GAP
	for p: Array in prices:
		w += PRICE_GAP + (PRICE_ICON if p[0] != "" else 0.0) + HudArt.font().get_string_size(p[1], HORIZONTAL_ALIGNMENT_LEFT, -1, LABEL_SIZE).x
	return maxf(0.0, w)


func set_state(cd: float, cd_text: String, is_active: bool, is_disabled: bool, is_locked := false) -> void:
	if cd == cooldown and cd_text == cooldown_text and is_active == active and is_disabled == disabled and is_locked == locked:
		return
	# A beat when an ability is ready again, and when something is switched on.
	if is_visible_in_tree() and ((cooldown > 0.0 and cd <= 0.0) or (is_active and not active)):
		Motion.beat(self)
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
	## The thin-bordered stone tile (kit 2): plain, glowing when active, bronze for abilities, grey when
	## disabled. Everything else stays inside the tile's window or below the tile, never on its frame:
	## the icon is trimmed and centred in the window, the cooldown sweeps the window, the lock sits in
	## its corner, and the shortcut key goes on a small badge beside the name underneath.
	var d := diameter
	var lift := 2.0 if _down else 0.0
	var x0 := (size.x - d) * 0.5
	var rect := Rect2(Vector2(x0, lift), Vector2(d, d))
	var win := rect.grow(-d * FRAME)
	var c := rect.get_center()
	var faded := disabled or locked
	var ability := accent != GOLD
	var name := "hud2/tile"
	if faded:
		name = "hud2/tile_disabled"
	elif active:
		name = "hud2/tile_ability_active" if ability else "hud2/tile_active"
	elif ability:
		name = "hud2/tile_ability"
	elif _down:
		name = "hud2/tile_pressed"
	elif _hover:
		name = "hud2/tile_hover"
	draw_rect(Rect2(rect.position + Vector2(2, 4), rect.size).grow(-5), Color(0, 0, 0, 0.28))
	draw_texture_rect(HudArt.tex(name), rect, false, Color(1.08, 1.04, 1.0) if _hover and not faded else Color.WHITE)
	var tex := HudArt.icon(icon)
	var tint := Color(1, 1, 1, 0.4 if faded else 1.0)
	if tex != null:
		HudArt.draw_fitted(self, tex, win.grow(-d * 0.04), tint)
	elif icon != "":
		var col := HudArt.INK if not faded else Color(0.3, 0.22, 0.16, 0.5)
		draw_set_transform(c, 0.0, Vector2.ONE * (win.size.x / 44.0))
		_draw_icon(icon, col)
		draw_set_transform(Vector2.ZERO)
	# Cooldown: a dark sweep over the window, the iron ring inside it, and the seconds left.
	if cooldown > 0.0:
		var rr := win.size.x * 0.5
		var pts := PackedVector2Array([c])
		var steps := 32
		for i in steps + 1:
			var a := -PI * 0.5 + TAU * cooldown * float(i) / steps
			pts.append(c + Vector2(cos(a), sin(a)) * rr)
		draw_colored_polygon(pts, Color(0.08, 0.05, 0.03, 0.6))
		var ring := HudArt.tex("hud2/cooldown_ring")
		draw_texture_rect(ring, win, false)
		if cooldown_text != "":
			var font := HudArt.font()
			var sz := font.get_string_size(cooldown_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 19)
			draw_string_outline(font, c + Vector2(-sz.x * 0.5, 7), cooldown_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, 5, HudArt.OUTLINE)
			draw_string(font, c + Vector2(-sz.x * 0.5, 7), cooldown_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, HudArt.CREAM)
	if locked:
		var ls := win.size.x * 0.42
		HudArt.draw_fitted(self, HudArt.tex("hud2/icons/lock"), Rect2(win.end - Vector2(ls, ls), Vector2(ls, ls)))
	# Underneath: [key] Name, centred together under the tile.
	var font := HudArt.font()
	var ty := d + lift + 3.0
	var lw := 0.0
	if label != "" and spare == 0:
		lw = font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, LABEL_SIZE).x
	var kfs := 13 if key.length() == 1 else 10
	var kw := 0.0
	if key != "":
		kw = maxf(BADGE, font.get_string_size(key, HORIZONTAL_ALIGNMENT_LEFT, -1, kfs).x + 9.0)
	var total := kw + lw + (4.0 if kw > 0.0 and lw > 0.0 else 0.0)
	var x := (size.x - total) * 0.5
	if key != "":
		var badge := Rect2(Vector2(x, ty), Vector2(kw, BADGE))
		draw_texture_rect(HudArt.tex("hud2/badge"), badge, false)
		var ks := font.get_string_size(key, HORIZONTAL_ALIGNMENT_LEFT, -1, kfs)
		draw_string(font, Vector2(badge.position.x + (kw - ks.x) * 0.5, ty + 14.0 if kfs == 13 else ty + 13.0), key, HORIZONTAL_ALIGNMENT_LEFT, -1, kfs, HudArt.CREAM if not faded else Color(0.65, 0.6, 0.55))
		x += kw + 4.0
	if label != "" and spare == 0:
		draw_string(font, Vector2(x, ty + 15.0), label, HORIZONTAL_ALIGNMENT_LEFT, -1, LABEL_SIZE, HudArt.INK if not faded else Color(0.45, 0.38, 0.32))
	if spare == 2:
		return
	var px := (size.x - _price_width()) * 0.5
	for p: Array in prices:
		if p[0] != "":
			HudArt.draw_fitted(self, HudArt.tex(p[0]), Rect2(px, ty + LABEL_ROW - 3.0, PRICE_ICON - 3.0, 20))
			px += PRICE_ICON
		draw_string(font, Vector2(px, ty + LABEL_ROW + 13.0), p[1], HORIZONTAL_ALIGNMENT_LEFT, -1, LABEL_SIZE, Color(0.72, 0.13, 0.07) if _short else HudArt.INK_SOFT)
		px += font.get_string_size(p[1], HORIZONTAL_ALIGNMENT_LEFT, -1, LABEL_SIZE).x + PRICE_GAP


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
