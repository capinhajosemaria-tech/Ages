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
signal minimap_clicked(world: Vector2)
signal stats_saved

const TEAM_COLORS := [Color(0.35, 0.55, 0.95), Color(0.92, 0.35, 0.28)]
const SELECTED_COLOR := Color(1.0, 0.85, 0.3)
const GOLD := Color(0.93, 0.71, 0.52)
const ABILITY_ACCENT := Color(1.0, 0.6, 0.3)
const BANNER_LIFT := 3.0
const BAR_WIDTH := 96.0
const MARKER_BAR := 30.0
const ORDERS := [
	["advance", "Z", "Advance", "Each selected group marches on the nearest enemy and attacks it: melee troops close in, missile troops stop in range and shoot. With nothing selected, Z sends the whole army."],
	["retreat", "R", "Retreat", "Run 12 m back, away from the nearest enemy, and turn to face it."],
	["line", "L", "Line", "Click two points on the ground to draw a line."],
	["column", "C", "Column", "Click two points for a column: narrow, good for fords and paths."],
	["flank", "B", "Encircle", "Then click an enemy: the men spread round it in a ring, close in and strike from every side. Blows from the side and back can't be blocked, and a group struck from two sides fights much worse."],
	["split", "X", "Split", "Split the group in two."],
	["defend", "H", "Hold", "Defensive stance: stand firm and wait for the enemy to reach you; harder to hurt and much stronger against charges. Without Hold, melee troops go for any enemy within 3 m."],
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
var _unit_morale: Control
var _unit_rank: TextureRect
var _portrait: TextureRect
var _order_buttons: Dictionary = {}
var _ability_buttons: Dictionary = {}
var _ability_box: HBoxContainer
var _ability_sep: Control
var _hint: Label
var _deploy: PanelContainer
var _result: PanelContainer
var _result_text: Label
var _result_banner: TextureRect
var _banner_layer: Control
var _banners: Dictionary = {}
var _box: Panel
var _stats: PanelContainer
var _stats_grid: GridContainer
var _flash: Label
var _flash_until := 0.0
var _setup: SetupScreen
var _unit_stats: StatsScreen
var music: MusicPlayer
var _music_btn: RoundButton
var _backdrop: TextureRect
var _advance_all: RoundButton
var _men: Label
var _roster: VBoxContainer
var _roster_cards: Dictionary = {}
var _minimap: Minimap


func _ready() -> void:
	layer = 1
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = _make_theme()
	if DisplayServer.get_name() != "headless":
		Input.set_custom_mouse_cursor(HudArt.tex("hud2/cursors/arrow"), Input.CURSOR_POINTING_HAND, Vector2(3, 2))
	add_child(_root)
	var root := _root
	_banner_layer = Control.new()
	_banner_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_banner_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_banner_layer)

	var title := _outlined_label("Strata %s · Battle simulator" % ProjectSettings.get_setting("application/config/version"), 16)
	title.position = Vector2(14, 10)
	root.add_child(title)
	_help = _outlined_label("Click a soldier or banner to pick his group\nDrag a box to pick soldiers (Shift adds) · 1-8 pick groups\nWASD pan · Q/E or middle mouse rotate · wheel zoom", 15)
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
	_clock.add_theme_font_size_override("font_size", 26)
	_clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	clock_box.add_child(_clock)
	_phase_label = Label.new()
	_phase_label.add_theme_font_size_override("font_size", 14)
	_phase_label.add_theme_color_override("font_color", HudArt.INK_SOFT)
	_phase_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	clock_box.add_child(_phase_label)
	row.add_child(_vsep())
	for spec in [["pause", "pause", "Spc", "Pause (Space bar)"], ["slow", "slow", "T", "Slow motion"], ["normal", "normal", "", "Normal speed"]]:
		var b := _round(spec[1], spec[2], "%s%s" % [spec[3], "  [%s]" % spec[2] if spec[2] != "" else ""], 52)
		var m: String = spec[0]
		b.pressed.connect(func() -> void: speed_pressed.emit(m))
		row.add_child(b)
		_speed_buttons[m] = b
	row.add_child(_vsep())
	var stats := _round("stats", "I", "Troop stats  [I]", 52)
	stats.pressed.connect(toggle_stats)
	row.add_child(stats)
	_advance_all = _round("advance_all", "Z", "General advance  [Z]\nEvery group of yours marches on the nearest enemy and attacks it.", 52)
	_advance_all.pressed.connect(func() -> void: order_pressed.emit("advance_all"))
	row.add_child(_advance_all)
	var armies := _round("armies", "Esc", "Battle menu  [Esc]\nPick another battle, map or armies. The battle waits while it is open.", 52)
	armies.pressed.connect(func() -> void: show_setup(true))
	row.add_child(armies)
	row.add_child(_vsep())
	_men = Label.new()
	_men.add_theme_font_size_override("font_size", 22)
	_men.custom_minimum_size.x = 120
	_men.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	row.add_child(_men)

	# Bottom: the order bar.
	_bar = _panel(root, 30)
	var bar_box := VBoxContainer.new()
	bar_box.add_theme_constant_override("separation", 4)
	_bar.add_child(bar_box)
	var brow := HBoxContainer.new()
	brow.add_theme_constant_override("separation", 10)
	bar_box.add_child(brow)
	_portrait = HudArt.icon_rect(null, 78)
	_portrait.custom_minimum_size = Vector2(66, 78)
	brow.add_child(_portrait)
	var card := VBoxContainer.new()
	card.custom_minimum_size.x = 190
	card.alignment = BoxContainer.ALIGNMENT_CENTER
	card.add_theme_constant_override("separation", 3)
	brow.add_child(card)
	_unit_name = Label.new()
	_unit_name.add_theme_font_size_override("font_size", 20)
	_unit_name.add_theme_color_override("font_color", HudArt.INK_RED)
	_unit_name.clip_text = true
	_unit_name.custom_minimum_size.x = 190
	card.add_child(_unit_name)
	_unit_info = Label.new()
	_unit_info.add_theme_font_size_override("font_size", 16)
	card.add_child(_unit_info)
	var mrow := HBoxContainer.new()
	mrow.add_theme_constant_override("separation", 6)
	card.add_child(mrow)
	_unit_rank = HudArt.icon_rect(null, 24)
	mrow.add_child(_unit_rank)
	var mbg := _bar_pair("hud2/fill_gold")
	mbg.custom_minimum_size = Vector2(140, 11)
	mbg.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mrow.add_child(mbg)
	_unit_morale = mbg.get_child(0) as Control
	brow.add_child(_vsep())
	for o in ORDERS:
		var b := _round(o[0], o[1], "%s  [%s]\n%s" % [o[2], o[1], o[3]], 64.0, String(o[2]).get_slice(" ", 0))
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
		var b := _round("", k, "", 64.0)
		b.accent = ABILITY_ACCENT
		b.pressed.connect(func() -> void: ability_pressed.emit(k))
		_ability_box.add_child(b)
		_ability_buttons[k] = b
	_hint = Label.new()
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.add_theme_font_size_override("font_size", 12)
	_hint.add_theme_font_size_override("font_size", 16)
	bar_box.add_child(_hint)

	# Left: one card per group of yours (click or 1-8 to pick it).
	_roster = VBoxContainer.new()
	_roster.add_theme_constant_override("separation", 6)
	_roster.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_roster)

	# Bottom right: the round map in the stone ring.
	_minimap = Minimap.new()
	_minimap.clicked.connect(func(w: Vector2) -> void: minimap_clicked.emit(w))
	root.add_child(_minimap)

	# Deployment: Start battle.
	_deploy = _sheet(root, 4)
	var dbox := VBoxContainer.new()
	dbox.add_theme_constant_override("separation", 6)
	_deploy.add_child(dbox)
	var dtitle := Label.new()
	dtitle.text = "DEPLOYMENT"
	HudArt.ink(dtitle, 20, HudArt.INK_RED)
	dtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dbox.add_child(dtitle)
	var dtext := Label.new()
	dtext.text = "Form up south of the blue line. You can also pick and place the enemy, north of the red line."
	HudArt.ink(dtext, 14)
	dtext.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dbox.add_child(dtext)
	var start := Button.new()
	start.text = "Start battle   [Enter]"
	start.focus_mode = Control.FOCUS_NONE
	start.custom_minimum_size = Vector2(260, 46)
	start.add_theme_font_size_override("font_size", 19)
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
	save.custom_minimum_size = Vector2(120, 34)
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

	_stats = _sheet(root, 0)
	_stats.visible = false
	var sbox := VBoxContainer.new()
	_stats.add_child(sbox)
	var stitle := Label.new()
	stitle.text = "Troops in this battle"
	HudArt.ink(stitle, 17, HudArt.INK_RED)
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

	_result = _sheet(root, 16)
	_result.visible = false
	var rbox := VBoxContainer.new()
	rbox.alignment = BoxContainer.ALIGNMENT_CENTER
	rbox.add_theme_constant_override("separation", 10)
	_result.add_child(rbox)
	_result_banner = HudArt.icon_rect(null, 120)
	_result_banner.custom_minimum_size = Vector2(460, 150)
	rbox.add_child(_result_banner)
	_result_text = Label.new()
	_result_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	HudArt.ink(_result_text, 28)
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
	_backdrop.texture = load("res://assets/ui/simulator_backdrop.jpg")  # zé 0.1.27: the battle on the hill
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
	# Unit stats (0.1.26 test mode): over the setup screen.
	_unit_stats = StatsScreen.new()
	_unit_stats.theme = _setup.theme
	_unit_stats.visible = false
	root.add_child(_unit_stats)
	_setup.stats_pressed.connect(func() -> void: _unit_stats.open())
	_unit_stats.closed.connect(func() -> void: _unit_stats.visible = false)
	_unit_stats.saved.connect(func() -> void: stats_saved.emit())
	_setup.main_menu.connect(func() -> void:
		get_tree().paused = false
		get_tree().change_scene_to_file("res://ui/main_menu.tscn"))

	# Music on/off, top right, over everything (menus too). [N] toggles it.
	# The theme is the Music autoload, started on the main menu (a new player only if it is missing).
	music = get_node_or_null("/root/Music") as MusicPlayer
	if music == null:
		music = MusicPlayer.new()
		add_child(music)
	_music_btn = _round("music_on", "N", "Music on or off  [N]", 56)
	_music_btn.pressed.connect(toggle_music)
	root.add_child(_music_btn)
	_music_label()


