class_name CityPanel
extends PanelContainer
## The picked building: what it is, how its work goes, and what can be done with it.

signal train(unit: String)
## The elders are to be asked.
signal lore
signal work
signal pull
signal first
signal turn
signal closed

const WIDE := 380.0
## Seconds in which the second press of "Pull down" counts.
const SURE := 3.0

var _pic: TextureRect
var _name: Label
var _state: Label
var _text: Label
var _bar: ColorRect
var _posts: HBoxContainer
## One row for each troop that can be trained here.
var _drills: VBoxContainer
var _lore: Button
var _work: Button
var _pull: Button
var _first: Button
var _turn: Button
var _shown: CityBuilding
var _asked := -1.0


func _init() -> void:
	visible = false


func _ready() -> void:
	add_theme_stylebox_override("panel", HudArt.sheet(2))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 9)
	box.custom_minimum_size.x = WIDE
	add_child(box)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 14)
	box.add_child(head)
	_pic = HudArt.icon_rect(null, 96)
	head.add_child(_pic)
	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(col)
	_name = HudArt.title(Label.new(), 24)
	_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_name)
	_state = HudArt.ink(Label.new(), 19)
	_state.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_state)
	var x := Button.new()
	x.flat = true
	x.text = "✕"
	x.name = "Close"
	x.tooltip_text = "Close  [Esc]"
	x.focus_mode = Control.FOCUS_NONE
	x.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	x.custom_minimum_size = Vector2(34, 34)
	for st in ["normal", "hover", "pressed", "hover_pressed"]:
		x.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	x.pressed.connect(func() -> void: closed.emit())
	head.add_child(x)
	# Building, or training: how far it is.
	_bar = HudTheme.groove("hud2/fill_gold")
	_bar.custom_minimum_size = Vector2(0, 11)
	box.add_child(_bar)
	# One small figure for each place of work, dark when somebody has it.
	_posts = HBoxContainer.new()
	_posts.add_theme_constant_override("separation", 4)
	_posts.tooltip_text = "Who works here. People take up free work by themselves, food first."
	box.add_child(_posts)
	_text = HudArt.ink(Label.new(), 18, HudArt.INK_SOFT)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.custom_minimum_size.x = WIDE
	box.add_child(_text)
	_drills = VBoxContainer.new()
	_drills.add_theme_constant_override("separation", 4)
	box.add_child(_drills)
	_lore = _button(box, lore.emit)
	_lore.text = "Ask the elders  [F]"
	_first = _button(box, first.emit)
	var pair := HBoxContainer.new()
	pair.add_theme_constant_override("separation", 8)
	box.add_child(pair)
	_work = _button(pair, work.emit)
	_turn = _button(pair, turn.emit)
	_turn.text = "Turn it"
	_turn.tooltip_text = "An eighth of a turn  [T]"
	_pull = _button(box, _ask_pull)


func _button(box: Control, what: Callable) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size.y = 46
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(func() -> void: what.call())
	box.add_child(b)
	return b


func train_button() -> Button:
	## Null while there is nobody to train here.
	if not visible or not _drills.visible:
		return null
	for row: Node in _drills.get_children():
		if not (row.get_node("Train") as Button).disabled:
			return row.get_node("Train")
	return null


func _ask_pull() -> void:
	## A building goes only at the second press: one slip of the mouse does not cost a hut.
	var now := Time.get_ticks_msec() / 1000.0
	if _asked >= 0.0 and now - _asked < SURE:
		_asked = -1.0
		pull.emit()
	else:
		_asked = now


