class_name BattleHud
extends CanvasLayer
## Battle interface in the Bad North spirit: a banner over each group, a time bar at the top and,
## while troops are selected, a bottom bar of round buttons (orders and abilities, each with its key).
## Before the fight: the army setup screen and the deployment bar with Start battle. Built in code.

signal banner_pressed(group: BattleGroup, add: bool)
signal order_pressed(order: String)
signal speed_pressed(mode: String)
signal restart_pressed
signal ability_pressed(key: String)
signal start_pressed
signal armies_chosen(armies: Array, map_file: String, options: Dictionary)
signal save_requested(title: String)

const TEAM_COLORS := [Color(0.35, 0.55, 0.95), Color(0.92, 0.35, 0.28)]
const SELECTED_COLOR := Color(1.0, 0.85, 0.3)
const GOLD := Color(0.93, 0.71, 0.52)
const ABILITY_ACCENT := Color(1.0, 0.6, 0.3)
const BANNER_LIFT := 3.0
const BAR_WIDTH := 96.0
const MARKER_BAR := 30.0
const ORDERS := [
	["defend", "H", "Defend", "Stand firm and brace: much stronger against charges, never chases."],
	["retreat", "R", "Retreat", "Leave the field by your own edge. Groups never break and run: this is the only way to save the survivors."],
	["line", "L", "Line", "Click two points on the ground to draw a line."],
	["column", "C", "Column", "Click two points for a column: narrow, good for fords and paths."],
	["advance", "Z", "Advance / Stop", "The selected groups walk slowly forward together, keeping the line; missile troops shoot as they go. Each group stops when it meets the enemy. Press again to halt. With nothing selected, Z moves your whole army."],
	["flank", "B", "Flank", "Then click an enemy: go wide round its side and hit it from the flank or the rear. A group struck from two sides fights much worse."],
	["split", "X", "Split", "Split the group in two."],
	["rank", "K", "Rank (test)", "Prototype only: change rank Recruit > Veteran > Elite."],
]
const ABILITY_KEYS := ["F", "G", "V"]

var _root: Control
var _top: PanelContainer
var _help: Label
var _clock: Label
var _phase_label: Label
var _speed_buttons: Dictionary = {}
var _bar: PanelContainer
var _unit_name: Label
var _unit_info: Label
var _unit_morale: ColorRect
var _order_buttons: Dictionary = {}
var _ability_buttons: Dictionary = {}
var _ability_box: HBoxContainer
var _ability_sep: Control
var _hint: Label
var _deploy: PanelContainer
var _result: PanelContainer
var _result_text: Label
var _banner_layer: Control
var _banners: Dictionary = {}
var _box: Panel
var _stats: PanelContainer
var _stats_grid: GridContainer
var _flash: Label
var _flash_until := 0.0
var _setup: SetupScreen
var music: MusicPlayer
var _music_btn: Button
var _backdrop: TextureRect
var _advance_all: RoundButton