func _exit_tree() -> void:
	if DisplayServer.get_name() != "headless":
		var t := HudArt.tex("hud2/cursors/arrow")
		Input.set_custom_mouse_cursor(t, Input.CURSOR_ARROW, Vector2(3, 2))
		Input.set_custom_mouse_cursor(t, Input.CURSOR_POINTING_HAND, Vector2(3, 2))
	HudArt.clear()


func build_setup(roster: Array, maps: Array = []) -> void:
	_setup.build(roster, maps)


func refresh_scenarios() -> void:
	_setup.load_user_battles()


## True when the battle menu was opened in the middle of a battle (Esc or the menu button): the
## battle waits. At start-up the battle runs behind it as a backdrop.
var _menu_pause := false


func battle_waits() -> bool:
	return (_setup.visible and _menu_pause) or _unit_stats.visible


func show_setup(pause := false) -> void:
	_menu_pause = pause
	_result.visible = false
	_setup.load_user_battles()
	_setup.visible = true


func hide_setup() -> void:
	if _unit_stats.visible:
		_unit_stats.visible = false
		return
	_setup.visible = false


func setup_visible() -> bool:
	return _setup.visible or _unit_stats.visible


func _make_theme() -> Theme:
	## Carved stone buttons with cream outlined text; parchment tooltips with ink (HudArt).
	var t := Theme.new()
	t.default_font = HudArt.font()
	t.default_font_size = 18
	for type in ["Button", "OptionButton"]:
		t.set_stylebox("normal", type, HudArt.button("", 11, 22))
		t.set_stylebox("hover", type, HudArt.button("hover", 11, 22))
		t.set_stylebox("pressed", type, HudArt.button("pressed", 11, 22))
		t.set_stylebox("hover_pressed", type, HudArt.button("pressed", 11, 22))
		t.set_stylebox("disabled", type, HudArt.button("disabled", 11, 22))
		t.set_stylebox("focus", type, StyleBoxEmpty.new())
		for c in ["font_color", "font_focus_color"]:
			t.set_color(c, type, HudArt.INK)
		for c in ["font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
			t.set_color(c, type, HudArt.INK_RED)
		t.set_color("font_disabled_color", type, Color(0.4, 0.36, 0.33))
		t.set_constant("outline_size", type, 0)
	var edit := StyleBoxFlat.new()
	edit.bg_color = Color(0.98, 0.93, 0.82)
	edit.border_color = Color(0.45, 0.28, 0.17)
	edit.set_border_width_all(2)
	edit.set_corner_radius_all(4)
	edit.set_content_margin_all(5)
	t.set_stylebox("normal", "LineEdit", edit)
	t.set_stylebox("focus", "LineEdit", edit)
	t.set_color("font_color", "LineEdit", HudArt.INK)
	t.set_color("font_placeholder_color", "LineEdit", Color(0.45, 0.35, 0.28))
	t.set_color("caret_color", "LineEdit", HudArt.INK)
	t.set_stylebox("panel", "TooltipPanel", HudArt.tooltip())
	t.set_color("font_color", "TooltipLabel", HudArt.INK)
	t.set_font_size("font_size", "TooltipLabel", 15)
	var pop := StyleBoxFlat.new()
	pop.bg_color = Color(0.96, 0.89, 0.75)
	pop.border_color = Color(0.45, 0.28, 0.17)
	pop.set_border_width_all(2)
	pop.set_content_margin_all(6)
	t.set_stylebox("panel", "PopupMenu", pop)
	t.set_color("font_color", "PopupMenu", HudArt.INK)
	t.set_color("font_hover_color", "PopupMenu", HudArt.INK_RED)
	t.set_color("font_color", "Label", HudArt.INK)
	t.set_constant("outline_size", "Label", 0)
	return t


func _round(icon: String, key: String, tip: String, diameter := 56.0, label := "") -> RoundButton:
	var b := RoundButton.new()
	b.label = label
	b.icon = icon
	b.key = key
	b.diameter = diameter
	b.tooltip_text = tip
	return b


func _vsep() -> Control:
	var c := HudArt.icon_rect(HudArt.tex("hud2/divider"), 56)
	c.custom_minimum_size = Vector2(10, 58)
	c.stretch_mode = TextureRect.STRETCH_SCALE
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return c


func _outlined_label(text: String, size: int) -> Label:
	var l := Label.new()
	l.text = text
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", HudArt.CREAM)
	l.add_theme_constant_override("outline_size", 5)
	l.add_theme_color_override("font_outline_color", HudArt.OUTLINE)
	return l


func _panel(parent: Control, _radius := 8) -> PanelContainer:
	## A carved stone panel (HUD bars).
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", HudArt.bar(10))
	parent.add_child(p)
	return p


func _sheet(parent: Control, pad := 10.0) -> PanelContainer:
	## Parchment in a stone frame (deployment, result, stats). Labels inside use ink.
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", HudArt.sheet(pad))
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
		b.set_label(String(best["name"]).get_slice(" ", 0))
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
			("∞" if sim.rules.get("infinite_ammo", false) else u.get("ammo", "-")) if u.has("ammo") else "-"])
	for r in rows.size():
		for cell in rows[r]:
			var l := Label.new()
			l.text = _num(cell)
			HudArt.ink(l, 14, HudArt.INK_RED if r == 0 else HudArt.INK)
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
	_minimap.set_sim(sim)
	_rebuild_roster(sim)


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
	var plate := "blue" if g.team == BattleSim.PLAYER else "red"
	root.add_theme_stylebox_override("panel", HudArt.plate(plate))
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
	name_label.add_theme_font_size_override("font_size", 15)
	name_label.add_theme_color_override("font_color", col.darkened(0.45))
	box.add_child(name_label)
	var count := Label.new()
	count.mouse_filter = Control.MOUSE_FILTER_IGNORE
	count.add_theme_font_size_override("font_size", 16)
	count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var crow := HBoxContainer.new()
	crow.alignment = BoxContainer.ALIGNMENT_CENTER
	crow.add_theme_constant_override("separation", 3)
	crow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(crow)
	var glyph := HudArt.icon_rect(null, 20)
	glyph.visible = false
	crow.add_child(glyph)
	crow.add_child(count)
	var bar_bg := ColorRect.new()
	bar_bg.custom_minimum_size = Vector2(MARKER_BAR, 4)
	bar_bg.color = Color(0.2, 0.13, 0.08, 0.85)
	bar_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(bar_bg)
	var bar := ColorRect.new()
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.size = Vector2(MARKER_BAR, 4)
	bar_bg.add_child(bar)
	var state := Label.new()
	state.mouse_filter = Control.MOUSE_FILTER_IGNORE
	state.add_theme_font_size_override("font_size", 14)
	box.add_child(state)
	_banner_layer.add_child(root)
	rec.merge({"root": root, "plate": plate, "count": count, "bar": bar, "state": state, "name": name_label, "glyph": glyph, "hover": false})
	return rec


