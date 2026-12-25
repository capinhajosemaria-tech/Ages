class_name ScenarioCard
extends Button
## A battle on the Combat Simulator's list: a picture of its map with the name and your part in it. The
## picture comes closer under the mouse; the chosen card has a gold edge.

const ROLES := {"enemy": "Defend", "player": "Attack", "both": "Open battle"}
const ROLE_COLORS := {"enemy": Color(0.16, 0.31, 0.55, 0.94), "player": Color(0.62, 0.17, 0.09, 0.94), "both": Color(0.55, 0.36, 0.1, 0.94)}

var _near := 0.0
var _picture: Texture2D
var _name := ""
var _sub := ""
var _role := "enemy"


static func make(picture: Texture2D, title: String, sub: String, attacker: String, size := Vector2(350, 226)) -> ScenarioCard:
	var c := ScenarioCard.new()
	c._picture = picture
	c._name = title
	c._sub = sub
	c._role = attacker if ROLES.has(attacker) else "enemy"
	c.custom_minimum_size = size
	c.accessibility_name = title
	c.toggle_mode = true
	c.focus_mode = Control.FOCUS_NONE
	c.clip_contents = true
	c.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for st in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		c.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	return c


static func photo(id: String) -> Texture2D:
	## The picture of a scenario's map (tools/scenario_photo.gd takes them), or null.
	var path := "res://assets/ui/maps/%s.jpg" % id
	return load(path) if ResourceLoader.exists(path) else null


static func chip(role: String) -> PanelContainer:
	## "Attack", "Defend" or "Open battle" on a small coloured tag.
	var p := PanelContainer.new()
	var sb := HudTheme.dark(ROLE_COLORS.get(role, ROLE_COLORS["enemy"]), Color(1, 0.9, 0.75, 0.35), 12.0, 2.0)
	p.add_theme_stylebox_override("panel", sb)
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var l := HudArt.ink(Label.new(), 18, HudArt.CREAM)
	l.text = ROLES.get(role, "")
	p.add_child(l)
	return p


func _process(delta: float) -> void:
	var want := 1.0 if is_hovered() else 0.0
	if want == _near:
		return
	_near = want if Motion.still() else move_toward(_near, want, delta * 5.0)
	queue_redraw()


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	var e := smoothstep(0.0, 1.0, _near)
	var on := button_pressed
	draw_rect(r, Color(0.16, 0.09, 0.06))
	if _picture != null:
		# Cover the card, a little closer under the mouse.
		var t := _picture.get_size()
		var want := size / maxf(size.x / t.x, size.y / t.y) / (1.0 + 0.07 * e)
		var lit := 0.72 + 0.28 * maxf(e, 1.0 if on else 0.0)
		draw_texture_rect_region(_picture, r, Rect2((t - want) * 0.5, want), Color(lit, lit, lit))
	var dark := Color(0.07, 0.03, 0.02, 0.92)
	var from := size.y * 0.42
	draw_polygon(PackedVector2Array([Vector2(0, from), Vector2(size.x, from), size, Vector2(0, size.y)]),
		PackedColorArray([Color(dark, 0.0), Color(dark, 0.0), dark, dark]))
	var title := HudArt.title_font()
	var font := HudArt.font()
	var room := size.x - 32.0
	draw_string(title, Vector2(16, size.y - 42), _name, HORIZONTAL_ALIGNMENT_LEFT, room, 25, HudArt.GOLD.lightened(0.2) if on else HudArt.CREAM)
	draw_string(font, Vector2(16, size.y - 17), "%s  ·  %s" % [_sub, ROLES[_role]], HORIZONTAL_ALIGNMENT_LEFT, room, 18, HudArt.CREAM_SOFT)
	draw_rect(Rect2(0, size.y - 5, size.x, 5), ROLE_COLORS[_role])
	draw_rect(r.grow(-0.5), Color(0.62, 0.42, 0.26, 0.6).lerp(HudArt.GOLD, maxf(e * 0.7, 1.0 if on else 0.0)), false, 3.0 if on else 1.0)
