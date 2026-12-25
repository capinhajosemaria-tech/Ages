class_name DeploySheet
extends PanelContainer
## Before the fight: where the troops may stand, Start battle, and (in the simulator) keeping the set-up.

signal start
signal save(title: String)

var _text: Label
var _save_row: HBoxContainer


func _init() -> void:
	add_theme_stylebox_override("panel", HudArt.sheet(2))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	add_child(box)
	var title := HudArt.title(Label.new(), 26)
	title.text = "Deployment"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	_text = HudArt.ink(Label.new(), 18)
	_text.text = "Form up south of the blue line. You can also pick and place the enemy, north of the red line."
	_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_text)
	var go := HudTheme.primary(Button.new(), 24)
	go.text = "Start battle"
	go.tooltip_text = "[Enter]"
	go.focus_mode = Control.FOCUS_NONE
	go.custom_minimum_size = Vector2(330, 60)
	go.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	go.pressed.connect(func() -> void: start.emit())
	box.add_child(go)
	# Sandbox: keep this set-up (both armies as placed) as a scenario of your own.
	_save_row = HBoxContainer.new()
	_save_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_save_row.add_theme_constant_override("separation", 8)
	box.add_child(_save_row)
	var name := LineEdit.new()
	name.placeholder_text = "Name this battle…"
	name.custom_minimum_size = Vector2(230, 36)
	name.max_length = 40
	_save_row.add_child(name)
	var keep := Button.new()
	keep.text = "Save battle"
	keep.custom_minimum_size = Vector2(130, 36)
	keep.focus_mode = Control.FOCUS_NONE
	keep.tooltip_text = "Keep both armies as they stand now, with this map and enemy behaviour.\nIt appears under Scenarios > Your battles."
	var do_save := func() -> void:
		if name.text.strip_edges() != "":
			save.emit(name.text.strip_edges())
			name.release_focus()
	keep.pressed.connect(do_save)
	name.text_submitted.connect(func(_t: String) -> void: do_save.call())
	_save_row.add_child(keep)


func for_village(on: bool, attacking := false) -> void:
	_save_row.visible = not on
	if on:
		_text.text = "Form up south of the blue line. " + ("The bandits wait in the north." if attacking else "The raiders come from the north.")