func _bar_pair(fill_name: String) -> ColorRect:
	## A dark groove with a painted fill strip inside (child 0); size the fill to show the value.
	var bg := ColorRect.new()
	bg.color = Color(0.24, 0.15, 0.09, 0.9)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fill := NinePatchRect.new()
	fill.texture = HudArt.tex(fill_name)
	fill.patch_margin_left = 6
	fill.patch_margin_right = 6
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.add_child(fill)
	return bg


func _rebuild_roster(sim: BattleSim) -> void:
	## One small stone card per group of yours: number key, name, men and morale bars, state.
	for c in _roster.get_children():
		c.queue_free()
	_roster_cards.clear()
	var n := 0
	for g in sim.groups_of(BattleSim.PLAYER):
		if not g.on_field():
			continue
		n += 1
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", _card_style(false))
		card.custom_minimum_size = Vector2(300, 0)
		card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var grp := g
		card.gui_input.connect(func(e: InputEvent) -> void:
			var mb := e as InputEventMouseButton
			if mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
				banner_pressed.emit(grp, mb.shift_pressed)
				card.accept_event())
		var box := VBoxContainer.new()
		box.add_theme_constant_override("separation", 2)
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(box)
		var top := HBoxContainer.new()
		top.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(top)
		var key := HudArt.ink(Label.new(), 18, HudArt.INK_RED)
		key.text = str(n) if n <= 8 else ""
		key.custom_minimum_size.x = 22
		top.add_child(key)
		top.add_child(HudArt.icon_rect(HudArt.unit_icon(String(g.unit.get("id", ""))), 26))
		var name := HudArt.ink(Label.new(), 17)
		name.text = g.display_name()
		name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name.clip_text = true
		top.add_child(name)
		var count := HudArt.ink(Label.new(), 17)
		top.add_child(count)
		top.add_child(HudArt.icon_rect(HudArt.rank_icon(String(g.rank)), 24))
		var bars := []
		for fill_name in ["hud2/fill_green", "hud2/fill_gold"]:
			var bg := _bar_pair(fill_name)
			bg.custom_minimum_size = Vector2(0, 10)
			box.add_child(bg)
			bars.append(bg.get_child(0))
		var state := HudArt.ink(Label.new(), 14, HudArt.INK_SOFT)
		state.clip_text = true
		state.custom_minimum_size.x = 230
		box.add_child(state)
		for l: Label in [key, name, count, state]:
			l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_roster.add_child(card)
		_roster_cards[g] = {"card": card, "count": count, "hp": bars[0], "morale": bars[1], "state": state}


