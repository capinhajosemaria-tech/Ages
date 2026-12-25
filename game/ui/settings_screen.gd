class_name SettingsScreen
extends PanelContainer
## Settings, over the main menu, a battle or the village: sound, camera, picture, and the list of controls.
## Every change works at once and is kept (GameSettings).

signal closed

const QUALITIES := [["low", "Low", "Softer and lighter, for a slow PC"],
	["medium", "Medium", "Nearly the full look, for most PCs"],
	["high", "High", "The full look, for a good card"]]

var _quality_buttons: Dictionary = {}
var _quality_help: Label
var _title: Label
var _choices: HBoxContainer
var _controls: ControlsScreen
var _keys: Button


func _ready() -> void:
	theme = HudTheme.make()
	add_theme_stylebox_override("panel", HudArt.sheet(10))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 16)
	add_child(box)
	_title = HudArt.title(Label.new(), 38)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_title)
	box.add_child(HudTheme.rule(0, HudArt.INK_RED))
	_choices = HBoxContainer.new()
	_choices.add_theme_constant_override("separation", 60)
	box.add_child(_choices)
	_left(_column("Sound and play"))
	_right(_column("Picture"))
	_controls = ControlsScreen.new()
	box.add_child(_controls)
	var below := HBoxContainer.new()
	below.alignment = BoxContainer.ALIGNMENT_CENTER
	below.add_theme_constant_override("separation", 16)
	box.add_child(below)
	_keys = Button.new()
	_keys.focus_mode = Control.FOCUS_NONE
	_keys.custom_minimum_size = Vector2(240, 56)
	_keys.add_theme_font_size_override("font_size", 21)
	_keys.pressed.connect(func() -> void: _show_controls(not _controls.visible))
	below.add_child(_keys)
	var close := HudTheme.primary(Button.new(), 22)
	close.text = "Back"
	close.focus_mode = Control.FOCUS_NONE
	close.custom_minimum_size = Vector2(240, 56)
	close.pressed.connect(func() -> void: closed.emit())
	below.add_child(close)
	_show_controls(false)


func _show_controls(on: bool) -> void:
	## The sheet keeps its size, so the buttons stay where the mouse is.
	if on:
		custom_minimum_size = size
	_controls.visible = on
	_choices.visible = not on
	_title.text = "Controls" if on else "Settings"
	_keys.text = "Settings" if on else "Controls"


func _column(name: String) -> VBoxContainer:
	var col := VBoxContainer.new()
	col.custom_minimum_size.x = 560
	col.add_theme_constant_override("separation", 15)
	_choices.add_child(col)
	var t := HudArt.title(Label.new(), 22)
	t.text = name
	col.add_child(t)
	return col


func _left(col: VBoxContainer) -> void:
	_row(col, "Music volume", "", _slider(0.0, 100.0, 5.0, GameSettings.music_volume * 100.0,
		func(v: float) -> void: GameSettings.music_volume = v / 100.0))
	_row(col, "Sound effects volume", "Blows, arrows, fire, rain and clicks", _slider(0.0, 100.0, 5.0, GameSettings.sfx_volume * 100.0,
		_set_effects))
	_row(col, "Music", "[N] does the same anywhere", _switch(func() -> bool: return not GameSettings.music_muted,
		func(on: bool) -> void: GameSettings.music_muted = not on))
	_row(col, "Camera speed", "Moving and turning it", _slider(50.0, 200.0, 10.0, GameSettings.camera_speed * 100.0,
		func(v: float) -> void: GameSettings.camera_speed = v / 100.0))
	_row(col, "Move at the window's edge", "In the village, with the mouse",
		_switch(func() -> bool: return GameSettings.edge_scroll, func(on: bool) -> void: GameSettings.edge_scroll = on))
	_row(col, "The Shaman's advice", "In the first battle and a new village",
		_switch(func() -> bool: return GameSettings.tips, func(on: bool) -> void: GameSettings.tips = on))
	_row(col, "Menu animations", "Off: every screen simply appears",
		_switch(func() -> bool: return GameSettings.motion, func(on: bool) -> void: GameSettings.motion = on))


