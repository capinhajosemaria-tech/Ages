class_name ChiefSheet
extends PanelContainer
## The Chieftain: what he does in a battle, whether he goes along, and his orders to the village.

signal closed

const ABILITIES := {
	"war_cry": ["War Cry", "Every band near him takes heart, and hits harder for a while."],
	"chiefs_charge": ["Chieftain's Charge", "He runs ahead, and his band breaks into the enemy from afar."],
}
const CARD := Vector2(300, 118)

var _sim: CitySim
var _box: VBoxContainer


static func state(sim: CitySim) -> String:
	## A word or two for the bar.
	if sim.edict != "":
		return "%d:%02d" % [int(sim.edict_left / 60.0), int(sim.edict_left) % 60]
	return "Resting" if sim.edict_rest > 0.0 else "Orders?"


func setup(sim: CitySim) -> void:
	_sim = sim
	add_theme_stylebox_override("panel", HudArt.sheet(14))
	_fill()


func _fill() -> void:
	if _box != null:
		_box.queue_free()
		remove_child(_box)
	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", 10)
	add_child(_box)
	var alive := bool(_sim.chief["alive"])
	var head := HudArt.title(Label.new(), 36)
	head.text = "The Chieftain"
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_box.add_child(head)
	_box.add_child(HudTheme.rule(0, HudArt.INK_RED))
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 22)
	_box.add_child(top)
	var face := HudArt.icon_rect(load("res://assets/ui/story/chieftain.png"), 190)
	face.modulate = Color.WHITE if alive else Color(0.6, 0.55, 0.5)
	top.add_child(face)
	var side := VBoxContainer.new()
	side.add_theme_constant_override("separation", 8)
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(side)
	if alive:
		_in_battle(side)
	else:
		side.alignment = BoxContainer.ALIGNMENT_CENTER
		var l := _words("He fell in battle, and the tribe sings of him. The elders speak for the village now.", 21)
		l.custom_minimum_size.x = CARD.x * 2.0
		side.add_child(l)
	_box.add_child(HudTheme.rule(0, HudArt.INK_RED))
	_box.add_child(_words(_now(), 19, HudArt.INK_SOFT))
	for id: String in _sim.edicts:
		_order(id)
	var back := Button.new()
	back.text = "Back to work"
	back.tooltip_text = "[Esc]"
	back.focus_mode = Control.FOCUS_NONE
	back.custom_minimum_size = Vector2(300, 46)
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	back.pressed.connect(closed.emit)
	_box.add_child(back)


func _now() -> String:
	if _sim.edict != "":
		return "%s holds for another %d s." % [_sim.edicts[_sim.edict]["name"], ceili(_sim.edict_left)]
	if _sim.edict_rest > 0.0:
		return "The people need a rest from orders: %d s." % ceili(_sim.edict_rest)
	return "One order at a time. Each holds for %d minutes, and then the people rest for %d." % [int(_sim.rules["edict_time"] / 60.0), int(_sim.rules["edict_rest"] / 60.0)]


func _words(text: String, size: int, col := HudArt.INK) -> Label:
	var l := HudArt.ink(Label.new(), size, col)
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


func _in_battle(side: VBoxContainer) -> void:
	side.add_child(_words("He fights at the head of the first band, the hardest man on the field. If he falls, he is gone for good.", 19, HudArt.INK_SOFT))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	side.add_child(row)
	for id: String in ABILITIES:
		var chosen: bool = _sim.chief["ability"] == id
		var b := Button.new()
		b.name = id
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = CARD
		for look: String in ["normal", "hover", "pressed", "hover_pressed"]:
			b.add_theme_stylebox_override(look, TechSheet.card_look(chosen, true, look != "normal"))
		b.tooltip_text = "Chosen: [V] in battle" if chosen else "Choose this one"
		b.pressed.connect(func() -> void:
			_sim.set_ability(id)
			_fill())
		row.add_child(b)
		var name := HudArt.ink(Label.new(), 21)
		name.text = String(ABILITIES[id][0])
		name.position = Vector2(14, 10)
		b.add_child(name)
		if chosen:
			var tick := HudArt.ink(Label.new(), 21, CityHud.GREEN)
			tick.text = "✓"
			tick.position = Vector2(CARD.x - 34, 8)
			b.add_child(tick)
		var l := _words(ABILITIES[id][1], 17, HudArt.INK_SOFT)
		l.position = Vector2(14, 40)
		l.size = Vector2(CARD.x - 28, 60)
		b.add_child(l)
		for c: Node in b.get_children():
			(c as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	var goes := Button.new()
	goes.name = "Goes"
	goes.focus_mode = Control.FOCUS_NONE
	goes.custom_minimum_size = Vector2(0, 42)
	goes.text = "✓  He goes with the warriors" if _sim.chief["goes"] else "He stays at home"
	goes.tooltip_text = "Keep him at home" if _sim.chief["goes"] else "Let him go with the warriors"
	goes.pressed.connect(func() -> void:
		_sim.set_goes(not _sim.chief["goes"])
		_fill())
	side.add_child(goes)


func _order(id: String) -> void:
	var e: Dictionary = _sim.edicts[id]
	var row := HBoxContainer.new()
	row.name = "Order_" + id
	row.add_theme_constant_override("separation", 14)
	_box.add_child(row)
	row.add_child(HudArt.icon_rect(HudArt.tex("city/" + String(e["icon"])), 56))
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.add_theme_constant_override("separation", -2)
	row.add_child(words)
	var name := HudArt.ink(Label.new(), 21)
	name.text = e["name"]
	words.add_child(name)
	var text := _words(e["text"], 17, HudArt.INK_SOFT)
	text.custom_minimum_size.x = 440
	words.add_child(text)
	for good: String in e["cost"]:
		row.add_child(HudArt.icon_rect(HudArt.tex("city/" + good), 26))
		var n := HudArt.ink(Label.new(), 20, HudArt.INK if float(_sim.stock[good]) >= float(e["cost"][good]) else CityHud.RED)
		n.text = str(int(e["cost"][good]))
		row.add_child(n)
	var why := _sim.edict_problem(id)
	var b := Button.new()
	b.name = "Give"
	b.text = "In force" if _sim.edict == id else "Give the word"
	b.disabled = why != ""
	b.tooltip_text = why
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(170, 46)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.pressed.connect(func() -> void:
		_sim.give_edict(id)
		_fill())
	row.add_child(b)
