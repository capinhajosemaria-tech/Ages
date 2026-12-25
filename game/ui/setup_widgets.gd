class_name SetupWidgets
extends RefCounted
## Pieces of the battle setup screen: rows of choices and the army table's fields.


static func choice_row(title: String, items: Array, store: Dictionary, on_pick: Callable) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 6)
	row.add_child(row_title(title))
	for it: Array in items:
		var b := Button.new()
		b.toggle_mode = true
		b.focus_mode = Control.FOCUS_NONE
		b.text = it[1]
		b.custom_minimum_size.x = 140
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


static func row_title(text: String) -> Label:
	var l := HudArt.ink(Label.new(), 18, HudArt.INK_SOFT)
	l.text = text
	l.custom_minimum_size.x = 150
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	return l


static func choices(title: String, items: Array, store: Dictionary, on_pick: Callable) -> VBoxContainer:
	## A small heading over a row of joined buttons, one of them lit (for the dark strip at the bottom).
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 4)
	var l := HudArt.ink(Label.new(), 17, HudArt.CREAM_SOFT)
	l.text = title
	col.add_child(l)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 0)
	col.add_child(row)
	for it: Array in items:
		var b := Button.new()
		b.toggle_mode = true
		b.focus_mode = Control.FOCUS_NONE
		b.text = it[1]
		b.tooltip_text = it[2]
		b.custom_minimum_size.y = 40
		var id: String = it[0]
		b.pressed.connect(func() -> void: on_pick.call(id))
		row.add_child(b)
		store[id] = b
	return col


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
