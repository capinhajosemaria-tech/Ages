class_name SettingsScreen
extends PanelContainer
## Settings, over the main menu, a battle or the village: music, full screen and how much is drawn.
## Every change works at once and is kept (GameSettings).

signal closed

const QUALITIES := [["low", "Low", "For a slow PC: a softer picture, simple shadows, less grass and fewer lights."],
	["medium", "Medium", "Nearly the full look, for most PCs."],
	["high", "High", "The full look, for a good graphics card."]]

var _quality_buttons: Dictionary = {}
var _quality_help: Label


func _ready() -> void:
	theme = HudTheme.make()
	add_theme_stylebox_override("panel", HudArt.sheet(14))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 18)
	box.custom_minimum_size.x = 680
	add_child(box)
	var title := HudArt.title(Label.new(), 38)
	title.text = "Settings"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	box.add_child(HudTheme.rule(0, HudArt.INK_RED))
	var slider := HSlider.new()
	slider.min_value = 0.0
	slider.max_value = 100.0
	slider.step = 5.0
	slider.value = GameSettings.music_volume * 100.0
	slider.custom_minimum_size = Vector2(230, 30)
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var share := HudArt.ink(Label.new(), 20)
	share.custom_minimum_size.x = 60
	share.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	share.text = "%d%%" % int(slider.value)
	slider.value_changed.connect(func(v: float) -> void:
		GameSettings.music_volume = v / 100.0
		share.text = "%d%%" % int(v)
		_keep())
	var volume := HBoxContainer.new()
	volume.add_child(slider)
	volume.add_child(share)
	_row(box, "Music volume", "", volume)
	_row(box, "Music", "[N] does the same in a battle", _switch(func() -> bool: return not GameSettings.music_muted,
		func(on: bool) -> void: GameSettings.music_muted = not on))
	_row(box, "Full screen", "", _switch(func() -> bool: return GameSettings.fullscreen,
		func(on: bool) -> void: GameSettings.fullscreen = on))
	var levels := HBoxContainer.new()
	levels.add_theme_constant_override("separation", 0)
	levels.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for q: Array in QUALITIES:
		var b := Button.new()
		b.toggle_mode = true
		b.focus_mode = Control.FOCUS_NONE
		b.text = q[1]
		b.custom_minimum_size = Vector2(112, 46)
		var id: String = q[0]
		b.pressed.connect(func() -> void: set_quality(id))
		levels.add_child(b)
		_quality_buttons[id] = b
	_quality_help = _row(box, "Graphics", " ", levels)
	_show_quality()
	_row(box, "Day and night", "The sun goes round and fires light the dark. Off: always afternoon.",
		_switch(func() -> bool: return GameSettings.day_cycle, func(on: bool) -> void: GameSettings.day_cycle = on))
	_row(box, "Menu animations", "Moving menus and transitions. Off: every screen simply appears.",
		_switch(func() -> bool: return GameSettings.motion, func(on: bool) -> void: GameSettings.motion = on))
	_row(box, "The Shaman's advice", "She shows the way in the first battle and in a new village.",
		_switch(func() -> bool: return GameSettings.tips, func(on: bool) -> void: GameSettings.tips = on))
	var close := HudTheme.primary(Button.new(), 22)
	close.text = "Back"
	close.focus_mode = Control.FOCUS_NONE
	close.custom_minimum_size = Vector2(220, 56)
	close.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	close.pressed.connect(func() -> void: closed.emit())
	box.add_child(close)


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
	var l := HudArt.ink(Label.new(), 24)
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


func _keep() -> void:
	GameSettings.save()
	GameSettings.apply_graphics(get_tree().root)
	var music := get_node_or_null("/root/Music") as MusicPlayer
	if music != null:
		music.apply_volume()