func _ready() -> void:
	layer = 1
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = _make_theme()
	add_child(_root)
	var root := _root
	_banner_layer = Control.new()
	_banner_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_banner_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_banner_layer)

	var title := _outlined_label("Strata %s · Battle simulator" % ProjectSettings.get_setting("application/config/version"), 13)
	title.position = Vector2(14, 10)
	root.add_child(title)
	_help = _outlined_label("Click a soldier or banner to pick his group · drag a box to pick soldiers (Shift adds) · 1-8 pick groups\nWASD pan · Q/E or middle mouse rotate · wheel zoom", 12)
	root.add_child(_help)

	# Top: the time bar.
	_top = _panel(root, 26)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	_top.add_child(row)
	var clock_box := VBoxContainer.new()
	clock_box.add_theme_constant_override("separation", -2)
	clock_box.alignment = BoxContainer.ALIGNMENT_CENTER
	clock_box.custom_minimum_size.x = 92
	row.add_child(clock_box)
	_clock = Label.new()
	_clock.add_theme_font_size_override("font_size", 20)
	_clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	clock_box.add_child(_clock)
	_phase_label = Label.new()
	_phase_label.add_theme_font_size_override("font_size", 11)
	_phase_label.add_theme_color_override("font_color", Color(0.88, 0.75, 0.64))
	_phase_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	clock_box.add_child(_phase_label)
	for spec in [["pause", "pause", "Spc", "Pause (Space bar)"], ["slow", "slow", "T", "Slow motion"], ["normal", "normal", "", "Normal speed"]]:
		var b := _round(spec[1], spec[2], "%s%s" % [spec[3], "  [%s]" % spec[2] if spec[2] != "" else ""], 42)
		var m: String = spec[0]
		b.pressed.connect(func() -> void: speed_pressed.emit(m))
		row.add_child(b)
		_speed_buttons[m] = b
	row.add_child(_vsep())
	var stats := _round("stats", "I", "Troop stats  [I]", 42)
	stats.pressed.connect(toggle_stats)
	row.add_child(stats)
	_advance_all = _round("advance", "Z", "General advance  [Z]\nYour whole army walks forward in formation. Press again to halt.", 42)
	_advance_all.pressed.connect(func() -> void: order_pressed.emit("advance_all"))
	row.add_child(_advance_all)
	var armies := _round("armies", "", "Choose the armies (new battle)", 42)
	armies.pressed.connect(show_setup)
	row.add_child(armies)

	# Bottom: the order bar.
	_bar = _panel(root, 30)
	var bar_box := VBoxContainer.new()
	bar_box.add_theme_constant_override("separation", 4)
	_bar.add_child(bar_box)
	var brow := HBoxContainer.new()
	brow.add_theme_constant_override("separation", 10)
	bar_box.add_child(brow)
	var card := VBoxContainer.new()
	card.custom_minimum_size.x = 150
	card.alignment = BoxContainer.ALIGNMENT_CENTER
	card.add_theme_constant_override("separation", 3)
	brow.add_child(card)
	_unit_name = Label.new()
	_unit_name.add_theme_font_size_override("font_size", 16)
	_unit_name.add_theme_color_override("font_color", GOLD)
	_unit_name.clip_text = true
	_unit_name.custom_minimum_size.x = 150
	card.add_child(_unit_name)
	_unit_info = Label.new()
	_unit_info.add_theme_font_size_override("font_size", 12)
	_unit_info.add_theme_color_override("font_color", Color(0.95, 0.85, 0.76))
	card.add_child(_unit_info)
	var mbg := ColorRect.new()
	mbg.color = Color(0.2, 0.18, 0.16)
	mbg.custom_minimum_size = Vector2(130, 6)
	card.add_child(mbg)
	_unit_morale = ColorRect.new()
	_unit_morale.size = Vector2(130, 6)
	mbg.add_child(_unit_morale)
	brow.add_child(_vsep())
	for o in ORDERS:
		var b := _round(o[0], o[1], "%s  [%s]\n%s" % [o[2], o[1], o[3]])
		var id: String = o[0]
		b.pressed.connect(func() -> void: order_pressed.emit(id))
		brow.add_child(b)
		_order_buttons[id] = b
	_ability_sep = _vsep()
	brow.add_child(_ability_sep)
	_ability_box = HBoxContainer.new()
	_ability_box.add_theme_constant_override("separation", 10)
	brow.add_child(_ability_box)
	for k: String in ABILITY_KEYS:
		var b := _round("", k, "")
		b.accent = ABILITY_ACCENT
		b.pressed.connect(func() -> void: ability_pressed.emit(k))
		_ability_box.add_child(b)
		_ability_buttons[k] = b
	_hint = Label.new()
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.add_theme_font_size_override("font_size", 12)
	_hint.add_theme_color_override("font_color", Color(0.78, 0.75, 0.68))
	bar_box.add_child(_hint)

	# Deployment: Start battle.
	_deploy = _panel(root, 16)
	var dbox := VBoxContainer.new()
	dbox.add_theme_constant_override("separation", 6)
	_deploy.add_child(dbox)
	var dtitle := Label.new()
	dtitle.text = "DEPLOYMENT"
	dtitle.add_theme_font_size_override("font_size", 18)
	dtitle.add_theme_color_override("font_color", GOLD)
	dtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dbox.add_child(dtitle)
	var dtext := Label.new()
	dtext.text = "Form up south of the blue line. You can also pick and place the enemy, north of the red line."
	dtext.add_theme_font_size_override("font_size", 13)
	dtext.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dbox.add_child(dtext)
	var start := Button.new()
	start.text = "Start battle   [Enter]"
	start.focus_mode = Control.FOCUS_NONE
	start.custom_minimum_size = Vector2(260, 46)
	start.add_theme_font_size_override("font_size", 19)
	start.add_theme_color_override("font_color", Color(1, 0.92, 0.6))
	start.pressed.connect(func() -> void: start_pressed.emit())
	dbox.add_child(start)
	# Sandbox: keep this set-up (both armies as placed) as a scenario of your own.
	var srow := HBoxContainer.new()
	srow.alignment = BoxContainer.ALIGNMENT_CENTER
	srow.add_theme_constant_override("separation", 6)
	dbox.add_child(srow)
	var sname := LineEdit.new()
	sname.placeholder_text = "Name this battle…"
	sname.custom_minimum_size = Vector2(200, 30)
	sname.max_length = 40
	srow.add_child(sname)
	var save := Button.new()
	save.text = "Save battle"
	save.focus_mode = Control.FOCUS_NONE
	save.tooltip_text = "Keep both armies as they stand now, with this map and enemy behaviour.\nIt appears under Scenarios > Your battles."
	var do_save := func() -> void:
		if sname.text.strip_edges() != "":
			save_requested.emit(sname.text.strip_edges())
			sname.release_focus()
	save.pressed.connect(do_save)
	sname.text_submitted.connect(func(_t: String) -> void: do_save.call())
	srow.add_child(save)

	_flash = _outlined_label("", 18)
	_flash.add_theme_color_override("font_color", Color(1, 0.85, 0.4))
	_flash.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(_flash)

	_stats = _panel(root, 10)
	_stats.visible = false
	var sbox := VBoxContainer.new()
	_stats.add_child(sbox)
	var stitle := Label.new()
	stitle.text = "Troops in this battle"
	stitle.add_theme_color_override("font_color", GOLD)
	sbox.add_child(stitle)
	_stats_grid = GridContainer.new()
	_stats_grid.columns = 9
	_stats_grid.add_theme_constant_override("h_separation", 14)
	sbox.add_child(_stats_grid)

	_box = Panel.new()
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box_style := StyleBoxFlat.new()
	box_style.bg_color = Color(1, 0.9, 0.4, 0.08)
	box_style.border_color = Color(1, 0.9, 0.4, 0.9)
	box_style.set_border_width_all(1)
	_box.add_theme_stylebox_override("panel", box_style)
	_box.visible = false
	root.add_child(_box)

	_result = _panel(root, 22)
	_result.visible = false
	var rbox := VBoxContainer.new()
	rbox.alignment = BoxContainer.ALIGNMENT_CENTER
	rbox.add_theme_constant_override("separation", 10)
	_result.add_child(rbox)
	_result_text = Label.new()
	_result_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_result_text.add_theme_font_size_override("font_size", 28)
	rbox.add_child(_result_text)
	var rrow := HBoxContainer.new()
	rrow.alignment = BoxContainer.ALIGNMENT_CENTER
	rrow.add_theme_constant_override("separation", 10)
	rbox.add_child(rrow)
	var again := Button.new()
	again.text = "Play again"
	again.custom_minimum_size = Vector2(150, 40)
	again.pressed.connect(func() -> void: restart_pressed.emit())
	rrow.add_child(again)
	var change := Button.new()
	change.text = "Change armies"
	change.custom_minimum_size = Vector2(150, 40)
	change.pressed.connect(show_setup)
	rrow.add_child(change)

	# Behind the setup screen: the sunset banner, dimmed, over the whole window.
	_backdrop = TextureRect.new()
	_backdrop.texture = load("res://assets/ui/strata_backdrop.jpg")
	_backdrop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_backdrop.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_backdrop.modulate = Color(0.92, 0.92, 0.92)
	_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	_backdrop.visible = false
	root.add_child(_backdrop)
	_setup = SetupScreen.new()
	_setup.visible = false
	root.add_child(_setup)
	_setup.fight.connect(func(a: Array, m: String, o: Dictionary) -> void:
		_setup.visible = false
		armies_chosen.emit(a, m, o))
	_setup.closed.connect(func() -> void: _setup.visible = false)

	# Music on/off, top right, over everything (menus too). [N] toggles it.
	music = MusicPlayer.new()
	music.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(music)
	_music_btn = Button.new()
	_music_btn.focus_mode = Control.FOCUS_NONE
	_music_btn.custom_minimum_size = Vector2(118, 34)
	_music_btn.tooltip_text = "Music on or off  [N]"
	_music_btn.pressed.connect(toggle_music)
	root.add_child(_music_btn)
	_music_label()