func _refresh_roster(sim: BattleSim, selected: Array[BattleGroup]) -> void:
	var live := 0
	for g in sim.groups_of(BattleSim.PLAYER):
		if g.on_field():
			live += 1
			if not _roster_cards.has(g):
				_rebuild_roster(sim)
				return
	if live != _roster_cards.size():
		_rebuild_roster(sim)
		return
	for g: BattleGroup in _roster_cards:
		var r: Dictionary = _roster_cards[g]
		(r["count"] as Label).text = "%d/%d" % [g.alive_count(), g.start_size]
		var w: float = ((r["hp"] as Control).get_parent() as Control).size.x
		(r["hp"] as Control).size = Vector2(w * float(g.alive_count()) / maxf(1.0, g.start_size), 10)
		(r["morale"] as Control).size = Vector2(w * clampf(g.morale / g.max_morale, 0.0, 1.0), 10)
		var st := state_text(sim, g)
		if st == "":
			st = "Ready"
		(r["state"] as Label).text = st if g.rank == "recruit" else "%s · %s" % [String(g.rank).capitalize(), st]
		var card: PanelContainer = r["card"]
		var lit := g in selected
		if card.get_meta("lit", false) != lit:
			card.set_meta("lit", lit)
			card.add_theme_stylebox_override("panel", _card_style(lit))


