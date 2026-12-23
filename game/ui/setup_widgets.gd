class_name SetupWidgets
extends RefCounted
## Pieces of the battle setup screen: rows of choices, scenario cards and the army table's fields.


static func choice_row(title: String, items: Array, store: Dictionary, on_pick: Callable) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 6)
	var l := Label.new()
	l.text = title
	l.custom_minimum_size.x = 130 if title.length() > 9 else 70
	l.add_theme_font_size_override("font_size", 13)
	l.add_theme_color_override("font_color", HudArt.INK_SOFT)
	row.add_child(l)
	for it: Array in items:
		var b := Button.new()
		b.toggle_mode = true
		b.focus_mode = Control.FOCUS_NONE
		b.text = it[1]
		b.custom_minimum_size.x = 118
		var ic := HudArt.tex("hud2/icons/ai_" + String(it[0]))
		if ic != null:
			b.icon = ic
		if it.size() > 2:
			b.tooltip_text = it[2]
		b.add_theme_color_override("font_pressed_color", HudArt.INK_RED)
		var id: String = it[0]
		b.pressed.connect(func() -> void: on_pick.call(id))
		row.add_child(b)
		store[id] = b
	return row


static func scenario_card(b: Button, thumb: Texture2D, title: String, sub: String) -> void:
	## A painted scenario card (kit 2): the picture in the frame's window, the name on its parchment.
	const W := 272.0
	const H := 170.0
	b.custom_minimum_size = Vector2(W, H)
	for st: Array in [["normal", "card"], ["hover", "card_hover"], ["pressed", "card_sel"], ["hover_pressed", "card_sel"]]:
		var sb := StyleBoxTexture.new()
		sb.texture = HudArt.tex("hud2/scenarios/" + String(st[1]))
		b.add_theme_stylebox_override(String(st[0]), sb)
	var pic := HudArt.icon_rect(thumb, 10)
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	pic.position = Vector2(W * 39.0 / 320.0, H * 40.0 / 200.0)
	pic.size = Vector2(W * 113.0 / 320.0, H * 121.0 / 200.0)
	b.add_child(pic)
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	# The parchment right of the picture runs from x 172 to 290 of 320 (frame after that).
	box.position = Vector2(W * 174.0 / 320.0, H * 0.16)
	box.size = Vector2(W * 112.0 / 320.0, H * 0.68)
	b.add_child(box)
	var t := HudArt.ink(Label.new(), 16, HudArt.INK_RED)
	t.text = title
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	t.custom_minimum_size.x = W * 112.0 / 320.0
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(t)
	var l := HudArt.ink(Label.new(), 13, HudArt.INK_SOFT)
	l.text = sub
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = W * 112.0 / 320.0
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(l)


static func flat_pick(o: OptionButton, field: StyleBoxFlat) -> void:
	## Drop-downs in the army table are plain parchment fields like the number boxes: a stone plaque
	## per row made the table too tall, and its frame ran into the arrow.
	var f := field.duplicate() as StyleBoxFlat
	f.content_margin_top = 4
	f.content_margin_bottom = 4
	f.content_margin_right = 26
	var h := f.duplicate() as StyleBoxFlat
	h.bg_color = Color(1.0, 0.97, 0.88)
	for st in ["normal", "pressed", "focus", "disabled"]:
		o.add_theme_stylebox_override(st, f)
	o.add_theme_stylebox_override("hover", h)
	o.add_theme_stylebox_override("hover_pressed", h)
	o.add_theme_color_override("font_color", HudArt.INK)
	o.add_theme_color_override("font_hover_color", HudArt.INK_RED)
	o.add_theme_color_override("font_pressed_color", HudArt.INK)
	o.custom_minimum_size.x = 104


static func spin(lo: int, hi: int) -> SpinBox:
	var s := SpinBox.new()
	s.min_value = lo
	s.max_value = hi
	s.step = 1
	s.custom_minimum_size.x = 84
	s.get_line_edit().focus_mode = Control.FOCUS_CLICK
	return s