func build_setup(roster: Array, maps: Array = []) -> void:
	_setup.build(roster, maps)


func refresh_scenarios() -> void:
	_setup.load_user_battles()


func show_setup() -> void:
	_result.visible = false
	_setup.load_user_battles()
	_setup.visible = true


func setup_visible() -> bool:
	return _setup.visible


func _make_theme() -> Theme:
	var t := Theme.new()
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.22, 0.12, 0.11, 0.92)
	normal.border_color = Color(0.93, 0.71, 0.52, 0.55)
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(6)
	normal.set_content_margin_all(8)
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color(0.36, 0.19, 0.16, 0.95)
	hover.border_color = GOLD
	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = Color(0.55, 0.27, 0.2)
	pressed.border_color = GOLD
	for type in ["Button", "OptionButton"]:
		t.set_stylebox("normal", type, normal)
		t.set_stylebox("hover", type, hover)
		t.set_stylebox("pressed", type, pressed)
		t.set_stylebox("focus", type, StyleBoxEmpty.new())
		t.set_color("font_color", type, Color(0.98, 0.91, 0.82))
		t.set_color("font_hover_color", type, Color(1, 0.95, 0.75))
	var edit := normal.duplicate() as StyleBoxFlat
	edit.bg_color = Color(0.1, 0.05, 0.05, 0.85)
	edit.set_content_margin_all(4)
	t.set_stylebox("normal", "LineEdit", edit)
	t.set_stylebox("focus", "LineEdit", edit)
	var tip := StyleBoxFlat.new()
	tip.bg_color = Color(0.15, 0.08, 0.08, 0.96)
	tip.border_color = GOLD
	tip.set_border_width_all(1)
	tip.set_corner_radius_all(6)
	tip.set_content_margin_all(10)
	t.set_stylebox("panel", "TooltipPanel", tip)
	t.set_color("font_color", "TooltipLabel", Color(0.98, 0.91, 0.82))
	t.set_font_size("font_size", "TooltipLabel", 14)
	t.set_color("font_color", "Label", Color(0.98, 0.91, 0.82))
	return t