func refresh(sim: CitySim, b: CityBuilding) -> void:
	if b != _shown:
		_shown = b
		_asked = -1.0
		if b != null:
			Motion.rise(self, 0.0, Vector2(70, 0), 0.22)
	visible = b != null
	if b == null:
		return
	_pic.texture = HudArt.fit(HudArt.tex("city/" + String(b.kind["id"])))
	_name.text = b.kind["name"]
	_text.text = b.kind["text"]
	var trouble := sim.problem(b)
	var s: Array = []
	var share := -1.0
	if not b.done():
		var speed := float(b.workers) / b.crew() * sim.pace(b)
		s.append("Going up: %d s" % int(ceil((float(b.kind["build"]) - b.built) / speed)) if speed > 0.0 else trouble + sim.hint(b))
		share = b.built / float(b.kind["build"])
	elif trouble != "":
		s.append(trouble)
	else:
		if b.kind.has("houses"):
			s.append("Homes for %d" % int(b.kind["houses"]))
		if b.kind.has("makes"):
			var made := sim.makes(b)
			for g: String in made:
				s.append("+%d %s a minute" % [roundi(made[g]), g])
			if not b.linked:
				s.append("No road: half the work")
			if b.woods < 1.0:
				s.append("Woods at %d%% of a full yield" % int(b.woods * 100.0))
		if b.training > 0.0:
			s.append("%s: %d s" % [troop(b.trainee), int(ceil(b.training / sim.pace(b)))])
			share = 1.0 - b.training / float(sim.rules["train_time"])
	_bar.visible = share >= 0.0
	if _bar.visible:
		(_bar.get_child(0) as Control).size = Vector2(maxf(WIDE, _bar.size.x) * clampf(share, 0.0, 1.0), 11)
	_show_posts(b)
	_drills.visible = b.kind.has("trains") and b.done()
	if _drills.visible:
		_show_drills(sim, b)
		if trouble == "" and b.training == 0.0 and sim.trainable().is_empty():
			s.append("The elders must learn Spears first")
		elif trouble == "" and b.training == 0.0 and train_button() == null:
			# Every button is grey: say why, he should not have to look for it under the mouse.
			s.append(sim.train_problem(b, sim.trainable()[0]))
	_lore.visible = b.kind.has("lore") and b.done()
	if _lore.visible:
		s.append("Thinking about %s: %d%%" % [sim.techs[sim.studying]["name"], int(sim.studied_share(sim.studying) * 100.0)] if sim.studying != "" else "They wait for a question")
		if sim.studying != "":
			share = sim.studied_share(sim.studying)
			_bar.visible = true
			(_bar.get_child(0) as Control).size = Vector2(maxf(WIDE, _bar.size.x) * clampf(share, 0.0, 1.0), 11)
	_state.text = "\n".join(s)
	_state.visible = not s.is_empty()
	_state.add_theme_color_override("font_color", CityHud.RED if trouble != "" else HudArt.INK)
	_work.visible = b.kind.has("makes") and b.done()
	_work.text = "Stop the work" if b.open else "Start the work again"
	_work.tooltip_text = "The people here look for other work" if b.open else ""
	_first.visible = b.kind.has("makes") or not b.done()
	_first.text = "First in line for hands" if b.first else ("Build this first" if not b.done() else "Work here first")
	_first.tooltip_text = "Press again to let it wait its turn" if b.first else "Free people go here before anywhere else"
	_turn.visible = b.kind["id"] != "chief_hut"
	_pull.visible = b.kind["id"] != "chief_hut"
	var sure := _asked >= 0.0 and Time.get_ticks_msec() / 1000.0 - _asked < SURE
	_pull.text = "Press again to pull it down" if sure else "Pull down"
	_pull.tooltip_text = "Half of what it cost comes back"
	reset_size()


func _show_posts(b: CityBuilding) -> void:
	var n := int(b.kind.get("posts", 0)) if b.done() else b.crew()
	_posts.visible = n > 0
	while _posts.get_child_count() < n:
		_posts.add_child(HudArt.icon_rect(HudArt.tex("hud2/icons/person"), 28))
	for i in _posts.get_child_count():
		var pic := _posts.get_child(i) as Control
		pic.visible = i < n
		pic.modulate.a = 1.0 if i < b.workers else 0.25


func _show_drills(sim: CitySim, b: CityBuilding) -> void:
	## One button for each troop the village can train, with what it costs under it (red: not enough).
	for unit: String in sim.trainable():
		if _drills.has_node(unit):
			continue
		var row := VBoxContainer.new()
		row.name = unit
		row.add_theme_constant_override("separation", 1)
		_drills.add_child(row)
		var press := _button(row, func() -> void: train.emit(unit))
		press.name = "Train"
		press.text = "Train %d %s" % [int(sim.rules["recruits"]), troop(unit)]
		press.icon = HudArt.unit_icon(unit)
		press.add_theme_constant_override("icon_max_width", 26)
		var cost := HBoxContainer.new()
		cost.name = "Cost"
		cost.alignment = BoxContainer.ALIGNMENT_CENTER
		cost.add_theme_constant_override("separation", 5)
		row.add_child(cost)
		var asks := sim.train_cost(unit).duplicate()
		asks["people"] = int(sim.rules["recruits"])
		for good: String in asks:
			cost.add_child(HudArt.icon_rect(HudArt.tex("hud2/icons/people" if good == "people" else "city/" + good), 22))
			var l := HudArt.ink(Label.new(), 18)
			l.name = good
			l.text = str(int(asks[good]))
			l.custom_minimum_size.x = 34
			cost.add_child(l)
	for row: Node in _drills.get_children():
		var unit := String(row.name)
		var why := sim.train_problem(b, unit)
		var press := row.get_node("Train") as Button
		press.disabled = why != ""
		press.tooltip_text = why if why != "" else "They leave their work for good, but still eat"
		for l: Node in row.get_node("Cost").get_children():
			if l is Label:
				if l.name != &"people":
					(l as Label).text = str(int(sim.train_cost(unit)[String(l.name)]))
				var have := float(sim.people - sim.warriors()) if l.name == &"people" else float(sim.stock[String(l.name)])
				(l as Label).add_theme_color_override("font_color", HudArt.INK if have >= float((l as Label).text) else CityHud.RED)


static func troop(unit: String) -> String:
	return {"spear_warrior": "Spear Warriors", "slinger": "Slingers", "hunter": "Hunters"}.get(unit, unit.capitalize())
