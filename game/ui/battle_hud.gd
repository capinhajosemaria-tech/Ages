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
signal gate_toggled(gate: int)
signal gate_attacked(gate: int)
signal minimap_clicked(world: Vector2)
signal stats_saved
## The battle of a village raid is done with (won, lost or given up).
signal home_pressed

const ABILITY_ACCENT := Color(1.0, 0.6, 0.3)
const ORDERS := [
	["advance", "Z", "Advance", "Each selected group marches on the nearest enemy and attacks it: melee troops close in, missile troops stop in range and shoot. With nothing selected, Z sends the whole army."],
	["retreat", "R", "Retreat", "Run 12 m back, away from the nearest enemy, and turn to face it."],
	["line", "L", "Line", "Click two points on the ground to draw a line."],
	["column", "C", "Column", "Click two points for a column: narrow, good for fords and paths."],
	["flank", "B", "Encircle", "Then click an enemy: the men spread round it in a ring, close in and strike from every side. Blows from the side and back can't be blocked, and a group struck from two sides fights much worse."],
	["split", "X", "Split", "Split the group in two."],
	["join", "J", "Join", "The groups you picked become one group and form up together. Different troops stay apart, melee in front, missile troops behind."],
	["defend", "H", "Hold", "Defensive stance: stand firm and wait for the enemy to reach you; harder to hurt and much stronger against charges. Without Hold, melee troops go for any enemy within 3 m."],
]
## Height kept free for the order bar, so the cards end above it.
const ORDER_ROOM := 190.0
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
var _deploy: DeploySheet
var _result: ResultSheet
var _pause: PauseSheet
## "" in the simulator, "village" for a raid, "story" for the battle that opens the story.
var _encounter := ""
var _title: Label
## The tags over the groups on the field.
var markers: HudMarkers
var _box: Panel
var _stats: PanelContainer
var _flash: Label
var _flash_until := 0.0
var _announcer: Announcer
var _setup: SetupScreen
var _unit_stats: StatsScreen
## The Settings while they are open, over whatever menu they were opened from.
var _settings: SettingsScreen
var music: MusicPlayer
var _music_btn: RoundButton
var _backdrop: TextureRect
## Darkens what is behind the Unit stats or the Settings.
var _stats_shade: ColorRect
var _advance_all: RoundButton
var _men: Label
var _roster: HudRoster
var _minimap: Minimap
## A battle is on the field (behind the menus, if any is open).
var _in_battle := false
var _battle_name := ""


