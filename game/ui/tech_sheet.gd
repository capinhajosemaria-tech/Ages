class_name TechSheet
extends PanelContainer
## The Elders' Fire: everything they can learn in this age as a tree, left to right. One is always picked;
## below stand what it opens, what it asks of the village, and the button that sets them to it.

signal asked(id: String)
signal closed

const CARD := Vector2(236, 84)
const STEP := Vector2(292, 112)
const EDGE := Vector2(8, 8)

var _sim: CitySim
var _tree: Control
var _cards: Dictionary = {}
var _picked := ""
var _name: Label
var _text: Label
var _asks: HFlowContainer
var _go: Button


func setup(sim: CitySim) -> void:
	_sim = sim
	add_theme_stylebox_override("panel", HudArt.sheet(14))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	add_child(box)
	var head := HudArt.title(Label.new(), 36)
	head.text = "The Elders' Fire"
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(head)
	var under := HudArt.ink(Label.new(), 18, HudArt.INK_SOFT)
	under.text = "The Tribal Age.  They learn one thing at a time, and it costs only time." if sim.stands("elders_fire") else "The Tribal Age.  Build the Elders' Fire, and the elders will sit down and think."
	under.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(under)
	box.add_child(HudTheme.rule(0, HudArt.INK_RED))
	_tree = Control.new()
	_tree.custom_minimum_size = Vector2(STEP.x * 3 + CARD.x, STEP.y * 2 + CARD.y) + EDGE * 2.0
	_tree.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_tree.draw.connect(_draw_lines)
	box.add_child(_tree)
	for id: String in sim.techs:
		_add_card(sim.techs[id])
	box.add_child(HudTheme.rule(0, HudArt.INK_RED))
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 24)
	box.add_child(foot)
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.custom_minimum_size.y = 116
	words.add_theme_constant_override("separation", 2)
	foot.add_child(words)
	_name = HudArt.title(Label.new(), 24)
	words.add_child(_name)
	_text = HudArt.ink(Label.new(), 19)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	words.add_child(_text)
	_asks = HFlowContainer.new()
	_asks.add_theme_constant_override("h_separation", 22)
	words.add_child(_asks)
	var side := VBoxContainer.new()
	side.alignment = BoxContainer.ALIGNMENT_CENTER
	side.add_theme_constant_override("separation", 8)
	foot.add_child(side)
	_go = Button.new()
	HudTheme.primary(_go, 22)
	_go.focus_mode = Control.FOCUS_NONE
	_go.custom_minimum_size = Vector2(300, 58)
	_go.pressed.connect(func() -> void: asked.emit(_picked))
	side.add_child(_go)
	var back := Button.new()
	back.text = "Back to work"
	back.tooltip_text = "[Esc]"
	back.focus_mode = Control.FOCUS_NONE
	back.custom_minimum_size = Vector2(300, 46)
	back.pressed.connect(closed.emit)
	side.add_child(back)
	# What they are at, else the first they could begin, else the first they don't know.
	var open := sim.can_study()
	var left := sim.techs.keys().filter(func(id: String) -> bool: return not id in sim.known)
	pick(sim.studying if sim.studying != "" else String(open[0]) if not open.is_empty() else String(left[0]) if not left.is_empty() else String(sim.techs.keys()[0]))


func _place(t: Dictionary) -> Vector2:
	return EDGE + Vector2(float(t["at"][0]), float(t["at"][1])) * STEP