func _round(icon: String, key: String, tip: String, diameter := 56.0) -> RoundButton:
	var b := RoundButton.new()
	b.icon = icon
	b.key = key
	b.diameter = diameter
	b.tooltip_text = tip
	return b


func _vsep() -> Control:
	var c := ColorRect.new()
	c.color = Color(0.93, 0.71, 0.52, 0.25)
	c.custom_minimum_size = Vector2(1, 50)
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return c


func _outlined_label(text: String, size: int) -> Label:
	var l := Label.new()
	l.text = text
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", Color(1, 1, 1, 0.8))
	l.add_theme_constant_override("outline_size", 3)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
	return l


func _panel(parent: Control, radius := 8) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.15, 0.08, 0.08, 0.84)
	sb.border_color = Color(0.93, 0.71, 0.52, 0.35)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 16
	sb.content_margin_right = 16
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	sb.shadow_color = Color(0, 0, 0, 0.35)
	sb.shadow_size = 6
	p.add_theme_stylebox_override("panel", sb)
	parent.add_child(p)
	return p


func flash(text: String) -> void:
	## A short message above the order bar (why an ability cannot be used, and so on).
	_flash.text = text
	_flash_until = Time.get_ticks_msec() / 1000.0 + 2.5


func _refresh_abilities(sim: BattleSim, selected: Array[BattleGroup], armed_key: String) -> void:
	## One round button per key (F, G, V) with the ability the selection has there.
	var any := false
	for key: String in ABILITY_KEYS:
		var best: Dictionary = {}
		var best_g: BattleGroup = null
		for g in selected:
			for a in sim.abilities_all(g):
				if a["key"] != key:
					continue
				var unlocked := RANKS_ORDER.find(String(a["rank"])) <= RANKS_ORDER.find(g.rank)
				if best.is_empty() or (unlocked and not best.get("_unlocked", false)) \
						or (unlocked and sim.cooldown_left(g, a["id"]) < sim.cooldown_left(best_g, best["id"])):
					best = a
					best["_unlocked"] = unlocked
					best_g = g
		var b: RoundButton = _ability_buttons[key]
		b.visible = not best.is_empty()
		if best.is_empty():
			continue
		any = true
		var unlocked: bool = best["_unlocked"]
		var left := sim.cooldown_left(best_g, best["id"]) if unlocked else 0.0
		var cd := float(best.get("cooldown", 10))
		var on: bool = armed_key == key or (best["id"] == "shield_wall" and best_g.shield_wall) \
			or (best["id"] == "aimed_shot" and sim.time < best_g.aimed_until) \
			or (best["id"] == "rapid_fire" and sim.time < best_g.rapid_until) \
			or (best["id"] == "hide" and sim.is_hidden(best_g))
		var why := sim.can_use(best_g, best["id"]) if unlocked else ""
		var blocked := unlocked and why != "" and not why.begins_with("Ready in") and not why.begins_with("Pick") and not why.begins_with("Too far")
		if b.icon != String(best.get("icon", best["id"])):
			b.icon = String(best.get("icon", best["id"]))
			b.queue_redraw()
		var name := String(best["name"])
		if best["id"] == "shield_wall" and best_g.shield_wall:
			name = "Break Shield Wall"
		var tip := "%s  [%s]\n%s\nCooldown %d s" % [name, key, best.get("text", ""), int(cd)]
		if not unlocked:
			tip += "\nUnlocks at %s rank" % String(best["rank"]).capitalize()
		elif why != "":
			tip += "\n" + why
		b.tooltip_text = tip
		b.set_state(clampf(left / cd, 0.0, 1.0), "%d" % ceili(left) if left > 0.0 else "", on, blocked, not unlocked)
	_ability_box.visible = any
	_ability_sep.visible = any


