class_name VillageSheet
extends PanelContainer
## The Village on the main menu: go on with the last village, or start a new one.

signal closed
## The save to open, "" for a new village.
signal chosen(save: String)


func _ready() -> void:
	add_theme_stylebox_override("panel", HudArt.sheet(12))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	add_child(box)
	theme = HudTheme.make()
	var t := HudArt.title(Label.new(), 38)
	t.text = "The Village"
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(t)
	box.add_child(HudTheme.rule(0, HudArt.INK_RED))
	var l := HudArt.ink(Label.new(), 21)
	l.text = "The first piece of the city: roads, huts, food and wood, warriors, and one raid."
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 520
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(l)
	var save := CitySave.newest()
	if save != "":
		var d := CitySave.read(save)
		_button(box, "Continue", "%d people, saved %s" % [int(d["people"]), d["saved"]], func() -> void: chosen.emit(save))
	_button(box, "New village", "", func() -> void: chosen.emit(""))
	_button(box, "Back", "", func() -> void: closed.emit())


func _button(box: Control, text: String, tip: String, what: Callable) -> void:
	var b := HudTheme.primary(Button.new())
	b.text = text
	b.tooltip_text = tip
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(320, 60)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b.pressed.connect(what)
	box.add_child(b)
