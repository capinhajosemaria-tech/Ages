class_name KeyCap
extends PanelContainer
## A key or a mouse action drawn as a small dark cap: [H], [Space], [Click].

const HEIGHT := 29.0


static func make(key: String) -> KeyCap:
	var c := KeyCap.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	c.custom_minimum_size = Vector2(HEIGHT, HEIGHT)
	var sb := StyleBoxTexture.new()
	sb.texture = HudArt.tex("hud2/badge")
	sb.set_texture_margin_all(14)
	sb.content_margin_left = 9
	sb.content_margin_right = 9
	sb.content_margin_top = 1
	sb.content_margin_bottom = 3
	c.add_theme_stylebox_override("panel", sb)
	var l := HudArt.ink(Label.new(), 17, HudArt.CREAM)
	l.text = key
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	c.add_child(l)
	return c


static func row(keys: Array) -> HBoxContainer:
	var r := HBoxContainer.new()
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.add_theme_constant_override("separation", 3)
	for k: String in keys:
		r.add_child(make(k))
	return r
