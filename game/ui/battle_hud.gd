class_name BattleHud
extends CanvasLayer
## Battle interface: group cards, orders, time controls, result panel. Built in code.

signal card_pressed(group: BattleGroup, add: bool)
signal order_pressed(order: String)
signal restart_pressed

const PLAYER_COLOR := Color(0.35, 0.55, 0.95)
const ENEMY_COLOR := Color(0.92, 0.35, 0.28)

var _top_right: PanelContainer
var _bottom: PanelContainer
var _status: Label
var _cards: HBoxContainer
var _enemy_list: Label
var _result: PanelContainer
var _result_text: Label
var _card_for: Dictionary = {}
var _order_buttons: Dictionary = {}


func _ready() -> void:
	layer = 1
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	var top := _panel(root)
	top.set_anchors_preset(Control.PRESET_TOP_LEFT)
	top.position = Vector2(12, 12)
	var top_box := VBoxContainer.new()
	top.add_child(top_box)
	var title := Label.new()
	title.text = "Ages %s — Combat prototype" % ProjectSettings.get_setting("application/config/version")
	title.add_theme_font_size_override("font_size", 20)
	top_box.add_child(title)
	_status = Label.new()
	top_box.add_child(_status)

	var right := _panel(root)
	_top_right = right
	var right_box := VBoxContainer.new()
	right.add_child(right_box)
	var time_row := HBoxContainer.new()
	right_box.add_child(time_row)
	for spec in [["Pause [Space]", "pause"], ["Slow [T]", "slow"], ["Restart", "restart"]]:
		var b := Button.new()
		b.text = spec[0]
		b.focus_mode = Control.FOCUS_NONE
		var o: String = spec[1]
		if o == "restart":
			b.pressed.connect(func() -> void: restart_pressed.emit())
		else:
			b.pressed.connect(func() -> void: order_pressed.emit(o))
		time_row.add_child(b)
	_enemy_list = Label.new()
	_enemy_list.add_theme_color_override("font_color", ENEMY_COLOR.lightened(0.3))
	right_box.add_child(_enemy_list)

	var bottom := _panel(root)
	_bottom = bottom
	var bottom_box := VBoxContainer.new()
	bottom.add_child(bottom_box)
	_cards = HBoxContainer.new()
	_cards.add_theme_constant_override("separation", 8)
	bottom_box.add_child(_cards)
	var orders := HBoxContainer.new()
	orders.alignment = BoxContainer.ALIGNMENT_CENTER
	bottom_box.add_child(orders)
	for spec in [["Hold [H]", "hold"], ["Retreat [R]", "retreat"], ["Line [L]", "line"], ["Column [C]", "column"]]:
		var b := Button.new()
		b.text = spec[0]
		b.focus_mode = Control.FOCUS_NONE
		var o: String = spec[1]
		b.pressed.connect(func() -> void: order_pressed.emit(o))
		orders.add_child(b)
		_order_buttons[o] = b
	var help := Label.new()
	help.text = "Left click: select (Shift adds)   Right click: move, or attack an enemy   Right drag: move and face   WASD: pan   Q/E or middle mouse: rotate   Wheel: zoom"
	help.add_theme_font_size_override("font_size", 13)
	help.add_theme_color_override("font_color", Color(0.85, 0.85, 0.8))
	bottom_box.add_child(help)

	_result = _panel(root)
	_result.visible = false
	var rbox := VBoxContainer.new()
	rbox.alignment = BoxContainer.ALIGNMENT_CENTER
	_result.add_child(rbox)
	_result_text = Label.new()
	_result_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_result_text.add_theme_font_size_override("font_size", 28)
	rbox.add_child(_result_text)
	var again := Button.new()
	again.text = "Play again"
	again.pressed.connect(func() -> void: restart_pressed.emit())
	rbox.add_child(again)


func _process(_delta: float) -> void:
	## Panels are placed by hand each frame: simple and safe with any window size.
	var view := get_viewport().get_visible_rect().size
	_top_right.position = Vector2(view.x - _top_right.size.x - 12, 12)
	_bottom.position = Vector2((view.x - _bottom.size.x) * 0.5, view.y - _bottom.size.y - 12)
	_result.position = (view - _result.size) * 0.5


func _panel(parent: Control) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.08, 0.07, 0.78)
	sb.set_corner_radius_all(6)
	sb.set_content_margin_all(10)
	p.add_theme_stylebox_override("panel", sb)
	parent.add_child(p)
	return p


func setup(sim: BattleSim) -> void:
	for c in _cards.get_children():
		c.queue_free()
	_card_for.clear()
	_result.visible = false
	var i := 1
	for g in sim.groups_of(BattleSim.PLAYER):
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(210, 74)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var grp := g
		b.pressed.connect(func() -> void: card_pressed.emit(grp, Input.is_key_pressed(KEY_SHIFT)))
		b.set_meta("hotkey", i)
		_cards.add_child(b)
		_card_for[g] = b
		i += 1


func refresh(sim: BattleSim, selected: Array[BattleGroup], paused: bool, slow: bool) -> void:
	var mode := "PAUSED" if paused else ("Slow motion" if slow else "Running")
	_status.text = "%s   %s vs %s   %d:%02d" % [mode, sim.team_names[0], sim.team_names[1], int(sim.time) / 60, int(sim.time) % 60]
	for g: BattleGroup in _card_for:
		var b: Button = _card_for[g]
		var ammo := "   Ammo %d" % g.ammo_left() if g.is_ranged() else ""
		b.text = "%d  %s\n%d/%d men   Morale %d%%%s\n%s · %s" % [
			b.get_meta("hotkey"), g.display_name(), g.alive_count(), g.start_size,
			int(100.0 * maxf(g.morale, 0.0) / g.max_morale), ammo, state_text(g), g.formation.capitalize()]
		b.modulate = Color(1.25, 1.2, 0.7) if g in selected else (Color(0.6, 0.6, 0.6) if not g.on_field() else Color.WHITE)
	var lines: Array[String] = [sim.team_names[1] + ":"]
	for g in sim.groups_of(BattleSim.ENEMY):
		lines.append("%s  %d/%d  %s" % [g.display_name(), g.alive_count(), g.start_size, state_text(g)])
	_enemy_list.text = "\n".join(lines)
	if sim.result != "" and not _result.visible:
		_result.visible = true
		var lost := 0
		var killed := 0
		for g in sim.groups:
			if g.team == BattleSim.PLAYER:
				lost += g.start_size - g.survivors()
			else:
				killed += g.start_size - g.survivors()
		_result_text.text = "%s\nEnemies killed: %d   Your losses: %d" % [sim.result.capitalize(), killed, lost]


static func state_text(g: BattleGroup) -> String:
	match g.state:
		"routing":
			return "ROUTING"
		"gone":
			return "Left the field"
		"dead":
			return "Destroyed"
	match g.order:
		"move":
			return "Moving"
		"attack":
			return "Attacking"
		"retreat":
			return "Retreating"
	return "Holding"
