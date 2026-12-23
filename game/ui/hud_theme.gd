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
	t.set_stylebox("panel", "TooltipPanel", HudArt.tooltip())
	t.set_color("font_color", "TooltipLabel", HudArt.INK)
	t.set_font_size("font_size", "TooltipLabel", 15)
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
