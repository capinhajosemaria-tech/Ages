class_name DeploySheet
extends VBoxContainer
## Before the fight, over the order bar: a line of words, Start battle and, in the simulator, keeping the
## set-up. The player is placing his men on the ground behind it, so it is no bigger than its buttons, and a
## click beside them reaches the ground.

signal start
signal save(title: String)
signal skip

var start_button: Button
var _text: Label
var _skip: Button
var _keep: Button
var _save_row: HBoxContainer
var _name: LineEdit


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 6)
	_save_row = _row()
	_name = LineEdit.new()
	_name.placeholder_text = "Name this battle…"
	_name.custom_minimum_size = Vector2(230, 40)
	_name.max_length = 40
	_name.text_submitted.connect(func(_t: String) -> void: _save())
	_save_row.add_child(_name)
	_save_row.add_child(_small("Save", "", _save))
	_save_row.visible = false
	_text = HudArt.on_stone(Label.new(), 19)
	_text.text = "Form up south of the blue line. You can also pick and place the enemy, north of the red line."
	_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_text)
	var row := _row()
	start_button = HudTheme.primary(Button.new(), 24)
	start_button.text = "Start battle"
	start_button.tooltip_text = "[Enter]"
	start_button.focus_mode = Control.FOCUS_NONE
	start_button.custom_minimum_size = Vector2(300, 56)
	start_button.pressed.connect(func() -> void: start.emit())
	row.add_child(start_button)
	_skip = _small("Skip the battle", "You know how to lead men: on with the story.", func() -> void: skip.emit())
	_skip.visible = false
	row.add_child(_skip)
	_keep = _small("Save battle", "Keep both armies as they stand now, with this map and enemy behaviour.\nIt appears under Scenarios > Your battles.", func() -> void: _naming(not _save_row.visible))
	row.add_child(_keep)


func dress(kind: String) -> void:
	## The kinds of battle: see BattleHud.set_encounter ("" for the simulator).
	_keep.visible = kind == ""
	_skip.visible = kind == "story"
	if kind == "story":
		_text.text = "Hold the ford: nobody gets across until the three rafts are away."
	elif kind != "":
		_text.text = "Form up south of the blue line. " + ("The bandits wait in the north." if kind == "camp" else "The raiders come from the north.")
	_naming(false)


func _unhandled_input(event: InputEvent) -> void:
	# A click on the ground: the keys are for the troops again.
	if event is InputEventMouseButton and event.pressed and _name.has_focus():
		_name.release_focus()


func _naming(on: bool) -> void:
	_save_row.visible = on
	if on:
		_name.grab_focus()
	else:
		_name.release_focus()
	reset_size()


func _save() -> void:
	var title := _name.text.strip_edges()
	if title != "":
		save.emit(title)
		_naming(false)


func _row() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 10)
	add_child(row)
	return row


func _small(words: String, tip: String, done: Callable) -> Button:
	var b := Button.new()
	b.text = words
	b.tooltip_text = tip
	b.focus_mode = Control.FOCUS_NONE
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.pressed.connect(done)
	return b