func _ready() -> void:
	layer = 1
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = HudTheme.make()
	if DisplayServer.get_name() != "headless":
		Input.set_custom_mouse_cursor(HudArt.tex("hud2/cursors/arrow"), Input.CURSOR_POINTING_HAND, Vector2(3, 2))
	add_child(_root)
	var root := _root
	markers = HudMarkers.new()
	markers.pressed.connect(func(g: BattleGroup, add: bool) -> void: banner_pressed.emit(g, add))
	markers.gate_toggled.connect(gate_toggled.emit)
	markers.gate_attacked.connect(gate_attacked.emit)
	root.add_child(markers)

	_title = _outlined_label("", 16)
	_title.modulate.a = 0.7
	_title.position = Vector2(14, 10)
	root.add_child(_title)
	_help = _outlined_label("Click a soldier or banner to pick his group\nDrag a box to pick soldiers (Shift adds) · 1-8 pick groups\nWASD pan · Q/E or middle mouse rotate · wheel zoom", 18)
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
	_clock.add_theme_font_size_override("font_size", 30)
	_clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	clock_box.add_child(_clock)
	_phase_label = Label.new()
	_phase_label.add_theme_font_size_override("font_size", 17)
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
	armies.pressed.connect(open_menu)
	row.add_child(armies)
	row.add_child(_vsep())
	_men = Label.new()
	_men.add_theme_font_size_override("font_size", 25)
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
	_unit_name.add_theme_font_size_override("font_size", 23)
	_unit_name.add_theme_color_override("font_color", HudArt.INK_RED)
	_unit_name.clip_text = true
	_unit_name.custom_minimum_size.x = 190
	card.add_child(_unit_name)
	_unit_info = Label.new()
	_unit_info.add_theme_font_size_override("font_size", 18)
	card.add_child(_unit_info)
	var mrow := HBoxContainer.new()
	mrow.add_theme_constant_override("separation", 6)
	card.add_child(mrow)
	_unit_rank = HudArt.icon_rect(null, 24)
	mrow.add_child(_unit_rank)
	var mbg := HudTheme.groove("hud2/fill_gold")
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
	_hint.add_theme_font_size_override("font_size", 18)
	bar_box.add_child(_hint)

	# Left: one card per group of yours (click or 1-8 to pick it).
	_roster = HudRoster.new()
	_roster.pressed.connect(func(g: BattleGroup, add: bool) -> void: banner_pressed.emit(g, add))
	root.add_child(_roster)

	# Bottom right: the round map in the stone ring.
	_minimap = Minimap.new()
	_minimap.clicked.connect(func(w: Vector2) -> void: minimap_clicked.emit(w))
	root.add_child(_minimap)

	# Deployment: Start battle.
	_deploy = DeploySheet.new()
	_deploy.start.connect(func() -> void: start_pressed.emit())
	_deploy.skip.connect(func() -> void: home_pressed.emit())
	_deploy.save.connect(func(title: String) -> void: save_requested.emit(title))
	root.add_child(_deploy)

	_flash = _outlined_label("", 24)
	_flash.add_theme_color_override("font_color", Color(1, 0.85, 0.4))
	_flash.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(_flash)

	_stats = _sheet(root, 0)
	_stats.visible = false

	_box = Panel.new()
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box_style := StyleBoxFlat.new()
	box_style.bg_color = Color(1, 0.9, 0.4, 0.08)
	box_style.border_color = Color(1, 0.9, 0.4, 0.9)
	box_style.set_border_width_all(1)
	_box.add_theme_stylebox_override("panel", box_style)
	_box.visible = false
	root.add_child(_box)

	_announcer = Announcer.new()
	root.add_child(_announcer)
	_result = ResultSheet.new()
	_result.again.connect(func() -> void: restart_pressed.emit())
	_result.change.connect(show_setup)
	_result.home.connect(func() -> void: home_pressed.emit())
	root.add_child(_result)
	_pause = PauseSheet.new()
	_pause.gave_up.connect(func() -> void: home_pressed.emit())
	_pause.settings.connect(open_settings)
	root.add_child(_pause)

	# Behind the setup screen: the sunset banner, dimmed, over the whole window.
	_backdrop = TextureRect.new()
	_backdrop.texture = load("res://assets/ui/simulator_backdrop.jpg")  # zé 0.1.27: the battle on the hill
	_backdrop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_backdrop.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_backdrop.modulate = Color(0.62, 0.55, 0.52)
	_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	_backdrop.visible = false
	root.add_child(_backdrop)
	_setup = SetupScreen.new()
	_setup.visible = false
	root.add_child(_setup)
	_setup.fight.connect(func(a: Array, m: String, o: Dictionary) -> void:
		armies_chosen.emit(a, m, o)
		# The loading screen comes up over the menu as it goes.
		Motion.leave(_setup, func() -> void:
			_setup.visible = false
			_backdrop.visible = false, false))
	_setup.closed.connect(hide_setup)
	# Unit stats (0.1.26 test mode): over the setup screen.
	_stats_shade = ColorRect.new()
	_stats_shade.color = Color(0.05, 0.025, 0.02, 0.6)
	_stats_shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_stats_shade.visible = false
	root.add_child(_stats_shade)
	_unit_stats = StatsScreen.new()
	_unit_stats.theme = HudTheme.make()
	_unit_stats.visible = false
	root.add_child(_unit_stats)
	_setup.stats_pressed.connect(_open_unit_stats)
	_setup.settings_pressed.connect(open_settings)
	_unit_stats.closed.connect(_close_unit_stats)
	_unit_stats.saved.connect(func() -> void: stats_saved.emit())
	_setup.main_menu.connect(leave)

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
	return (_setup.visible and _menu_pause) or _unit_stats.visible or _pause.visible or _settings != null


