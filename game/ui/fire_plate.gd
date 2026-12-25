class_name FirePlate
extends PanelContainer
## While something burns with no well near it: what burns, how far the fire has come, and the button that
## calls everybody to carry water.

signal called

var _words: Label
var _bar: Control
var _call: Button


func _init() -> void:
	visible = false
	add_theme_stylebox_override("panel", HudArt.plate("red"))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	add_child(row)
	var side := VBoxContainer.new()
	side.alignment = BoxContainer.ALIGNMENT_CENTER
	side.add_theme_constant_override("separation", 3)
	row.add_child(side)
	_words = HudArt.ink(Label.new(), 22, HudArt.INK_RED)
	side.add_child(_words)
	var groove := HudTheme.groove("hud2/fill_red")
	groove.custom_minimum_size = Vector2(230, 9)
	side.add_child(groove)
	_bar = groove.get_child(0) as Control
	_call = Button.new()
	_call.focus_mode = Control.FOCUS_NONE
	_call.custom_minimum_size = Vector2(230, 46)
	_call.pressed.connect(func() -> void: called.emit())
	row.add_child(_call)


func refresh(sim: CitySim) -> void:
	var worst: CityBuilding = null
	var n := 0
	for b in sim.burning():
		if not sim.has_water(b):
			n += 1
			if worst == null or b.fire > worst.fire:
				worst = b
	visible = worst != null
	if worst == null:
		return
	_words.text = "%s is on fire" % worst.kind["name"] if n == 1 else "%d houses are on fire" % n
	_bar.size = Vector2((_bar.get_parent() as Control).size.x * worst.fire, 9)
	_call.text = "Back to work" if sim.all_hands else "Everybody to the fire!"
	_call.tooltip_text = "Leave the fire to burn" if sim.all_hands else "All other work stops until it is out. A Well near the houses does it without them."
	reset_size()


func call_button() -> Button:
	return _call