const RANKS_ORDER := ["recruit", "veteran", "elite"]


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
	## A small marker over each group: men left and a morale bar. Name and state show when the group
	## is selected or under the mouse, or when something is wrong (wavering, flanked, routing).
	var col: Color = TEAM_COLORS[g.team]
	var root := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.06, 0.05, 0.55)
	sb.border_color = col
	sb.set_border_width_all(1)
	sb.border_width_left = 4
	sb.set_corner_radius_all(3)
	sb.content_margin_left = 6
	sb.content_margin_right = 5
	sb.content_margin_top = 1
	sb.content_margin_bottom = 2
	root.add_theme_stylebox_override("panel", sb)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	root.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var grp := g
	var rec := {}
	root.gui_input.connect(func(e: InputEvent) -> void:
		var mb := e as InputEventMouseButton
		if mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			banner_pressed.emit(grp, mb.shift_pressed)
			root.accept_event())
	root.mouse_entered.connect(func() -> void: rec["hover"] = true)
	root.mouse_exited.connect(func() -> void: rec["hover"] = false)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 1)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(box)
	var name_label := Label.new()
	var rank_name := String(g.rank).capitalize()
	name_label.text = g.display_name() if g.rank == "recruit" else "%s %s" % [rank_name, g.display_name()]
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name_label.add_theme_font_size_override("font_size", 11)
	name_label.add_theme_color_override("font_color", col.lightened(0.55))
	box.add_child(name_label)
	var count := Label.new()
	count.mouse_filter = Control.MOUSE_FILTER_IGNORE
	count.add_theme_font_size_override("font_size", 12)
	count.add_theme_color_override("font_color", Color(0.95, 0.93, 0.86))
	count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(count)
	var bar_bg := ColorRect.new()
	bar_bg.custom_minimum_size = Vector2(MARKER_BAR, 3)
	bar_bg.color = Color(0.15, 0.15, 0.15, 0.8)
	bar_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(bar_bg)
	var bar := ColorRect.new()
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.size = Vector2(MARKER_BAR, 3)
	bar_bg.add_child(bar)
	var state := Label.new()
	state.mouse_filter = Control.MOUSE_FILTER_IGNORE
	state.add_theme_font_size_override("font_size", 10)
	box.add_child(state)
	_banner_layer.add_child(root)
	rec.merge({"root": root, "style": sb, "count": count, "bar": bar, "state": state, "name": name_label, "hover": false})
	return rec