static func _card_style(lit: bool) -> StyleBoxTexture:
	return HudArt.card(lit, 10)


func toggle_music() -> void:
	music.toggle()
	_music_label()


func _music_label() -> void:
	_music_btn.icon = "music_off" if music.muted else "music_on"
	_music_btn.queue_redraw()


func _process(_delta: float) -> void:
	## Panels are placed by hand each frame: simple and safe with any window size.
	var view := get_viewport().get_visible_rect().size
	_music_btn.position = Vector2(view.x - _music_btn.size.x - 12, 12)
	_top.position = Vector2((view.x - _top.size.x) * 0.5, 10)
	_bar.position = Vector2(minf((view.x - _bar.size.x) * 0.5, view.x - _minimap.diameter - 24 - _bar.size.x), view.y - _bar.size.y - 10)
	_deploy.position = Vector2((view.x - _deploy.size.x) * 0.5, view.y - _deploy.size.y - 14 - (_bar.size.y + 12 if _bar.visible else 0.0))
	_result.position = (view - _result.size) * 0.5
	_setup.position = (view - _setup.size) * 0.5
	_unit_stats.position = (view - _unit_stats.size) * 0.5
	_flash.visible = Time.get_ticks_msec() / 1000.0 < _flash_until
	var above := _deploy.position.y if _deploy.visible else (_bar.position.y if _bar.visible else view.y - 20)
	_flash.position = Vector2((view.x - _flash.size.x) * 0.5, above - 34)
	_help.position = Vector2(14, 34)
	var md := _minimap.diameter
	_minimap.position = Vector2(view.x - md - 10, view.y - md - 10)
	_minimap.visible = not _setup.visible
	_roster.position = Vector2(12, 104)
	_roster.visible = not _setup.visible
	_stats.position = Vector2(view.x - _stats.size.x - 12, 64)


