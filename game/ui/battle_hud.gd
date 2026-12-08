class_name BattleHud
extends CanvasLayer
## Battle interface in the Bad North spirit: a banner over each group (men, morale, state),
## time controls at the top, a small order bar only while a group is selected. Built in code.

signal banner_pressed(group: BattleGroup, add: bool)
signal order_pressed(order: String)
signal speed_pressed(mode: String)
signal restart_pressed
signal load_test_pressed
signal ability_pressed(key: String)

const TEAM_COLORS := [Color(0.35, 0.55, 0.95), Color(0.92, 0.35, 0.28)]
const SELECTED_COLOR := Color(1.0, 0.85, 0.3)
const BANNER_LIFT := 3.9
const BAR_WIDTH := 96.0

var _top: PanelContainer
var _help: Label
var _clock: Label
var _speed_buttons: Dictionary = {}
var _orders: PanelContainer
var _orders_title: Label
var _result: PanelContainer
var _result_text: Label
var _banner_layer: Control
var _banners: Dictionary = {}
var _box: Panel
var _stats: PanelContainer
var _stats_grid: GridContainer
var _hint: Label
var _ability_row: HBoxContainer
var _ability_buttons: Dictionary = {}
var _flash: Label
var _flash_until := 0.0
var _load_button: Button


func _ready() -> void:
	layer = 1
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	_banner_layer = Control.new()
	_banner_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_banner_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_banner_layer)

	var title := _outlined_label("Ages %s — Combat prototype" % ProjectSettings.get_setting("application/config/version"), 14)
	title.position = Vector2(14, 10)
	root.add_child(title)

	_top = _panel(root)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	_top.add_child(row)
	_clock = Label.new()
	_clock.custom_minimum_size.x = 96
	_clock.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(_clock)
	var stats_button := Button.new()
	stats_button.text = "Stats  [I]"
	stats_button.focus_mode = Control.FOCUS_NONE
	stats_button.custom_minimum_size = Vector2(90, 34)
	stats_button.pressed.connect(toggle_stats)
	for spec in [["Pause  [Space]", "pause"], ["Slow  [T]", "slow"], ["Normal", "normal"]]:
		var b := Button.new()
		b.text = spec[0]
		b.toggle_mode = true
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(112, 34)
		var m: String = spec[1]
		b.pressed.connect(func() -> void: speed_pressed.emit(m))
		row.add_child(b)
		_speed_buttons[m] = b
	row.add_child(stats_button)
	_load_button = Button.new()
	_load_button.text = "Load test"
	_load_button.focus_mode = Control.FOCUS_NONE
	_load_button.custom_minimum_size = Vector2(90, 34)
	_load_button.pressed.connect(func() -> void: load_test_pressed.emit())
	row.add_child(_load_button)

	_orders = _panel(root)
	var obox := VBoxContainer.new()
	_orders.add_child(obox)
	_orders_title = Label.new()
	_orders_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	obox.add_child(_orders_title)
	var orow := HBoxContainer.new()
	orow.alignment = BoxContainer.ALIGNMENT_CENTER
	obox.add_child(orow)
	_ability_row = HBoxContainer.new()
	_ability_row.alignment = BoxContainer.ALIGNMENT_CENTER
	obox.add_child(_ability_row)
	for spec in [["Defend [H]", "defend"], ["Retreat [R]", "retreat"], ["Line [L]", "line"], ["Column [C]", "column"], ["Split [X]", "split"], ["Rank", "rank"]]:
		var b := Button.new()
		b.text = spec[0]
		b.focus_mode = Control.FOCUS_NONE
		var o: String = spec[1]
		b.pressed.connect(func() -> void: order_pressed.emit(o))
		orow.add_child(b)
	_hint = Label.new()
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.add_theme_font_size_override("font_size", 12)
	_hint.add_theme_color_override("font_color", Color(0.8, 0.8, 0.75))
	obox.add_child(_hint)

	_flash = _outlined_label("", 18)
	_flash.add_theme_color_override("font_color", Color(1, 0.85, 0.4))
	_flash.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(_flash)

	_stats = _panel(root)
	_stats.visible = false
	var sbox := VBoxContainer.new()
	_stats.add_child(sbox)
	var stitle := Label.new()
	stitle.text = "Troops in this battle"
	sbox.add_child(stitle)
	_stats_grid = GridContainer.new()
	_stats_grid.columns = 9
	_stats_grid.add_theme_constant_override("h_separation", 14)
	sbox.add_child(_stats_grid)

	_help = _outlined_label("Click a soldier or banner to pick his group, drag a box to pick soldiers (Shift adds) · WASD pan · Q/E or middle mouse rotate · wheel zoom", 12)
	_help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root.add_child(_help)

	_box = Panel.new()
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box_style := StyleBoxFlat.new()
	box_style.bg_color = Color(1, 0.9, 0.4, 0.08)
	box_style.border_color = Color(1, 0.9, 0.4, 0.9)
	box_style.set_border_width_all(1)
	_box.add_theme_stylebox_override("panel", box_style)
	_box.visible = false
	root.add_child(_box)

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