func toggle_music() -> void:
	music.toggle()
	_music_label()


func _music_label() -> void:
	_music_btn.text = "♪  Music: Off" if music.muted else "♪  Music: On"


func _process(_delta: float) -> void:
	## Panels are placed by hand each frame: simple and safe with any window size.
	var view := get_viewport().get_visible_rect().size
	_music_btn.position = Vector2(view.x - _music_btn.size.x - 12, 12)
	_top.position = Vector2((view.x - _top.size.x) * 0.5, 10)
	_bar.position = Vector2((view.x - _bar.size.x) * 0.5, view.y - _bar.size.y - 14)
	_deploy.position = Vector2((view.x - _deploy.size.x) * 0.5, view.y - _deploy.size.y - 14 - (_bar.size.y + 12 if _bar.visible else 0.0))
	_result.position = (view - _result.size) * 0.5
	_setup.position = (view - _setup.size) * 0.5
	_stats.position = Vector2(view.x - _stats.size.x - 12, 80)
	_flash.visible = Time.get_ticks_msec() / 1000.0 < _flash_until
	var above := _deploy.position.y if _deploy.visible else (_bar.position.y if _bar.visible else view.y - 20)
	_flash.position = Vector2((view.x - _flash.size.x) * 0.5, above - 34)
	_help.position = Vector2(14, 30)


func refresh(sim: BattleSim, selected: Array[BattleGroup], speed_mode: String, camera: Camera3D, draw_mode := "", second_point := false, armed_key := "") -> void:
	var deploying := sim.phase == "deploy"
	_clock.text = "--:--" if deploying else "%d:%02d" % [int(sim.time) / 60, int(sim.time) % 60]
	_phase_label.text = ("Deployment" if deploying else "Battle") + "  ·  %d fps" % Engine.get_frames_per_second()
	for m: String in _speed_buttons:
		(_speed_buttons[m] as RoundButton).set_state(0.0, "", m == speed_mode, false)
	var any_adv := false
	for g in sim.groups_of(BattleSim.PLAYER):
		any_adv = any_adv or g.order == "advance"
	_advance_all.set_state(0.0, "", any_adv, deploying)
	_backdrop.visible = _setup.visible
	_deploy.visible = deploying and not _setup.visible
	_bar.visible = not selected.is_empty() and sim.result == "" and not _setup.visible
	if _bar.visible:
		_refresh_card(sim, selected)
		var all_def := true
		for g in selected:
			all_def = all_def and g.stance == "defensive"
		for id: String in _order_buttons:
			var b: RoundButton = _order_buttons[id]
			var adv := false
			for g in selected:
				adv = adv or g.order == "advance"
			var on: bool = (id == "defend" and all_def) or id == draw_mode or (id == "flank" and armed_key == "FLANK") or (id == "advance" and adv)
			b.set_state(0.0, "", on, deploying and (id == "retreat" or id == "flank" or id == "advance"))
		_refresh_abilities(sim, selected, armed_key)
		if armed_key == "FLANK":
			_hint.text = "Click the enemy group to go round  ·  Esc or right click cancels"
		elif armed_key != "":
			_hint.text = "Click an enemy to use the ability  ·  Esc or right click cancels"
		elif draw_mode != "":
			_hint.text = "%s: click the %s point  ·  Esc or right click cancels" % [draw_mode.capitalize(), "second" if second_point else "first"]
		elif deploying and selected[0].team == BattleSim.ENEMY:
			_hint.text = "Placing ENEMY troops (north of the red line)  ·  they hold or attack from here when the battle starts"
		elif deploying:
			_hint.text = "Click the ground to place them  ·  L / C to draw a line or column  ·  right click deselects"
		else:
			_hint.text = "Click the ground to move  ·  click an enemy to attack  ·  right click deselects"
	for g: BattleGroup in _banners:
		_update_banner(sim, g, _banners[g], g in selected, camera)
	if sim.result != "" and not _result.visible and not _setup.visible:
		_result.visible = true
		var lost: int = sim.losses[BattleSim.PLAYER]
		var killed: int = sim.losses[BattleSim.ENEMY]
		_result_text.text = "%s\nEnemies killed: %d   Your losses: %d" % [sim.result.capitalize(), killed, lost]