func _add_card(t: Dictionary) -> void:
	var id := String(t["id"])
	var known := id in _sim.known
	var open := _sim.study_problem(id) == ""
	var b := Button.new()
	b.name = id
	b.position = _place(t)
	b.size = CARD
	b.custom_minimum_size = CARD
	b.focus_mode = Control.FOCUS_NONE
	b.tooltip_text = t["name"]
	for state: String in ["normal", "hover", "pressed", "hover_pressed"]:
		b.add_theme_stylebox_override(state, card_look(known, open, state != "normal"))
	b.pressed.connect(func() -> void: pick(id))
	_tree.add_child(b)
	_cards[id] = b
	var pic := HudArt.icon_rect(HudArt.tex("tech/" + id), 60)
	pic.position = Vector2(12, 12)
	pic.size = Vector2(60, 60)
	b.add_child(pic)
	var l := HudArt.ink(Label.new(), 21)
	l.text = t["name"]
	l.position = Vector2(82, 15)
	b.add_child(l)
	var state := HudArt.ink(Label.new(), 16, HudArt.INK_SOFT)
	state.position = Vector2(82, 43)
	state.text = "Known" if known else ("Learning: %d%%" % int(_sim.studied_share(id) * 100.0) if _sim.studying == id else ("Ready to learn" if open else "%d of %d" % _count(id)))
	if known or open:
		state.add_theme_color_override("font_color", CityHud.GREEN)
	b.add_child(state)
	if not known and not open:
		pic.modulate = Color(1, 1, 1, 0.5)
		l.modulate.a = 0.75
	if not known and _sim.studied_share(id) > 0.0:
		var bar := HudTheme.groove("hud2/fill_gold")
		bar.position = Vector2(82, 66)
		bar.size = Vector2(136, 8)
		b.add_child(bar)
		(bar.get_child(0) as Control).size = Vector2(136.0 * _sim.studied_share(id), 8)
	for c: Node in b.find_children("*", "Control", true, false):
		(c as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE


func _count(id: String) -> Array:
	if _sim.techs[id].get("key", false):
		return [_sim.known.size(), _sim.techs.size() - 1]
	var list := _sim.asks(id)
	return [list.filter(func(a: Array) -> bool: return a[1]).size(), list.size()]


static func card_look(known: bool, open: bool, lit: bool) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.87, 0.8, 0.55) if known else (Color(1.0, 0.95, 0.82) if open else Color(0.87, 0.77, 0.62))
	if lit:
		s.bg_color = s.bg_color.lightened(0.25)
	s.border_color = Color(0.45, 0.42, 0.14) if known else (Color(0.62, 0.36, 0.06) if open else Color(0.65, 0.52, 0.38))
	s.set_border_width_all(3 if known or open else 2)
	s.set_corner_radius_all(8)
	return s


func pick(id: String) -> void:
	_picked = id
	var t: Dictionary = _sim.techs[id]
	_name.text = t["name"]
	_text.text = t["text"]
	for c: Node in _asks.get_children():
		c.queue_free()
	for a: Array in _sim.asks(id):
		var l := HudArt.ink(Label.new(), 19, CityHud.GREEN if a[1] else CityHud.RED)
		l.text = ("✓  " if a[1] else "○  ") + String(a[0])
		_asks.add_child(l)
	var why := _sim.study_problem(id)
	_go.disabled = why != "" or _sim.studying == id
	_go.text = "Known" if id in _sim.known else ("They are at it" if _sim.studying == id else "Learn it")
	_go.tooltip_text = why if why != "" else "%d s with both elders at the fire" % int(ceil(float(t["time"]) * (1.0 - _sim.studied_share(id))))
	_tree.queue_redraw()


func _draw_lines() -> void:
	for id: String in _sim.techs:
		var t: Dictionary = _sim.techs[id]
		var to := _place(t) + Vector2(0, CARD.y * 0.5)
		for from: String in t["after"]:
			var a := _place(_sim.techs[from]) + Vector2(CARD.x, CARD.y * 0.5)
			var col := Color(0.5, 0.44, 0.12) if from in _sim.known else Color(0.45, 0.3, 0.18, 0.5)
			var mid := to.x - (STEP.x - CARD.x) * 0.5
			_tree.draw_polyline(PackedVector2Array([a, Vector2(mid, a.y), Vector2(mid, to.y), to]), col, 4.0, true)
	if _picked != "":
		_tree.draw_rect(Rect2(_place(_sim.techs[_picked]) - Vector2(6, 6), CARD + Vector2(12, 12)), CityTop.SOFT, false, 3.0)
