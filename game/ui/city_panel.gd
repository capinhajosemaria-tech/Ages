class_name CityPanel
extends PanelContainer
## The picked building: what it is, how its work goes, and what can be done with it.

signal train
signal work
signal pull

var _pic: TextureRect
var _name: Label
var _state: Label
var _text: Label
var _train: Button
var _work: Button
var _pull: Button


func _init() -> void:
	visible = false


func _ready() -> void:
	add_theme_stylebox_override("panel", HudArt.sheet(4))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	add_child(box)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	box.add_child(head)
	_pic = HudArt.icon_rect(null, 96)
	head.add_child(_pic)
	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	head.add_child(col)
	_name = HudArt.ink(Label.new(), 24, HudArt.INK_RED)
	col.add_child(_name)
	_state = HudArt.ink(Label.new(), 17)
	_state.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_state.custom_minimum_size.x = 250
	col.add_child(_state)
	_text = HudArt.ink(Label.new(), 15, HudArt.INK_SOFT)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.custom_minimum_size.x = 358
	box.add_child(_text)
	_train = _button(box, train)
	_work = _button(box, work)
	_pull = _button(box, pull)
	_pull.text = "Pull down"
	_pull.tooltip_text = "Half of the wood comes back"


func _button(box: Control, sig: Signal) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(func() -> void: sig.emit())
	box.add_child(b)
	return b


func refresh(sim: CitySim, b: CityBuilding) -> void:
	visible = b != null
	if b == null:
		return
	_pic.texture = HudArt.fit(HudArt.tex("city/" + String(b.kind["id"])))
	_name.text = b.kind["name"]
	_text.text = b.kind["text"]
	var s: Array = []
	if not b.done():
		s.append("Being built: %d s" % int(ceil(float(b.kind["build"]) - b.built)))
	elif sim.problem(b) != "":
		s.append(sim.problem(b))
	else:
		if b.kind.has("houses"):
			s.append("Homes for %d" % int(b.kind["houses"]))
		if b.kind.has("posts"):
			s.append("Workers %d / %d" % [b.workers, int(b.kind["posts"])])
			var made := sim.makes(b)
			for g: String in made:
				s.append("+%d %s a minute" % [roundi(made[g]), g])
			if b.woods < 1.0:
				s.append("Trees around: %d%%" % int(b.woods * 100.0))
		if b.training > 0.0:
			s.append("Training: %d s" % int(ceil(b.training)))
	_state.text = "\n".join(s)
	_state.add_theme_color_override("font_color", CityHud.RED if sim.problem(b) != "" else HudArt.INK)
	_train.visible = b.kind.has("trains")
	if _train.visible:
		var why := sim.train_problem(b)
		var cost: Dictionary = sim.rules["train_cost"]
		_train.disabled = why != ""
		_train.text = "Train 4 Spear Warriors"
		_train.tooltip_text = why if why != "" else "%d food, %d wood and 4 people; %d s" % [int(cost["food"]), int(cost["wood"]), int(sim.rules["train_time"])]
		if why != "" and b.done() and sim.problem(b) == "" and b.training == 0.0:
			_state.text = why
	_work.visible = b.kind.has("posts") and b.done()
	_work.text = "Stop the work" if b.open else "Start the work again"
	_pull.visible = b.kind["id"] != "chief_hut"
	reset_size()