func _refresh_card(sim: BattleSim, selected: Array[BattleGroup]) -> void:
	var men := 0
	var start := 0
	var morale := 0.0
	var max_m := 0.0
	for g in selected:
		men += g.alive_count()
		start += g.start_size
		morale += g.morale
		max_m += g.max_morale
	var prefix := "Enemy " if selected[0].team == BattleSim.ENEMY else ""
	if selected.size() == 1:
		var g := selected[0]
		_unit_name.text = prefix + g.display_name()
		_unit_info.text = "%s  ·  %d / %d men" % [String(g.rank).capitalize(), men, start]
		var st := state_text(sim, g)
		if st != "":
			_unit_info.text += "  ·  " + st
	else:
		_unit_name.text = "%s%d groups" % [prefix, selected.size()]
		_unit_info.text = "%d / %d men" % [men, start]
	var f := clampf(morale / maxf(1.0, max_m), 0.0, 1.0)
	_unit_morale.size = Vector2(130.0 * f, 6)
	_unit_morale.color = Color(0.4, 0.8, 0.35) if f > 0.35 else Color(0.95, 0.7, 0.2)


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
	var waver := sim.is_wavering(g)
	var trouble := waver or g.state == "routing" or sim.is_flanked(g)
	var open: bool = is_selected or b["hover"]
	(b["name"] as Label).visible = open
	var count: Label = b["count"]
	count.text = str(g.alive_count())
	var bar: ColorRect = b["bar"]
	bar.size = Vector2(MARKER_BAR * clampf(g.morale / g.max_morale, 0.0, 1.0), 3)
	bar.color = Color(0.45, 0.85, 0.4)
	var edge: Color = TEAM_COLORS[g.team]
	if waver:
		bar.color = Color(0.95, 0.7, 0.2)
		edge = Color(0.95, 0.7, 0.2)
	if g.state == "routing":
		bar.color = Color(0.9, 0.25, 0.2)
		edge = Color(0.9, 0.25, 0.2)
	var sb: StyleBoxFlat = b["style"]
	sb.border_color = SELECTED_COLOR if is_selected else edge
	sb.border_width_left = 4
	sb.bg_color.a = 0.8 if open else 0.5
	var state: Label = b["state"]
	var text := state_text(sim, g)
	state.text = text
	state.visible = text != "" and (open or trouble)
	var tcol := Color(0.85, 0.85, 0.8)
	if waver or sim.is_flanked(g):
		tcol = Color(0.95, 0.7, 0.2)
	if g.state == "routing" or sim.is_surrounded(g):
		tcol = Color(1, 0.4, 0.3)
	state.add_theme_color_override("font_color", tcol)
	root.reset_size()
	var screen := camera.unproject_position(world)
	root.position = (screen - Vector2(root.size.x * 0.5, root.size.y)).round()


static func state_text(sim: BattleSim, g: BattleGroup) -> String:
	## Short state under a banner; empty when the group just holds.
	if g.state == "routing":
		if sim.is_final_rout(g):
			return "FLEEING THE FIELD"
		return "BROKEN %d/%d · regroup in %d s" % [g.routs, int(sim.rules.get("max_routs", 3)), ceili(maxf(0.0, g.rally_time - sim.time))]
	var parts: Array[String] = []
	if sim.is_surrounded(g):
		parts.append("SURROUNDED")
	elif sim.is_flanked(g):
		parts.append("Flanked!")
	if g.outnum >= float(sim.rules.get("outnumber_from", 1.8)):
		parts.append("Outnumbered")
	if sim.is_wavering(g):
		parts.append("Shaken")
	if g.fight < 0.9:
		parts.append("fights at %d%%" % roundi(g.fight * 100.0))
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
	elif g.order == "flank":
		parts.append("Flanking")
	elif g.order == "advance":
		parts.append("Advancing")
	if sim.time < g.fury_until:
		parts.append("Fury")
	if sim.terrain.slope_at(g.centroid()) > float(sim.rules.get("climb_exposed_slope", 0.8)):
		parts.append("Climbing")
	if g.is_ranged() and g.ammo_left() == 0:
		parts.append("No ammo")
	if sim.time < g.aimed_until:
		parts.append("Aimed")
	return " · ".join(parts)
