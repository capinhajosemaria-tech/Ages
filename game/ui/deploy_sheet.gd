class_name DeploySheet
extends PanelContainer
## Before the fight: where the troops may stand, Start battle, and (in the simulator) keeping the set-up.

signal start
signal save(title: String)

signal skip

var start_button: Button
var _title: Label
var _text: Label
var _save_row: HBoxContainer
var _skip: Button


func _init() -> void:
	add_theme_stylebox_override("panel", HudArt.sheet(2))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	add_child(box)
	_title = HudArt.title(Label.new(), 26)
	_title.text = "Deployment"
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_title)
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
	start_button = go
	_skip = Button.new()
	_skip.text = "Skip the battle"
	_skip.tooltip_text = "You know how to lead men: on with the story."
	_skip.focus_mode = Control.FOCUS_NONE
	_skip.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_skip.pressed.connect(func() -> void: skip.emit())
	_skip.visible = false
	box.add_child(_skip)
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


func dress(kind: String) -> void:
	## The kinds of battle: see BattleHud.set_encounter ("" for the simulator).
	_save_row.visible = kind == ""
	_skip.visible = kind == "story"
	if kind == "story":
		_title.text = "Hold the ford"
		_text.text = "Nobody gets across until the three rafts are away."
	elif kind != "":
		_text.text = "Form up south of the blue line. " + ("The bandits wait in the north." if kind == "camp" else "The raiders come from the north.")