func set_encounter(kind: String) -> void:
	## A battle of the village or of the story, not of the simulator: no other armies to pick, one way home.
	_encounter = kind
	_deploy.dress(kind)
	_result.dress(kind)
	_pause.dress(kind)


func add_beside(c: Control) -> void:
	## Something the battle adds itself (the advisor): over the bars, under the sheets.
	_root.add_child(c)
	_root.move_child(c, _announcer.get_index())


func spot(what: String) -> Control:
	## A button by name: "order:defend", "ability:F", "speed:pause", "start". The advisor lights it.
	var all := {"order": _order_buttons, "ability": _ability_buttons, "speed": _speed_buttons, "start": {"": _deploy.start_button}}
	return (all[what.get_slice(":", 0)] as Dictionary).get(what.get_slice(":", 1) if ":" in what else "")


func stats_open() -> bool:
	return _stats.visible


func open_menu() -> void:
	if _encounter == "":
		show_setup(true)
	elif not _result.visible:
		_pause.visible = true
		Motion.pop(_pause)


func close_pause() -> bool:
	if _settings != null:
		close_settings()
		return true
	var was := _pause.visible
	_pause.visible = false
	return was


func show_setup(pause := false) -> void:
	_menu_pause = pause
	_result.visible = false
	_setup.load_user_battles()
	_setup.can_go_back(pause)
	_setup.modulate.a = 1.0
	_setup.visible = true
	_backdrop.visible = true
	_setup.arrive()


func _open_unit_stats() -> void:
	_unit_stats.open()
	_stats_shade.visible = true
	Motion.rise(_stats_shade, 0.0, Vector2.ZERO, 0.2)
	Motion.pop(_unit_stats)


func _close_unit_stats() -> void:
	_unit_stats.visible = false
	_stats_shade.visible = false


func open_settings() -> void:
	if _settings != null:
		return
	_settings = SettingsScreen.new()
	_settings.closed.connect(close_settings)
	_stats_shade.visible = true
	_root.add_child(_settings)
	Motion.rise(_stats_shade, 0.0, Vector2.ZERO, 0.2)
	Motion.pop(_settings)


func close_settings() -> void:
	_settings.queue_free()
	_settings = null
	_stats_shade.visible = _unit_stats.visible
	_music_label()


func arrive() -> void:
	## The battle has just appeared: its name across the field, and the interface slides in from the edges.
	Motion.rise(_top, 0.25, Vector2(0, -110), 0.55)
	Motion.rise_all(_roster.get_children(), 0.06, 0.35, Vector2(-120, 0))
	Motion.rise(_minimap, 0.4, Vector2(140, 60), 0.6)
	Motion.rise(_deploy, 0.55, Vector2(0, 120), 0.55)
	_announcer.say(_battle_name, "Place your men, then start the battle", 0.35, 2.2)


func announce(title: String, sub := "") -> void:
	_announcer.say(title, sub)


static func _present(node: Control, on: bool, from: Vector2) -> void:
	## Shows a panel that comes and goes with the battle, sliding in when it comes.
	if on and not node.visible:
		Motion.rise(node, 0.0, from, 0.22)
	node.visible = on


func leave() -> void:
	## Back to the main menu.
	get_tree().paused = false
	Flow.go(self, "res://ui/main_menu.tscn", "Strata")


func hide_setup() -> void:
	if _unit_stats.visible:
		_close_unit_stats()
		return
	if not _in_battle:
		leave()
		return
	_setup.visible = false


func setup_visible() -> bool:
	return _setup.visible or _unit_stats.visible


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
	Motion.rise(_flash, 0.0, Vector2(0, 12), 0.18)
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
		if best["id"] == "shield_wall" and best_g.shield_wall:
			# The wall is up: the sweep shows how long it still holds.
			left = maxf(0.0, best_g.wall_until - sim.time)
			cd = float(best.get("duration", 8))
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
		var tip := "%s  [%s]\n%s\nCooldown %d s" % [name, key, best.get("text", ""), int(best.get("cooldown", 10))]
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
	_present(_stats, not _stats.visible, Vector2(60, 0))