func refresh(sim: BattleSim, selected: Array[BattleGroup], speed_mode: String, camera: Camera3D, draw_mode := "", second_point := false, armed_key := "") -> void:
	var deploying := sim.phase == "deploy"
	_clock.text = "--:--" if deploying else "%d:%02d" % [int(sim.time) / 60, int(sim.time) % 60]
	_phase_label.text = ("Deployment" if deploying else "Battle") + "  ·  %d fps" % Engine.get_frames_per_second()
	for m: String in _speed_buttons:
		(_speed_buttons[m] as RoundButton).set_state(0.0, "", m == speed_mode, false)
	_advance_all.set_state(0.0, "", false, deploying)
	_backdrop.visible = _setup.visible or _unit_stats.visible
	var men := [0, 0]
	for g in sim.groups:
		if g.on_field():
			men[g.team] += g.alive_count()
	_men.text = "%d  vs  %d" % [men[0], men[1]]
	if camera != null:
		var rig := camera.get_parent() as Node3D
		if rig != null:
			_minimap.set_view(Vector2(rig.position.x, rig.position.z), rig.rotation.y)
	_refresh_roster(sim, selected)
	_deploy.visible = deploying and not _setup.visible
	_bar.visible = not selected.is_empty() and sim.result == "" and not _setup.visible
	if _bar.visible:
		_refresh_card(sim, selected)
		var all_def := true
		for g in selected:
			all_def = all_def and g.stance == "defensive"
		for id: String in _order_buttons:
			var b: RoundButton = _order_buttons[id]
			var on: bool = (id == "defend" and all_def) or id == draw_mode or (id == "flank" and armed_key == "FLANK")
			b.set_state(0.0, "", on, deploying and (id == "retreat" or id == "flank" or id == "advance"))
		_refresh_abilities(sim, selected, armed_key)
		if armed_key == "FLANK":
			_hint.text = "Click the enemy group to encircle  ·  Esc or right click cancels"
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
		_result_banner.texture = HudArt.tex("hud2/banner_defeat" if sim.result == "defeat" else "hud2/banner_victory")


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
	_unit_morale.size = Vector2(140.0 * f, 11)
	var g0 := selected[0]
	var uid := String(g0.unit.get("id", ""))
	var pic := HudArt.portrait(uid)
	_portrait.texture = pic if pic != null else HudArt.unit_icon(uid)
	_unit_rank.texture = HudArt.fit(HudArt.rank_icon(String(g0.rank)))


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
	bar.size = Vector2(MARKER_BAR * clampf(g.morale / g.max_morale, 0.0, 1.0), 4)
	bar.color = Color(0.3, 0.62, 0.22)
	if waver:
		bar.color = Color(0.85, 0.55, 0.1)
	if g.state == "routing":
		bar.color = Color(0.8, 0.2, 0.15)
	var plate := "sel" if is_selected else ("blue" if g.team == BattleSim.PLAYER else "red")
	if b["plate"] != plate:
		b["plate"] = plate
		root.add_theme_stylebox_override("panel", HudArt.plate(plate))
	root.modulate.a = 1.0 if open or trouble else 0.85
	var glyph: TextureRect = b["glyph"]
	var gname := ""
	if sim.is_surrounded(g):
		gname = "surrounded"
	elif sim.is_flanked(g):
		gname = "flanked"
	elif waver:
		gname = "shaken"
	elif g.is_ranged() and g.ammo_left() == 0:
		gname = "no_ammo"
	glyph.visible = gname != ""
	if gname != "":
		glyph.texture = HudArt.fit(HudArt.tex("hud2/icons/" + gname))
	var state: Label = b["state"]
	var text := state_text(sim, g)
	state.text = text
	state.visible = text != "" and (open or trouble)
	var tcol := HudArt.INK_SOFT
	if waver or sim.is_flanked(g):
		tcol = Color(0.6, 0.35, 0.02)
	if g.state == "routing" or sim.is_surrounded(g):
		tcol = HudArt.INK_RED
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
		parts.append("Holding")
	elif g.order == "hold":
		parts.append("Standing")
	elif g.order == "move":
		parts.append("Moving")
	elif g.order == "retreat":
		parts.append("Retreating")
	elif g.order == "flank":
		parts.append("Flanking")
	elif g.order == "encircle":
		parts.append("Encircling")
	elif g.order == "attack":
		parts.append("Attacking")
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
