class_name CityPanel
extends PanelContainer
## The picked building: what it is, how its work goes, and what can be done with it.

signal train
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
var _cost: HBoxContainer
var _train: Button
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
	_cost = HBoxContainer.new()
	_cost.alignment = BoxContainer.ALIGNMENT_CENTER
	_cost.add_theme_constant_override("separation", 6)
	box.add_child(_cost)
	for part: Array in [["food", "city/food"], ["wood", "city/wood"], ["people", "hud2/icons/people"], ["time", ""]]:
		if part[1] != "":
			_cost.add_child(HudArt.icon_rect(HudArt.tex(part[1]), 24))
		var l := HudArt.ink(Label.new(), 19)
		l.name = part[0]
		l.custom_minimum_size.x = 40
		_cost.add_child(l)
	_train = _button(box, train.emit)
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
	return _train if visible and _train.visible and not _train.disabled else null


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
		s.append("Going up: %d s" % int(ceil((float(b.kind["build"]) - b.built) / speed)) if speed > 0.0 else "Nobody free to build it")
		share = b.built / float(b.kind["build"])
	elif trouble != "":
		s.append(trouble)
	else:
		if b.kind.has("houses"):
			s.append("Homes for %d" % int(b.kind["houses"]))
		if b.kind.has("posts"):
			var made := sim.makes(b)
			for g: String in made:
				s.append("+%d %s a minute" % [roundi(made[g]), g])
			if not b.linked:
				s.append("No road: half the work")
			if b.woods < 1.0:
				s.append("Woods at %d%% of a full yield" % int(b.woods * 100.0))
		if b.training > 0.0:
			s.append("Training: %d s" % int(ceil(b.training)))
			share = 1.0 - b.training / float(sim.rules["train_time"])
	_bar.visible = share >= 0.0
	if _bar.visible:
		(_bar.get_child(0) as Control).size = Vector2(maxf(WIDE, _bar.size.x) * clampf(share, 0.0, 1.0), 11)
	_show_posts(b)
	_cost.visible = b.kind.has("trains") and b.done()
	_train.visible = _cost.visible
	if _train.visible:
		var why := sim.train_problem(b)
		_train.disabled = why != ""
		_train.text = "Train %d Spear Warriors" % int(sim.rules["group_size"])
		_train.tooltip_text = why if why != "" else "They leave their work for good, but still eat"
		if why != "" and trouble == "" and b.training == 0.0:
			s.append(why)
		_show_cost(sim)
	_state.text = "\n".join(s)
	_state.visible = not s.is_empty()
	_state.add_theme_color_override("font_color", CityHud.RED if trouble != "" else HudArt.INK)
	_work.visible = b.kind.has("posts") and b.done()
	_work.text = "Stop the work" if b.open else "Start the work again"
	_work.tooltip_text = "The people here look for other work" if b.open else ""
	_first.visible = b.kind.has("posts") or not b.done()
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


func _show_cost(sim: CitySim) -> void:
	var cost: Dictionary = sim.rules["train_cost"]
	var men := int(sim.rules["group_size"])
	var free := sim.people - sim.warriors()
	for part: Array in [["food", int(cost["food"]), int(sim.stock["food"])], ["wood", int(cost["wood"]), int(sim.stock["wood"])], ["people", men, free]]:
		var l := _cost.get_node(String(part[0])) as Label
		l.text = str(part[1])
		l.add_theme_color_override("font_color", HudArt.INK if part[2] >= part[1] else CityHud.RED)
	(_cost.get_node("time") as Label).text = "%d s" % int(sim.rules["train_time"])