func _right(col: VBoxContainer) -> void:
	var levels := _choice(col, "Graphics", " ", QUALITIES.map(func(q: Array) -> String: return q[1]))
	_quality_help = levels[0]
	for i in QUALITIES.size():
		var id: String = QUALITIES[i][0]
		var b: Button = levels[1][i]
		b.pressed.connect(func() -> void: set_quality(id))
		_quality_buttons[id] = b
	_show_quality()
	var sizes: Array = _choice(col, "Interface size", "Letters, buttons and panels", GameSettings.UI_SIZES.map(func(k: float) -> String: return "%d%%" % roundi(k * 100.0)))[1]
	for i in sizes.size():
		var k: float = GameSettings.UI_SIZES[i]
		var b: Button = sizes[i]
		b.set_pressed_no_signal(is_equal_approx(k, GameSettings.ui_size))
		b.pressed.connect(func() -> void:
			GameSettings.ui_size = k
			for other: Button in sizes:
				other.set_pressed_no_signal(other == b)
			_keep())
	_row(col, "Full screen", "", _switch(func() -> bool: return GameSettings.fullscreen,
		func(on: bool) -> void: GameSettings.fullscreen = on))
	_row(col, "Day and night", "Off: always afternoon",
		_switch(func() -> bool: return GameSettings.day_cycle, func(on: bool) -> void: GameSettings.day_cycle = on))
	_row(col, "Frames per second", "Shown at the top left",
		_switch(func() -> bool: return GameSettings.show_fps, func(on: bool) -> void: GameSettings.show_fps = on))


func _slider(from: float, to: float, step: float, now: float, change: Callable) -> HBoxContainer:
	var slider := HSlider.new()
	slider.min_value = from
	slider.max_value = to
	slider.step = step
	slider.value = now
	slider.focus_mode = Control.FOCUS_NONE
	slider.custom_minimum_size = Vector2(200, 30)
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var share := HudArt.ink(Label.new(), 20)
	share.custom_minimum_size.x = 62
	share.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	share.text = "%d%%" % roundi(slider.value)
	slider.value_changed.connect(func(v: float) -> void:
		change.call(v)
		share.text = "%d%%" % roundi(v)
		_keep(false))
	var both := HBoxContainer.new()
	both.add_child(slider)
	both.add_child(share)
	return both


func _choice(col: VBoxContainer, name: String, help: String, names: Array) -> Array:
	## A row of buttons of which one is down. Returns [the line of help, the buttons].
	var levels := HBoxContainer.new()
	levels.add_theme_constant_override("separation", 0)
	levels.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var out: Array[Button] = []
	for n: String in names:
		var b := Button.new()
		b.toggle_mode = true
		b.focus_mode = Control.FOCUS_NONE
		b.text = n
		b.custom_minimum_size = Vector2(82 if names.size() > 3 else 104, 46)
		levels.add_child(b)
		out.append(b)
	return [_row(col, name, help, levels), out]


func set_quality(id: String) -> void:
	GameSettings.quality = id
	_show_quality()
	_keep()


func _show_quality() -> void:
	for q: Array in QUALITIES:
		(_quality_buttons[q[0]] as Button).set_pressed_no_signal(q[0] == GameSettings.quality)
		if q[0] == GameSettings.quality:
			_quality_help.text = q[2]


func _row(box: Control, name: String, help: String, control: Control) -> Label:
	## Returns the line of help under the name (null without one).
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	box.add_child(row)
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.add_theme_constant_override("separation", 0)
	row.add_child(words)
	var l := HudArt.ink(Label.new(), 22)
	l.text = name
	words.add_child(l)
	var h: Label = null
	if help != "":
		h = HudArt.ink(Label.new(), 18, HudArt.INK_SOFT)
		h.text = help
		words.add_child(h)
	row.add_child(control)
	return h


func _switch(now: Callable, change: Callable) -> SwitchButton:
	var b := SwitchButton.new()
	b.set_pressed_no_signal(now.call())
	b.toggled.connect(func(on: bool) -> void:
		change.call(on)
		_keep())
	return b


func _set_effects(percent: float) -> void:
	## Heard at once: a shield takes a blow at the new volume.
	GameSettings.sfx_volume = percent / 100.0
	var sfx := get_node_or_null("/root/Sfx") as SfxPlayer
	if sfx != null:
		sfx.apply_volume()
		sfx.play("block")


func _keep(picture := true) -> void:
	GameSettings.save()
	if picture:
		GameSettings.apply_graphics(get_tree().root)
	var music := get_node_or_null("/root/Music") as MusicPlayer
	if music != null:
		music.apply_volume()
