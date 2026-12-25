class_name PauseSheet
extends CenterContainer
## Esc in a battle for the village: go on fighting, change the settings, or give it up (which counts as lost).
## The battle of the story can also be left for the main menu.

signal gave_up
signal settings
signal left

var _off: Button
var _out: Button


func _init() -> void:
	visible = false
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", HudArt.sheet(10))
	add_child(p)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	p.add_child(box)
	var l := HudArt.title(Label.new(), 32)
	l.text = "The battle waits"
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(l)
	var on := _button("Fight on", "Back to the battle  [Esc]")
	on.pressed.connect(func() -> void: visible = false)
	box.add_child(on)
	var tune := _button("Settings", "Sound, picture, camera and the list of keys.")
	tune.pressed.connect(func() -> void: settings.emit())
	box.add_child(tune)
	_off = _button("Give up", "The warriors still standing run home; the raiders plunder the village.")
	_off.pressed.connect(func() -> void: gave_up.emit())
	box.add_child(_off)
	_out = _button("Main menu", "The story begins again from its first picture.")
	_out.pressed.connect(func() -> void: left.emit())
	_out.visible = false
	box.add_child(_out)


func dress(kind: String) -> void:
	if kind == "camp":
		_off.tooltip_text = "The warriors still standing go home; the bandits keep their camp."
	elif kind == "story":
		_off.text = "Skip the battle"
		_off.tooltip_text = "On with the story, as if the ford had held."
		_out.visible = true


func _button(text: String, tip: String) -> Button:
	var b := HudTheme.primary(Button.new(), 22)
	b.text = text
	b.tooltip_text = tip
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(320, 56)
	return b
