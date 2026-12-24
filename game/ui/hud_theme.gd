class_name HudTheme
extends RefCounted
## The look shared by the battle's and the village's interface: carved stone buttons with ink text,
## parchment tooltips and fields, and small ready-made pieces (HudArt has the painted parts).


static func make() -> Theme:
	## Carved stone buttons with cream outlined text; parchment tooltips with ink (HudArt).
	var t := Theme.new()
	t.default_font = HudArt.font()
	t.default_font_size = 18
	for type in ["Button", "OptionButton"]:
		t.set_stylebox("normal", type, HudArt.button("", 11, 22))
		t.set_stylebox("hover", type, HudArt.button("hover", 11, 22))
		t.set_stylebox("pressed", type, HudArt.button("pressed", 11, 22))
		t.set_stylebox("hover_pressed", type, HudArt.button("pressed", 11, 22))
		t.set_stylebox("disabled", type, HudArt.button("disabled", 11, 22))
		t.set_stylebox("focus", type, StyleBoxEmpty.new())
		for c in ["font_color", "font_focus_color"]:
			t.set_color(c, type, HudArt.INK)
		for c in ["font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
			t.set_color(c, type, HudArt.INK_RED)
		t.set_color("font_disabled_color", type, Color(0.4, 0.36, 0.33))
		t.set_constant("outline_size", type, 0)
	t.set_constant("modulate_arrow", "OptionButton", 1)
	for part in ["up", "down"]:
		t.set_color(part + "_icon_modulate", "SpinBox", HudArt.INK_SOFT)
		t.set_color(part + "_hover_icon_modulate", "SpinBox", HudArt.INK_RED)
		t.set_color(part + "_pressed_icon_modulate", "SpinBox", HudArt.INK_RED)
	var edit := StyleBoxFlat.new()
	edit.bg_color = Color(0.98, 0.93, 0.82)
	edit.border_color = Color(0.45, 0.28, 0.17)
	edit.set_border_width_all(2)
	edit.set_corner_radius_all(4)
	edit.set_content_margin_all(5)
	t.set_stylebox("normal", "LineEdit", edit)
	t.set_stylebox("focus", "LineEdit", edit)
	t.set_color("font_color", "LineEdit", HudArt.INK)
	t.set_color("font_placeholder_color", "LineEdit", Color(0.45, 0.35, 0.28))
	t.set_color("caret_color", "LineEdit", HudArt.INK)
	var rail := StyleBoxFlat.new()
	rail.bg_color = Color(0.24, 0.15, 0.09, 0.9)
	rail.set_corner_radius_all(5)
	rail.content_margin_top = 5
	rail.content_margin_bottom = 5
	var filled := rail.duplicate()
	filled.bg_color = Color(0.8, 0.52, 0.22)
	t.set_stylebox("slider", "HSlider", rail)
	t.set_stylebox("grabber_area", "HSlider", filled)
	t.set_stylebox("grabber_area_highlight", "HSlider", filled)
	t.set_icon("grabber", "HSlider", HudArt.tex("hud2/knob"))
	t.set_icon("grabber_highlight", "HSlider", HudArt.tex("hud2/knob_hover"))
	_scroll_bars(t, Color(0.45, 0.28, 0.17, 0.22), Color(0.45, 0.28, 0.17, 0.75))
	t.set_stylebox("panel", "TooltipPanel", HudArt.tooltip())
	t.set_color("font_color", "TooltipLabel", HudArt.INK)
	t.set_font_size("font_size", "TooltipLabel", 17)
	var pop := StyleBoxFlat.new()
	pop.bg_color = Color(0.96, 0.89, 0.75)
	pop.border_color = Color(0.45, 0.28, 0.17)
	pop.set_border_width_all(2)
	pop.set_content_margin_all(6)
	t.set_stylebox("panel", "PopupMenu", pop)
	t.set_color("font_color", "PopupMenu", HudArt.INK)
	t.set_color("font_hover_color", "PopupMenu", HudArt.INK_RED)
	t.set_color("font_color", "Label", HudArt.INK)
	t.set_constant("outline_size", "Label", 0)
	return t


static func night() -> Theme:
	## For screens laid over a painting: cream text and quiet dark buttons with a thin bronze edge; the
	## chosen one is lit. The one thing to press next stays a stone plaque (primary()).
	var t := make()
	for type in ["Button", "OptionButton"]:
		t.set_stylebox("normal", type, dark(Color(0.09, 0.05, 0.035, 0.72), Color(0.62, 0.42, 0.26, 0.55)))
		t.set_stylebox("hover", type, dark(Color(0.24, 0.13, 0.08, 0.88), Color(0.95, 0.68, 0.38, 0.9)))
		t.set_stylebox("pressed", type, dark(Color(0.5, 0.24, 0.1, 0.92), Color(1.0, 0.76, 0.4)))
		t.set_stylebox("hover_pressed", type, dark(Color(0.56, 0.28, 0.12, 0.95), Color(1.0, 0.82, 0.5)))
		t.set_stylebox("disabled", type, dark(Color(0.09, 0.05, 0.035, 0.45), Color(0.5, 0.4, 0.32, 0.25)))
		t.set_color("font_color", type, HudArt.CREAM_SOFT)
		for c in ["font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
			t.set_color(c, type, HudArt.CREAM)
		t.set_color("font_disabled_color", type, Color(0.87, 0.77, 0.65, 0.4))
	t.set_color("font_color", "Label", HudArt.CREAM)
	_scroll_bars(t, Color(0.0, 0.0, 0.0, 0.3), Color(0.8, 0.55, 0.32, 0.8))
	return t


static func dark(fill: Color, edge: Color, pad_x := 18.0, pad_y := 9.0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fill
	s.border_color = edge
	s.set_border_width_all(1)
	s.set_corner_radius_all(3)
	s.content_margin_left = pad_x
	s.content_margin_right = pad_x
	s.content_margin_top = pad_y
	s.content_margin_bottom = pad_y
	return s


static func primary(b: Button, size := 24) -> Button:
	## The button a screen is there for: the stone plaque, with its name in Cinzel.
	for st: Array in [["normal", ""], ["hover", "hover"], ["pressed", "pressed"], ["hover_pressed", "pressed"], ["disabled", "disabled"]]:
		b.add_theme_stylebox_override(String(st[0]), HudArt.button(String(st[1]), 12, 26))
	b.add_theme_font_override("font", HudArt.title_font())
	b.add_theme_font_size_override("font_size", size)
	b.add_theme_color_override("font_color", HudArt.INK_RED)
	for c in ["font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(c, HudArt.INK_RED)
	return b


static func rule(width := 0.0, col := Color(0.95, 0.68, 0.38)) -> TextureRect:
	## A thin line that fades out at both ends, under titles.
	var g := Gradient.new()
	g.set_color(0, Color(col, 0.0))
	g.set_color(1, Color(col, 0.0))
	g.add_point(0.5, col)
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.width = 256
	tex.height = 2
	var r := TextureRect.new()
	r.texture = tex
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_SCALE
	r.custom_minimum_size = Vector2(width, 2)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


static func shade(from: Color, to: Color, across := false) -> TextureRect:
	## A soft shadow over a painting, so what lies on it reads: from one edge to the other.
	var g := Gradient.new()
	g.set_color(0, from)
	g.set_color(1, to)
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill_to = Vector2(1, 0) if across else Vector2(0, 1)
	tex.width = 128
	tex.height = 128
	var r := TextureRect.new()
	r.texture = tex
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_SCALE
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


static func _scroll_bars(t: Theme, rail_col: Color, grip_col: Color) -> void:
	var rail := StyleBoxFlat.new()
	rail.bg_color = rail_col
	rail.set_corner_radius_all(4)
	rail.set_content_margin_all(4)
	var grip := StyleBoxFlat.new()
	grip.bg_color = grip_col
	grip.set_corner_radius_all(4)
	var lit := grip.duplicate() as StyleBoxFlat
	lit.bg_color = grip_col.lightened(0.2)
	t.set_stylebox("scroll", "VScrollBar", rail)
	t.set_stylebox("grabber", "VScrollBar", grip)
	t.set_stylebox("grabber_highlight", "VScrollBar", lit)
	t.set_stylebox("grabber_pressed", "VScrollBar", lit)


static func groove(fill_name: String) -> ColorRect:
	## A dark groove with a painted fill strip inside (child 0); size the fill to show the value.
	var bg := ColorRect.new()
	bg.color = Color(0.24, 0.15, 0.09, 0.9)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fill := NinePatchRect.new()
	fill.texture = HudArt.tex(fill_name)
	fill.patch_margin_left = 6
	fill.patch_margin_right = 6
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.add_child(fill)
	return bg