func _outlined_label(text: String, size: int) -> Label:
	var l := Label.new()
	l.text = text
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", Color(1, 1, 1, 0.8))
	l.add_theme_constant_override("outline_size", 2)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
	return l


func _panel(parent: Control) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.08, 0.07, 0.78)
	sb.set_corner_radius_all(6)
	sb.set_content_margin_all(8)
	p.add_theme_stylebox_override("panel", sb)
	parent.add_child(p)
	return p


func flash(text: String) -> void:
	## A short message above the order bar (why an ability cannot be used, and so on).
	_flash.text = text
	_flash_until = Time.get_ticks_msec() / 1000.0 + 2.5


func _refresh_abilities(sim: BattleSim, selected: Array[BattleGroup], armed_key: String) -> void:
	## One button per ability key the selection has, with its cooldown.
	var wanted: Dictionary = {}
	for g in selected:
		for a in sim.abilities_of(g):
			var key := String(a.get("key", "F"))
			var left := sim.cooldown_left(g, a["id"])
			var label := "%s [%s]" % [a["name"], key]
			if a["id"] == "shield_wall" and g.shield_wall:
				label = "Break Shield Wall [%s]" % key
			if left > 0.0:
				label += "  %ds" % ceili(left)
			if not wanted.has(key) or left < float(wanted[key][1]):
				wanted[key] = [label, left, String(a.get("text", ""))]
	for key: String in _ability_buttons.keys():
		if not wanted.has(key):
			(_ability_buttons[key] as Button).queue_free()
			_ability_buttons.erase(key)
	var keys := wanted.keys()
	keys.sort()
	for key: String in keys:
		if not _ability_buttons.has(key):
			var b := Button.new()
			b.focus_mode = Control.FOCUS_NONE
			var k := key
			b.pressed.connect(func() -> void: ability_pressed.emit(k))
			b.add_theme_color_override("font_color", Color(1, 0.88, 0.5))
			_ability_row.add_child(b)
			_ability_buttons[key] = b
		var btn: Button = _ability_buttons[key]
		btn.text = wanted[key][0]
		btn.tooltip_text = wanted[key][2]
		btn.disabled = float(wanted[key][1]) > 0.0
		btn.modulate = Color(1.3, 1.2, 0.6) if armed_key == key else Color.WHITE
	_ability_row.visible = not wanted.is_empty()


func toggle_stats() -> void:
	_stats.visible = not _stats.visible


func _fill_stats(sim: BattleSim) -> void:
	for c in _stats_grid.get_children():
		c.queue_free()
	var head := ["Unit", "Side", "HP", "Damage", "Blow (s)", "Range (m)", "Walk (m/s)", "Morale", "Ammo"]
	var rows: Array = [head]
	var seen := {}
	for g in sim.groups:
		var key := "%s%d" % [g.unit.get("id", ""), g.team]
		if seen.has(key):
			continue
		seen[key] = true
		var u := g.unit
		rows.append([g.display_name(), "Yours" if g.team == BattleSim.PLAYER else "Enemy", u.get("hp", 0),
			u.get("damage", 0), u.get("attack_time", 0), u.get("range", 0),
			"%.1f" % (float(u.get("speed", 3)) * float(sim.rules.get("walk_mult", 0.6))), u.get("morale", 0),
			u.get("ammo", "-")])
	for r in rows.size():
		for cell in rows[r]:
			var l := Label.new()
			l.text = _num(cell)
			l.add_theme_font_size_override("font_size", 13)
			if r == 0:
				l.add_theme_color_override("font_color", Color(1, 0.9, 0.5))
			_stats_grid.add_child(l)