func _fill_stats(sim: BattleSim) -> void:
	## [I]: the troops of this battle side by side, and the way to every other number.
	for c in _stats.get_children():
		c.queue_free()
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	_stats.add_child(box)
	box.add_child(HudArt.title(Label.new(), 24))
	(box.get_child(0) as Label).text = "Troops in this battle"
	var rows: Array = []
	var seen := {}
	for g in sim.groups:
		var key := "%s%d" % [g.unit.get("id", ""), g.team]
		if not seen.has(key):
			seen[key] = true
			rows.append([g.unit, "Yours" if g.team == BattleSim.PLAYER else "Enemy"])
	box.add_child(UnitTable.make(rows, sim.rules, "Side"))
	var more := Button.new()
	more.text = "All troops and numbers"
	more.focus_mode = Control.FOCUS_NONE
	more.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	more.tooltip_text = "Compare every troop of the game and change any number. The battle waits."
	more.pressed.connect(_open_unit_stats)
	box.add_child(more)


func setup(sim: BattleSim, title := "") -> void:
	_battle_name = title
	_in_battle = true
	_result.visible = false
	markers.setup(sim)
	_fill_stats(sim)
	_minimap.set_sim(sim)
	_roster.rebuild(sim)


func set_box(rect: Rect2) -> void:
	## The selection box while dragging; an empty rect hides it.
	_box.visible = rect.size != Vector2.ZERO
	_box.position = rect.position
	_box.size = rect.size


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
	_unit_stats.position = (view - _unit_stats.size) * 0.5
	if _settings != null:
		_settings.position = (view - _settings.size) * 0.5
	var left := _flash_until - Time.get_ticks_msec() / 1000.0
	_flash.visible = left > 0.0
	_flash.self_modulate.a = clampf(left / 0.4, 0.0, 1.0)
	var above := _deploy.position.y if _deploy.visible else (_bar.position.y if _bar.visible else view.y - 20)
	_flash.position = Vector2((view.x - _flash.size.x) * 0.5, above - 34)
	_help.position = Vector2(14, 34)
	var md := _minimap.diameter
	_minimap.position = Vector2(view.x - md - 10, view.y - md - 10)
	_minimap.visible = not _setup.visible
	_roster.position = Vector2(12, 104)
	_roster.fit(view.y - 104 - ORDER_ROOM)
	_roster.visible = not _setup.visible
	_stats.position = Vector2(view.x - _stats.size.x - 12, _top.position.y + _top.size.y + 8)


func refresh(sim: BattleSim, selected: Array[BattleGroup], speed_mode: String, camera: Camera3D, draw_mode := "", second_point := false, armed_key := "", holds_fort := false) -> void:
	var deploying := sim.phase == "deploy"
	_clock.text = "--:--" if deploying else "%d:%02d" % [int(sim.time) / 60, int(sim.time) % 60]
	_phase_label.text = "Deployment" if deploying else "Battle"
	_title.text = "%s  ·  %d fps" % [ProjectSettings.get_setting("application/config/version"), Engine.get_frames_per_second()]
	_present(_help, deploying, Vector2.ZERO)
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
	_roster.refresh(sim, selected)
	_present(_deploy, deploying and not _setup.visible, Vector2(0, 60))
	_present(_bar, not selected.is_empty() and sim.result == "" and not _setup.visible, Vector2(0, 70))
	if _bar.visible:
		_refresh_card(sim, selected)
		var all_def := true
		for g in selected:
			all_def = all_def and g.stance == "defensive"
		for id: String in _order_buttons:
			var b: RoundButton = _order_buttons[id]
			var on: bool = (id == "defend" and all_def) or id == draw_mode or (id == "flank" and armed_key == "FLANK")
			b.set_state(0.0, "", on, deploying and (id in ["retreat", "flank", "advance"]))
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
	markers.refresh(sim, selected, camera, holds_fort)
	if sim.result != "" and not _result.visible and not _setup.visible:
		_result.open(sim.result != "defeat", sim.result.capitalize(), _battle_name, sim.losses[BattleSim.ENEMY], sim.losses[BattleSim.PLAYER], sim.time)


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
		var st := HudMarkers.state_text(sim, g)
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
