class_name CitySheet
extends ColorRect
## A sheet over the village, which waits meanwhile: welcome, menu, the raid and what came of it.
## The first button is the stone plaque and also answers Enter.

signal closed

## A key held down as the sheet appears must not answer it.
const DEAF := 0.5

## False when it has to be answered: Esc does not wave it away.
var can_close := true

var _middle: CenterContainer
var _box: VBoxContainer
var _first := Callable()
var _born := 0


func _init() -> void:
	color = Color(0.06, 0.025, 0.02, 0.5)
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_middle = CenterContainer.new()
	_middle.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_middle)


func _ready() -> void:
	_born = Time.get_ticks_msec()
	Motion.rise(self, 0.0, Vector2.ZERO, 0.2)
	if _middle.get_child_count() > 0:
		Motion.pop(_middle.get_child(0) as Control)


static func holding(what: Control) -> CitySheet:
	## A screen of its own (the Settings) in the middle of the shade.
	var s := CitySheet.new()
	s._middle.add_child(what)
	return s


static func make(title: String, text := "", banner := "", painting := "") -> CitySheet:
	## painting: a file of assets/ui/story shown at the top.
	var s := CitySheet.new()
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", HudArt.sheet(14))
	s._middle.add_child(p)
	s._box = VBoxContainer.new()
	s._box.add_theme_constant_override("separation", 14)
	p.add_child(s._box)
	if banner != "":
		var b := HudArt.icon_rect(HudArt.tex(banner), 120)
		b.custom_minimum_size = Vector2(500, 165)
		s._box.add_child(b)
	if painting != "":
		var pic := TextureRect.new()
		pic.texture = load("res://assets/ui/story/%s.jpg" % painting)
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		pic.custom_minimum_size = Vector2(660, 250)
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		s._box.add_child(pic)
	var t := HudArt.title(Label.new(), 38)
	t.text = title
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	s._box.add_child(t)
	s._box.add_child(HudTheme.rule(0, HudArt.INK_RED))
	if text != "":
		s.words(text)
	return s


func words(text: String, size := 21, col := HudArt.INK) -> void:
	var l := HudArt.ink(Label.new(), size, col)
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 660
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_box.add_child(l)


func figures(list: Array) -> void:
	## Large numbers side by side: [[value, what it is, colour], ...].
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 44)
	_box.add_child(row)
	for f: Array in list:
		var col := VBoxContainer.new()
		col.custom_minimum_size.x = 120
		col.add_theme_constant_override("separation", -4)
		row.add_child(col)
		var n := HudArt.title(Label.new(), 40, f[2])
		n.text = f[0]
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(n)
		var l := HudArt.ink(Label.new(), 18, HudArt.INK_SOFT)
		l.text = f[1]
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(l)


func table(heads: Array, rows: Array) -> void:
	## Rows of [icon, name, value, ...] under their heads; a value is words, or [words, colour].
	var grid := GridContainer.new()
	grid.columns = heads.size() + 1
	grid.add_theme_constant_override("h_separation", 26)
	grid.add_theme_constant_override("v_separation", 6)
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_box.add_child(grid)
	grid.add_child(Control.new())
	for h: String in heads:
		_field(grid, h, HudArt.INK_SOFT, 18, h == heads[0])
	for r: Array in rows:
		grid.add_child(HudArt.icon_rect(HudArt.tex(r[0]), 40))
		for i in range(1, r.size()):
			_field(grid, r[i][0] if r[i] is Array else r[i], r[i][1] if r[i] is Array else HudArt.INK, 22, i == 1)


func _field(grid: Control, text: String, col: Color, size: int, first: bool) -> void:
	var l := HudArt.ink(Label.new(), size, col)
	l.text = text
	l.custom_minimum_size.x = 84
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if first else HORIZONTAL_ALIGNMENT_RIGHT
	grid.add_child(l)


func line(pic: Texture2D, text: String, act := "", tip := "", what := Callable()) -> void:
	## A picture, words, and perhaps something to do about it.
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	row.custom_minimum_size.x = 560
	row.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_box.add_child(row)
	row.add_child(HudArt.icon_rect(pic, 40))
	var l := HudArt.ink(Label.new(), 22)
	l.text = text
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	if act != "":
		var b := Button.new()
		b.text = act
		b.tooltip_text = tip
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(190, 44)
		b.pressed.connect(func() -> void:
			closed.emit()
			what.call())
		row.add_child(b)


func button(text: String, tip: String, what: Callable) -> void:
	## Each closes the sheet, then does its own. The first is the one the sheet is there for.
	var b := Button.new()
	var press := func() -> void:
		closed.emit()
		what.call()
	if not _first.is_valid():
		_first = press
		HudTheme.primary(b, 24)
		b.custom_minimum_size = Vector2(360, 62)
		tip = "[Enter]" if tip == "" else tip + "  [Enter]"
	else:
		b.add_theme_font_size_override("font_size", 21)
		b.custom_minimum_size = Vector2(360, 50)
	b.text = text
	b.tooltip_text = tip
	b.focus_mode = Control.FOCUS_NONE
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b.pressed.connect(press)
	_box.add_child(b)


func accept() -> void:
	if _first.is_valid() and Time.get_ticks_msec() - _born > DEAF * 1000.0:
		_first.call()