static func _num(v: Variant) -> String:
	## 100.0 -> "100", 1.2 -> "1.2"; text stays text.
	if typeof(v) == TYPE_FLOAT and is_equal_approx(v, round(v)):
		return str(int(v))
	return str(v)


func setup(sim: BattleSim) -> void:
	for b: Dictionary in _banners.values():
		(b["root"] as Control).queue_free()
	_banners.clear()
	_result.visible = false
	for g in sim.groups:
		_banners[g] = _make_banner(g)
	_fill_stats(sim)


func add_group(g: BattleGroup) -> void:
	## A group that appears mid-battle (a split, later reinforcements).
	if not _banners.has(g):
		_banners[g] = _make_banner(g)


func rebuild_group(g: BattleGroup) -> void:
	## New banner for a group whose size changed (after a split).
	if _banners.has(g):
		(_banners[g]["root"] as Control).queue_free()
	_banners[g] = _make_banner(g)


func set_box(rect: Rect2) -> void:
	## The selection box while dragging; an empty rect hides it.
	_box.visible = rect.size != Vector2.ZERO
	_box.position = rect.position
	_box.size = rect.size


func _make_banner(g: BattleGroup) -> Dictionary:
	var col: Color = TEAM_COLORS[g.team]
	var root := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.06, 0.05, 0.72)
	sb.border_color = col
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(4)
	sb.set_content_margin_all(4)
	root.add_theme_stylebox_override("panel", sb)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	root.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var grp := g
	root.gui_input.connect(func(e: InputEvent) -> void:
		var mb := e as InputEventMouseButton
		if mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			banner_pressed.emit(grp, mb.shift_pressed)
			root.accept_event())
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 2)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(box)
	var name_label := Label.new()
	var rank_name := String(g.rank).capitalize()
	name_label.text = g.display_name() if g.rank == "recruit" else "%s %s" % [rank_name, g.display_name()]
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name_label.add_theme_font_size_override("font_size", 12)
	name_label.add_theme_color_override("font_color", col.lightened(0.5))
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(name_label)
	var pips := HBoxContainer.new()
	pips.alignment = BoxContainer.ALIGNMENT_CENTER
	pips.add_theme_constant_override("separation", 3)
	pips.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(pips)
	var pip_rects: Array[ColorRect] = []
	for i in g.start_size:
		var r := ColorRect.new()
		r.custom_minimum_size = Vector2(8, 8)
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pips.add_child(r)
		pip_rects.append(r)
	var bar_bg := ColorRect.new()
	bar_bg.custom_minimum_size = Vector2(BAR_WIDTH, 6)
	bar_bg.color = Color(0.15, 0.15, 0.15)
	bar_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(bar_bg)
	var bar := ColorRect.new()
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.size = Vector2(BAR_WIDTH, 6)
	bar_bg.add_child(bar)
	var state := Label.new()
	state.mouse_filter = Control.MOUSE_FILTER_IGNORE
	state.add_theme_font_size_override("font_size", 11)
	state.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(state)
	_banner_layer.add_child(root)
	return {"root": root, "style": sb, "pips": pip_rects, "bar": bar, "state": state}


func _process(_delta: float) -> void:
	## Panels are placed by hand each frame: simple and safe with any window size.
	var view := get_viewport().get_visible_rect().size
	_top.position = Vector2((view.x - _top.size.x) * 0.5, 10)
	_orders.position = Vector2((view.x - _orders.size.x) * 0.5, view.y - _orders.size.y - 12)
	_result.position = (view - _result.size) * 0.5
	_stats.position = Vector2(view.x - _stats.size.x - 12, 60)
	_flash.visible = Time.get_ticks_msec() / 1000.0 < _flash_until
	_flash.position = Vector2((view.x - _flash.size.x) * 0.5, view.y - _orders.size.y - 60)
	_help.position = Vector2(14, 32)
	_help.size.x = minf(_top.position.x - 30, 520)


