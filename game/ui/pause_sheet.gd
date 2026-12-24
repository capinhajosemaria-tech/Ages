class_name PauseSheet
extends CenterContainer
## Esc in a battle for the village: go on fighting, or give it up (which counts as lost).

signal gave_up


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
	var off := _button("Give up", "The warriors still standing run home; the raiders plunder the village.")
	off.pressed.connect(func() -> void: gave_up.emit())
	box.add_child(off)


func _button(text: String, tip: String) -> Button:
	var b := HudTheme.primary(Button.new(), 22)
	b.text = text
	b.tooltip_text = tip
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(320, 56)
	return b
