class_name GateMarker
extends PanelContainer
## The tag over the gate of a fort (0.2.4): shut, open or broken, how much it still stands, and for
## the side that holds the fort the button that opens and shuts it. A click by the other side sends the
## groups picked to break it down.

signal toggled(gate: int)
signal attacked(gate: int)

const LIFT := 6.4
const BAR := 92.0
## Kept clear at the top of the window: the time bar.
const TOP := 142.0

var gate := 0
var _icon: TextureRect
var _text: Label
var _bar: ColorRect
var _button: RoundButton
var _plate := ""


static func make(i: int) -> GateMarker:
	var m := GateMarker.new()
	m.gate = i
	return m


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(row)
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 3)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(box)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 5)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(top)
	_icon = HudArt.icon_rect(null, 26)
	top.add_child(_icon)
	_text = HudArt.ink(Label.new(), 16)
	_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(_text)
	var under := ColorRect.new()
	under.custom_minimum_size = Vector2(BAR, 6)
	under.color = Color(0.2, 0.13, 0.08, 0.85)
	under.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(under)
	_bar = ColorRect.new()
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	under.add_child(_bar)
	_button = RoundButton.new()
	_button.key = "O"
	_button.diameter = 50.0
	_button.pressed.connect(func() -> void: toggled.emit(gate))
	row.add_child(_button)


func _gui_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
		attacked.emit(gate)
		accept_event()


func refresh(sim: BattleSim, camera: Camera3D, ours: bool) -> void:
	## ours: the player commands the side that holds the fort.
	var g := sim.terrain.gates[gate]
	var mid: Vector2 = g["mid"]
	var world := Vector3(mid.x, sim.terrain.ground_height(mid) + LIFT, mid.y)
	visible = camera != null and not camera.is_position_behind(world) and sim.result == ""
	if not visible:
		return
	var broken := sim.gate_broken(gate)
	var shut := sim.gate_shut(gate)
	_icon.texture = HudArt.fit(HudArt.tex("hud2/icons/gate_shut" if shut else "hud2/icons/gate_open"))
	_text.text = "Gate broken" if broken else ("Gate shut" if shut else "Gate open")
	var left := clampf(float(g["hp"]) / float(g["max_hp"]), 0.0, 1.0)
	(_bar.get_parent() as Control).visible = not broken
	_bar.size = Vector2(BAR * left, 6)
	_bar.color = Color(0.55, 0.42, 0.22) if left > 0.5 else (Color(0.85, 0.55, 0.1) if left > 0.25 else Color(0.75, 0.2, 0.1))
	_button.visible = ours and not broken
	if _button.visible:
		var why := sim.can_work_gate(sim.fort_team, gate)
		var icon := "gate_open" if shut else "gate_shut"
		if _button.icon != icon:
			_button.icon = icon
			_button.queue_redraw()
		_button.set_label("Open" if shut else "Shut")
		# Never truly disabled: a click then says what is missing.
		_button.modulate = Color(1, 1, 1, 1.0 if why == "" else 0.55)
		_button.tooltip_text = "%s the gate  [O]\nOnly the defenders of the fort can. An open gate lets the enemy in too.%s" % ["Open" if shut else "Shut", "\n" + why if why != "" else ""]
	tooltip_text = "" if ours or not shut else "The gate of the fort\nClick it with a battering ram picked to break it down. Other troops can hack at it, very slowly."
	var plate := "blue" if sim.fort_team == BattleSim.PLAYER else "red"
	if plate != _plate:
		_plate = plate
		add_theme_stylebox_override("panel", HudArt.plate(plate))
	reset_size()
	var screen := camera.unproject_position(world)
	position = (screen - Vector2(size.x * 0.5, size.y)).round()
	if screen.y > 0.0:
		position.y = maxf(position.y, TOP)