func refresh(sim: BattleSim, selected: Array[BattleGroup], speed_mode: String, camera: Camera3D, draw_mode := "", second_point := false, armed_key := "") -> void:
	_clock.text = "%d:%02d  %d fps" % [int(sim.time) / 60, int(sim.time) % 60, Engine.get_frames_per_second()]
	_load_button.text = "Load test" if sim.groups.size() < 16 else "Small battle"
	for m: String in _speed_buttons:
		(_speed_buttons[m] as Button).set_pressed_no_signal(m == speed_mode)
	_orders.visible = not selected.is_empty() and sim.result == ""
	if _orders.visible:
		var names: Array[String] = []
		for g in selected:
			names.append(g.display_name())
		_orders_title.text = ", ".join(names)
		_refresh_abilities(sim, selected, armed_key)
		if armed_key != "":
			_hint.text = "Click an enemy to use the ability · Esc or right click cancels"
		elif draw_mode != "":
			_hint.text = "%s: click the %s point · Esc or right click cancels" % [draw_mode.capitalize(), "second" if second_point else "first"]
		else:
			_hint.text = "Click the ground to move · click an enemy to attack · F/G abilities · Defend stands firm and braces · right click deselects"
	for g: BattleGroup in _banners:
		_update_banner(sim, g, _banners[g], g in selected, camera)
	if sim.result != "" and not _result.visible:
		_result.visible = true
		var lost: int = sim.losses[BattleSim.PLAYER]
		var killed: int = sim.losses[BattleSim.ENEMY]
		_result_text.text = "%s\nEnemies killed: %d   Your losses: %d" % [sim.result.capitalize(), killed, lost]


func _update_banner(sim: BattleSim, g: BattleGroup, b: Dictionary, is_selected: bool, camera: Camera3D) -> void:
	var root: Control = b["root"]
	if not g.on_field() or camera == null:
		root.visible = false
		return
	var c := g.centroid()
	var world := Vector3(c.x, sim.terrain.height(c) + BANNER_LIFT, c.y)
	if camera.is_position_behind(world):
		root.visible = false
		return
	root.visible = true
	var screen := camera.unproject_position(world)
	root.position = (screen - Vector2(root.size.x * 0.5, root.size.y)).round()
	var sb: StyleBoxFlat = b["style"]
	sb.border_color = SELECTED_COLOR if is_selected else TEAM_COLORS[g.team]
	sb.set_border_width_all(3 if is_selected else 2)
	var pips: Array[ColorRect] = b["pips"]
	var alive := g.alive_count()
	for i in pips.size():
		pips[i].color = Color(0.92, 0.9, 0.82) if i < alive else Color(0.25, 0.22, 0.2)
	var waver := sim.is_wavering(g)
	var bar: ColorRect = b["bar"]
	bar.size = Vector2(BAR_WIDTH * clampf(g.morale / g.max_morale, 0.0, 1.0), 6)
	bar.color = Color(0.4, 0.8, 0.35)
	if waver:
		bar.color = Color(0.95, 0.7, 0.2)
	if g.state == "routing":
		bar.color = Color(0.9, 0.25, 0.2)
	var state: Label = b["state"]
	var text := state_text(sim, g)
	state.text = text
	state.visible = text != ""
	var tcol := Color(0.85, 0.85, 0.8)
	if waver:
		tcol = Color(0.95, 0.7, 0.2)
	if g.state == "routing":
		tcol = Color(1, 0.4, 0.3)
	state.add_theme_color_override("font_color", tcol)


static func state_text(sim: BattleSim, g: BattleGroup) -> String:
	## Short state under a banner; empty when the group just holds.
	if g.state == "routing":
		return "ROUTING"
	var parts: Array[String] = []
	if sim.is_wavering(g):
		parts.append("Wavering")
	if g.charging:
		parts.append("Charging")
	elif g.shield_wall:
		parts.append("Shield Wall")
	elif g.stance == "defensive":
		parts.append("Defending")
	elif g.order == "hold":
		parts.append("Holding")
	elif g.order == "move":
		parts.append("Moving")
	elif g.order == "retreat":
		parts.append("Retreating")
	if g.is_ranged() and g.ammo_left() == 0:
		parts.append("No ammo")
	if sim.time < g.aimed_until:
		parts.append("Aimed")
	return " · ".join(parts)
