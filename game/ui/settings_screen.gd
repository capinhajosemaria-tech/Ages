class_name SettingsScreen
extends PanelContainer
## Settings, over the main menu: music, full screen and lighter graphics for a slow PC. Every change
## works at once and is kept (GameSettings).

signal closed


func _ready() -> void:
	theme = HudTheme.make()
	add_theme_stylebox_override("panel", HudArt.sheet(14))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 16)
	box.custom_minimum_size.x = 620
	add_child(box)
	var title := HudArt.ink(Label.new(), 30, HudArt.INK_RED)
	title.text = "Settings"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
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
	_row(box, "Performance graphics", "Simpler shadows and edges. Turn it on if battles run slowly.",
		_switch(func() -> bool: return GameSettings.performance, func(on: bool) -> void: GameSettings.performance = on))
	var close := Button.new()
	close.text = "Back"
	close.focus_mode = Control.FOCUS_NONE
	close.custom_minimum_size = Vector2(200, 50)
	close.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	close.pressed.connect(func() -> void: closed.emit())
	box.add_child(close)


func _row(box: Control, name: String, help: String, control: Control) -> void:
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
	if help != "":
		var h := HudArt.ink(Label.new(), 15, HudArt.INK_SOFT)
		h.text = help
		words.add_child(h)
	row.add_child(control)


func _switch(now: Callable, change: Callable) -> Button:
	## A stone button that says On or Off.
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(110, 48)
	b.text = "On" if now.call() else "Off"
	b.pressed.connect(func() -> void:
		change.call(not now.call())
		b.text = "On" if now.call() else "Off"
		_keep())
	return b


func _keep() -> void:
	GameSettings.save()
	GameSettings.apply_graphics(get_tree().root)
	var music := get_node_or_null("/root/Music") as MusicPlayer
	if music != null:
		music.apply_volume()
