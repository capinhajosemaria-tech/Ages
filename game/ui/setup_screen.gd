class_name SetupScreen
extends PanelContainer
## Before a battle. Scenarios: ready-made battles (map, both armies in formation, who attacks), plus
## the ones saved from the sandbox. Sandbox: pick the map, who attacks, the enemy's behaviour and both
## armies (groups, men, rank) freely; while deploying both armies can be placed and the battle saved.

signal fight(armies: Array, map_file: String, options: Dictionary)
signal closed
signal main_menu
signal stats_pressed

const RANKS := ["recruit", "veteran", "elite"]
const USER_DIR := "user://battles"
## Built-in scenarios (data/common/scenarios.json) and zé's own saved battles.
var scenarios: Array = []
var user_battles: Array = []
var scenario_index := 0
var mode := "scenarios"
var _mode_buttons: Dictionary = {}
var _scen_box: VBoxContainer
var _sand_box: VBoxContainer
var _scen_grid: GridContainer
var _user_grid: GridContainer
var _user_title: Label
var _scen_text: Label
var _scen_armies: Label
var _scen_buttons: Array[Button] = []
var _logo: TextureRect
## Plain parchment field (number boxes and the drop-downs of the army table).
var _field: StyleBoxFlat
const PRESETS := {
	"Small raid": [
		[{"unit": "spear_warrior", "groups": 1, "size": 6}, {"unit": "slinger", "groups": 1, "size": 6}],
		[{"unit": "spear_warrior", "groups": 1, "size": 6}, {"unit": "hunter", "groups": 1, "size": 6}],
	],
	"Skirmish": [
		[{"unit": "spear_warrior", "groups": 2, "size": 8}, {"unit": "slinger", "groups": 1, "size": 8}, {"unit": "hunter", "groups": 1, "size": 8}],
		[{"unit": "spear_warrior", "groups": 2, "size": 8}, {"unit": "slinger", "groups": 1, "size": 8}, {"unit": "hunter", "groups": 1, "size": 8}],
	],
	"Big battle": [
		[{"unit": "spear_warrior", "groups": 4, "size": 12}, {"unit": "slinger", "groups": 2, "size": 12}, {"unit": "hunter", "groups": 2, "size": 12}],
		[{"unit": "spear_warrior", "groups": 4, "size": 12}, {"unit": "slinger", "groups": 2, "size": 12}, {"unit": "hunter", "groups": 2, "size": 12}],
	],
	"Hold the ford": [
		[{"unit": "spear_warrior", "groups": 2, "size": 10}, {"unit": "slinger", "groups": 3, "size": 8}],
		[{"unit": "spear_warrior", "groups": 5, "size": 10}, {"unit": "hunter", "groups": 1, "size": 8}],
	],
	"Bronze age": [
		[{"unit": "bronze_spearman", "groups": 2, "size": 10}, {"unit": "archer", "groups": 2, "size": 10}, {"unit": "axeman", "groups": 1, "size": 10}, {"unit": "chariot", "groups": 1, "size": 6}],
		[{"unit": "bronze_spearman", "groups": 2, "size": 10}, {"unit": "archer", "groups": 2, "size": 10}, {"unit": "axeman", "groups": 2, "size": 10}, {"unit": "chariot", "groups": 1, "size": 6}],
	],
	"Outnumbered": [
		[{"unit": "spear_warrior", "groups": 2, "size": 10, "rank": "veteran"}, {"unit": "slinger", "groups": 1, "size": 10, "rank": "veteran"}],
		[{"unit": "spear_warrior", "groups": 4, "size": 10}, {"unit": "hunter", "groups": 2, "size": 10}],
	],
}

var units: Array[Dictionary] = []
## Maps from data/common/battle_maps.json, and the one picked.
var maps: Array = []
var map_index := 0
var _map_buttons: Array[Button] = []
var _map_text: Label
const ATTACKERS := [["enemy", "Enemy attacks"], ["player", "You attack"], ["both", "Both attack"]]
const STYLES := [["balanced", "Balanced", "Marches up in formation, halts near you for a while to draw you out, then charges."],
	["aggressive", "Aggressive", "Marches straight in and charges; when defending it counter-attacks early."],
	["cautious", "Cautious", "Halts near you for a long time before it charges; when defending it never counter-attacks."],
	["flanking", "Flanking", "Sends half its melee troops round the sides or to the far fords."]]
var attacker := "enemy"
var style := "balanced"
## Test mode (0.1.26, zé): who commands each army, and how hard the enemy hits.
const CONTROLS := [["player", "You vs AI", "You command the blue army, the AI the red one."],
	["both", "You command both", "Pick and order the groups of either army (click a group of the other army to attack it)."],
	["watch", "AI vs AI (watch)", "The AI commands both armies; you watch. Press Start battle after deploying."]]
const DIFFICULTIES := [["even", "Even", "Both armies fight as their stats say."],
	["easier", "AI a bit weaker", "The red army's blows and shots are 20% weaker (battle_rules ai_strength_easier)."],
	["easy", "AI weaker", "The red army's blows and shots are 35% weaker (battle_rules ai_strength_easy)."]]
var control := "player"
var difficulty := "easier"
var _control_buttons: Dictionary = {}
var _difficulty_buttons: Dictionary = {}
var _attacker_buttons: Dictionary = {}
var _style_buttons: Dictionary = {}
var _layout_pick: Array[OptionButton] = []
## [team][unit index] -> {"groups": SpinBox, "size": SpinBox, "rank": OptionButton}
var _rows: Array = [[], []]
var _totals: Array[Label] = []


func build(roster: Array, map_list: Array = []) -> void:
	maps = map_list
	units.clear()
	for u: Dictionary in roster:
		units.append(u)
	# Parchment in a stone frame (zé's Gemini art); text on it is dark ink.
	var sb := HudArt.sheet(0)
	var th := Theme.new()
	th.set_color("font_color", "Label", HudArt.INK)
	th.set_constant("outline_size", "Label", 0)
	th.default_font_size = 16
	# Smaller stone buttons here: the sandbox has many rows.
	for type in ["Button", "OptionButton"]:
		th.set_stylebox("normal", type, HudArt.button("", 8, 16))
		th.set_stylebox("hover", type, HudArt.button("hover", 8, 16))
		th.set_stylebox("pressed", type, HudArt.button("pressed", 8, 16))
		th.set_stylebox("hover_pressed", type, HudArt.button("pressed", 8, 16))
		th.set_constant("icon_max_width", type, 30)
	var edit := StyleBoxFlat.new()
	edit.bg_color = Color(0.98, 0.93, 0.82)
	edit.border_color = Color(0.45, 0.28, 0.17)
	edit.set_border_width_all(1)
	edit.set_corner_radius_all(3)
	edit.set_content_margin_all(2)
	edit.content_margin_left = 6
	th.set_stylebox("normal", "LineEdit", edit)
	th.set_stylebox("focus", "LineEdit", edit)
	_field = edit
	theme = th
	add_theme_stylebox_override("panel", sb)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	add_child(box)
	# The game's wordmark on top (zé's final logo, 2026-12-09), then the screen's own title.
	var logo := TextureRect.new()
	logo.texture = load("res://assets/ui/strata_wordmark.png")
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.custom_minimum_size = Vector2(0, 150)
	box.add_child(logo)
	_logo = logo
	var title := Label.new()
	title.text = "Battle Simulator · Choose the armies"
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", HudArt.INK_RED)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	var mrow0 := HBoxContainer.new()
	mrow0.alignment = BoxContainer.ALIGNMENT_CENTER
	mrow0.add_theme_constant_override("separation", 8)
	box.add_child(mrow0)
	for it: Array in [["scenarios", "Scenarios"], ["sandbox", "Sandbox"]]:
		var b := Button.new()
		b.toggle_mode = true
		b.focus_mode = Control.FOCUS_NONE
		b.text = it[1]
		b.custom_minimum_size = Vector2(190, 40)
		b.icon = HudArt.tex("hud2/icons/scroll_scenario" if it[0] == "scenarios" else "hud2/icons/scroll_map")
		b.add_theme_font_size_override("font_size", 17)
		b.add_theme_color_override("font_pressed_color", HudArt.INK_RED)
		var id: String = it[0]
		b.pressed.connect(func() -> void: set_mode(id))
		mrow0.add_child(b)
		_mode_buttons[id] = b
	_scen_box = VBoxContainer.new()
	_scen_box.add_theme_constant_override("separation", 10)
	box.add_child(_scen_box)
	_build_scenarios()
	_sand_box = VBoxContainer.new()
	_sand_box.add_theme_constant_override("separation", 14)
	box.add_child(_sand_box)
	var outer := box
	box = _sand_box
	if not maps.is_empty():
		var mrow := HBoxContainer.new()
		mrow.alignment = BoxContainer.ALIGNMENT_CENTER
		mrow.add_theme_constant_override("separation", 8)
		box.add_child(mrow)
		for i in maps.size():
			var m: Dictionary = maps[i]
			var b := Button.new()
			b.toggle_mode = true
			b.focus_mode = Control.FOCUS_NONE
			b.custom_minimum_size = Vector2(170, 52)
			b.text = "%s\n%s" % [m["name"], {"defend": "DEFEND", "attack": "ATTACK", "open": "OPEN BATTLE"}.get(String(m["mode"]), "")]
			b.add_theme_color_override("font_pressed_color", HudArt.INK_RED)
			var idx := i
			b.pressed.connect(func() -> void: pick_map(idx))
			mrow.add_child(b)
			_map_buttons.append(b)
		_map_text = Label.new()
		_map_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_map_text.add_theme_font_size_override("font_size", 13)
		_map_text.add_theme_color_override("font_color", HudArt.INK)
		box.add_child(_map_text)
	box.add_child(_choice_row("Who attacks", ATTACKERS, _attacker_buttons, func(id: String) -> void: _swap_roles(id)))
	box.add_child(_choice_row("Enemy behaviour", STYLES, _style_buttons, func(id: String) -> void: set_style(id)))
	set_attacker("enemy")
	set_style("balanced")
	var plabel := Label.new()
	plabel.text = "Armies"
	plabel.add_theme_font_size_override("font_size", 12)
	plabel.add_theme_color_override("font_color", HudArt.INK_SOFT)
	plabel.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(plabel)
	var presets := HBoxContainer.new()
	presets.alignment = BoxContainer.ALIGNMENT_CENTER
	presets.add_theme_constant_override("separation", 8)
	box.add_child(presets)
	for name: String in PRESETS:
		var b := Button.new()
		b.text = name
		b.focus_mode = Control.FOCUS_NONE
		var n := name
		b.pressed.connect(func() -> void: apply(PRESETS[n]))
		presets.add_child(b)
	var sides := HBoxContainer.new()
	sides.add_theme_constant_override("separation", 30)
	box.add_child(sides)
	for team in 2:
		sides.add_child(_side(team))
	var tip := Label.new()
	tip.text = "While deploying you can pick and place the enemy too, then Save battle to keep it under Scenarios > Your battles."
	tip.add_theme_font_size_override("font_size", 12)
	tip.add_theme_color_override("font_color", HudArt.INK_SOFT)
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(tip)
	box = outer
	# One row, so the tall sandbox table still fits a 900 px screen.
	var test_row := HBoxContainer.new()
	test_row.alignment = BoxContainer.ALIGNMENT_CENTER
	test_row.add_theme_constant_override("separation", 24)
	box.add_child(test_row)
	test_row.add_child(_choice_row("Control", CONTROLS, _control_buttons, func(id: String) -> void: set_control(id)))
	test_row.add_child(_choice_row("Difficulty", DIFFICULTIES, _difficulty_buttons, func(id: String) -> void: set_difficulty(id)))
	set_control("player")
	set_difficulty("easier")
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 12)
	box.add_child(buttons)
	var menu := Button.new()
	menu.text = "Main Menu"
	menu.focus_mode = Control.FOCUS_NONE
	menu.custom_minimum_size = Vector2(140, 42)
	menu.pressed.connect(func() -> void: main_menu.emit())
	buttons.add_child(menu)
	var stats := Button.new()
	stats.text = "Unit stats"
	stats.tooltip_text = "Change the numbers of every troop, ability and combat rule"
	stats.focus_mode = Control.FOCUS_NONE
	stats.custom_minimum_size = Vector2(140, 42)
	stats.pressed.connect(func() -> void: stats_pressed.emit())
	buttons.add_child(stats)
	var cancel := Button.new()
	cancel.text = "Back"
	cancel.focus_mode = Control.FOCUS_NONE
	cancel.custom_minimum_size = Vector2(120, 42)
	cancel.pressed.connect(func() -> void: closed.emit())
	buttons.add_child(cancel)
	var go := Button.new()
	go.text = "To the field"
	go.focus_mode = Control.FOCUS_NONE
	go.custom_minimum_size = Vector2(200, 42)
	go.add_theme_font_size_override("font_size", 18)
	go.add_theme_color_override("font_color", HudArt.INK_RED)
	go.pressed.connect(_go)
	buttons.add_child(go)
	if maps.is_empty():
		apply(PRESETS["Small raid"])
	else:
		pick_map(0)
	set_mode("scenarios" if not scenarios.is_empty() else "sandbox")


func _go() -> void:
	if mode == "sandbox":
		fight.emit(armies(), map_file(), options())
		return
	var sc := _current_scenario()
	if sc.is_empty():
		return
	var opts := {"attacker": String(sc.get("attacker", "enemy")), "ai_style": String(sc.get("ai_style", "balanced")),
		"teams": sc["teams"], "scenario": String(sc.get("name", "")), "control": control, "difficulty": difficulty}
	if sc.has("deploy_line"):
		opts["deploy_line"] = sc["deploy_line"]
	fight.emit([], _scenario_map_file(sc), opts)


func set_mode(id: String) -> void:
	mode = id
	for k: String in _mode_buttons:
		(_mode_buttons[k] as Button).set_pressed_no_signal(k == id)
	_scen_box.visible = id == "scenarios"
	_sand_box.visible = id == "sandbox"
	# The sandbox table is tall: a smaller wordmark keeps it on a 900 px screen.
	_logo.custom_minimum_size.y = 150
	_logo.visible = id == "scenarios"
	reset_size()


func _current_scenario() -> Dictionary:
	var all := scenarios + user_battles
	if all.is_empty():
		return {}
	return all[clampi(scenario_index, 0, all.size() - 1)]


func _scenario_map_file(sc: Dictionary) -> String:
	if sc.has("map_file"):
		return String(sc["map_file"])
	for m: Dictionary in maps:
		if m["id"] == sc.get("map", ""):
			return String(m["file"])
	return map_file()


func _map_name(sc: Dictionary) -> String:
	var f := _scenario_map_file(sc)
	for m: Dictionary in maps:
		if m["file"] == f:
			return String(m["name"])
	return "?"


func _map_label(sc: Dictionary) -> String:
	## "Small map" for zé's simulator maps (0.1.24), else the map's name.
	var f := _scenario_map_file(sc)
	for m: Dictionary in maps:
		if m["file"] == f:
			var size: String = {"S": "Small map", "M": "Medium map", "L": "Large map"}.get(String(m.get("size", "")), "")
			return size if size != "" and String(m["name"]) == String(sc.get("name", "")) else String(m["name"])
	return "?"


func _build_scenarios() -> void:
	scenarios = GameData.read_json(GameData.DATA_DIR + "/common/scenarios.json").get("scenarios", [])
	_scen_grid = GridContainer.new()
	_scen_grid.columns = 3
	_scen_grid.add_theme_constant_override("h_separation", 8)
	_scen_grid.add_theme_constant_override("v_separation", 8)
	var c1 := CenterContainer.new()
	c1.add_child(_scen_grid)
	_scen_box.add_child(c1)
	_user_title = Label.new()
	_user_title.text = "Your battles"
	_user_title.add_theme_font_size_override("font_size", 13)
	_user_title.add_theme_color_override("font_color", HudArt.INK_SOFT)
	_user_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_scen_box.add_child(_user_title)
	_user_grid = GridContainer.new()
	_user_grid.columns = 4
	_user_grid.add_theme_constant_override("h_separation", 6)
	_user_grid.add_theme_constant_override("v_separation", 6)
	var c2 := CenterContainer.new()
	c2.add_child(_user_grid)
	_scen_box.add_child(c2)
	_scen_text = Label.new()
	_scen_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_scen_text.custom_minimum_size = Vector2(760, 0)
	_scen_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_scen_text.add_theme_font_size_override("font_size", 15)
	_scen_box.add_child(_scen_text)
	_scen_armies = Label.new()
	_scen_armies.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_scen_armies.custom_minimum_size = Vector2(760, 0)
	_scen_armies.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_scen_armies.add_theme_font_size_override("font_size", 13)
	_scen_armies.add_theme_color_override("font_color", HudArt.INK)
	_scen_box.add_child(_scen_armies)
	load_user_battles()


func _scenario_card(b: Button, thumb: Texture2D, title: String, sub: String) -> void:
	## A painted scenario card (kit 2): the picture in the frame's window, the name on its parchment.
	const W := 272.0
	const H := 170.0
	b.custom_minimum_size = Vector2(W, H)
	for st: Array in [["normal", "card"], ["hover", "card_hover"], ["pressed", "card_sel"], ["hover_pressed", "card_sel"]]:
		var sb := StyleBoxTexture.new()
		sb.texture = HudArt.tex("hud2/scenarios/" + String(st[1]))
		b.add_theme_stylebox_override(String(st[0]), sb)
	var pic := HudArt.icon_rect(thumb, 10)
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	pic.position = Vector2(W * 39.0 / 320.0, H * 40.0 / 200.0)
	pic.size = Vector2(W * 113.0 / 320.0, H * 121.0 / 200.0)
	b.add_child(pic)
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	# The parchment right of the picture runs from x 172 to 290 of 320 (frame after that).
	box.position = Vector2(W * 174.0 / 320.0, H * 0.16)
	box.size = Vector2(W * 112.0 / 320.0, H * 0.68)
	b.add_child(box)
	var t := HudArt.ink(Label.new(), 16, HudArt.INK_RED)
	t.text = title
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	t.custom_minimum_size.x = W * 112.0 / 320.0
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(t)
	var l := HudArt.ink(Label.new(), 13, HudArt.INK_SOFT)
	l.text = sub
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = W * 112.0 / 320.0
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(l)


func load_user_battles() -> void:
	## Battles saved from the sandbox (user://battles/*.json), newest names in alphabetical order.
	if _user_grid == null:
		return
	user_battles.clear()
	var dir := DirAccess.open(USER_DIR)
	if dir != null:
		var files := dir.get_files()
		files.sort()
		for f in files:
			if f.ends_with(".json"):
				var rec := GameData.read_json(USER_DIR + "/" + f)
				if rec.has("teams"):
					rec["_file"] = USER_DIR + "/" + f
					user_battles.append(rec)
	_fill_scenario_buttons()


func _fill_scenario_buttons() -> void:
	for c in _scen_grid.get_children():
		c.queue_free()
	for c in _user_grid.get_children():
		c.queue_free()
	_scen_buttons.clear()
	var all := scenarios + user_battles
	for i in all.size():
		var sc: Dictionary = all[i]
		var b := Button.new()
		b.toggle_mode = true
		b.focus_mode = Control.FOCUS_NONE
		var role: String = {"enemy": "DEFEND", "player": "ATTACK", "both": "OPEN BATTLE"}.get(String(sc.get("attacker", "enemy")), "")
		var thumb := HudArt.tex("hud2/scenarios/" + String(sc.get("thumb", sc.get("id", ""))))
		if i < scenarios.size() and thumb != null:
			_scenario_card(b, thumb, String(sc.get("name", "?")), "%s\n%s" % [_map_label(sc), role])
		else:
			b.text = "%s\n%s · %s" % [sc.get("name", "?"), _map_name(sc), role]
			b.icon = HudArt.tex("hud2/icons/scroll_saved")
			b.custom_minimum_size = Vector2(250, 54) if i < scenarios.size() else Vector2(220, 46)
		b.add_theme_color_override("font_pressed_color", HudArt.INK_RED)
		var idx := i
		b.pressed.connect(func() -> void: pick_scenario(idx))
		_scen_buttons.append(b)
		if i < scenarios.size():
			_scen_grid.add_child(b)
		else:
			var row := HBoxContainer.new()
			row.add_child(b)
			var del := Button.new()
			del.text = "✕"
			del.focus_mode = Control.FOCUS_NONE
			del.tooltip_text = "Delete this saved battle"
			var path := String(sc["_file"])
			del.pressed.connect(func() -> void:
				DirAccess.remove_absolute(path)
				load_user_battles())
			row.add_child(del)
			_user_grid.add_child(row)
	_user_title.visible = not user_battles.is_empty()
	_user_title.text = "Your battles (saved from the sandbox)"
	pick_scenario(clampi(scenario_index, 0, maxi(0, all.size() - 1)))


func pick_scenario(i: int) -> void:
	scenario_index = i
	for k in _scen_buttons.size():
		_scen_buttons[k].set_pressed_no_signal(k == i)
	var sc := _current_scenario()
	if sc.is_empty():
		_scen_text.text = "No scenarios."
		_scen_armies.text = ""
		return
	_scen_text.text = String(sc.get("text", ""))
	var lines: Array[String] = []
	for team in 2:
		var count := {}
		var men := 0
		for g: Dictionary in sc["teams"][team]:
			var name := _unit_name(String(g["unit"]))
			count[name] = int(count.get(name, 0)) + 1
			men += int(g.get("size", 8))
		var parts: Array[String] = []
		for k: String in count:
			parts.append("%s ×%d" % [k, count[k]])
		lines.append("%s: %s  (%d men)" % ["You" if team == 0 else "Enemy", ", ".join(parts), men])
	_scen_armies.text = "\n".join(lines)


func _unit_name(id: String) -> String:
	for u in units:
		if u["id"] == id:
			return String(u.get("name", id))
	return id


func map_file() -> String:
	return "" if maps.is_empty() else String(maps[map_index]["file"])


func pick_map(i: int) -> void:
	## Choose a map; its usual armies fill the table (change them freely).
	map_index = i
	for k in _map_buttons.size():
		_map_buttons[k].set_pressed_no_signal(k == i)
	var m: Dictionary = maps[i]
	_map_text.text = String(m.get("text", ""))
	var setup := GameData.read_json(GameData.DATA_DIR + "/" + String(m["file"]))
	if setup.has("armies"):
		apply(setup["armies"])
	set_attacker({"attack": "player", "open": "both"}.get(String(m.get("mode", "defend")), "enemy"))


func options() -> Dictionary:
	var layouts: Array = []
	for p in _layout_pick:
		layouts.append(BattleSetup.LAYOUTS[p.selected])
	return {"attacker": attacker, "ai_style": style, "layouts": layouts, "control": control, "difficulty": difficulty}


func _swap_roles(id: String) -> void:
	## The attacker brings more infantry and the defender more missile troops (zé, 2026-12-08):
	## when the sides swap roles, the two armies swap too.
	var flip := (attacker == "enemy" and id == "player") or (attacker == "player" and id == "enemy")
	if flip:
		var a := armies()
		apply([a[1], a[0]])
	set_attacker(id)


func set_attacker(id: String) -> void:
	attacker = id
	for k: String in _attacker_buttons:
		(_attacker_buttons[k] as Button).set_pressed_no_signal(k == id)


func set_control(id: String) -> void:
	control = id
	for k: String in _control_buttons:
		(_control_buttons[k] as Button).set_pressed_no_signal(k == id)


func set_difficulty(id: String) -> void:
	difficulty = id
	for k: String in _difficulty_buttons:
		(_difficulty_buttons[k] as Button).set_pressed_no_signal(k == id)


func set_style(id: String) -> void:
	style = id
	for k: String in _style_buttons:
		(_style_buttons[k] as Button).set_pressed_no_signal(k == id)


func _choice_row(title: String, items: Array, store: Dictionary, on_pick: Callable) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 6)
	var l := Label.new()
	l.text = title
	l.custom_minimum_size.x = 130 if title.length() > 9 else 70
	l.add_theme_font_size_override("font_size", 13)
	l.add_theme_color_override("font_color", HudArt.INK_SOFT)
	row.add_child(l)
	for it: Array in items:
		var b := Button.new()
		b.toggle_mode = true
		b.focus_mode = Control.FOCUS_NONE
		b.text = it[1]
		b.custom_minimum_size.x = 118
		var ic := HudArt.tex("hud2/icons/ai_" + String(it[0]))
		if ic != null:
			b.icon = ic
		if it.size() > 2:
			b.tooltip_text = it[2]
		b.add_theme_color_override("font_pressed_color", HudArt.INK_RED)
		var id: String = it[0]
		b.pressed.connect(func() -> void: on_pick.call(id))
		row.add_child(b)
		store[id] = b
	return row


func _side(team: int) -> Control:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	var head := Label.new()
	head.text = "Blue army" if team == 0 else "Red army"
	head.add_theme_font_size_override("font_size", 18)
	head.add_theme_color_override("font_color", Color(0.1, 0.22, 0.55) if team == 0 else Color(0.6, 0.12, 0.06))
	col.add_child(head)
	var lrow := HBoxContainer.new()
	lrow.add_theme_constant_override("separation", 8)
	col.add_child(lrow)
	var ll := Label.new()
	ll.text = "Starting formation"
	ll.add_theme_font_size_override("font_size", 12)
	ll.add_theme_color_override("font_color", HudArt.INK_SOFT)
	lrow.add_child(ll)
	var pick := OptionButton.new()
	pick.focus_mode = Control.FOCUS_NONE
	_flat_pick(pick)
	for id: String in BattleSetup.LAYOUTS:
		pick.add_item(id.capitalize())
	pick.tooltip_text = "Line: rows in the middle. Wide: spread across the map. Deep: one group behind the other.\nWings: two wings, open centre. Left / Right: all on one side. Scattered: spread at random."
	lrow.add_child(pick)
	_layout_pick.append(pick)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 4)
	col.add_child(grid)
	for text in ["Troop", "Groups", "Men each", "Rank"]:
		var l := Label.new()
		l.text = text
		l.add_theme_font_size_override("font_size", 12)
		l.add_theme_color_override("font_color", HudArt.INK_SOFT)
		grid.add_child(l)
	for u in units:
		var name := Label.new()
		name.text = String(u.get("name", u["id"]))
		if u.get("_era", "tribal") != "tribal" and not name.text.contains(String(u["_era"]).capitalize()):
			name.text += "  (%s)" % String(u["_era"]).capitalize()
			name.add_theme_color_override("font_color", HudArt.INK_RED)
		name.custom_minimum_size.x = 170
		grid.add_child(name)
		var groups := _spin(0, 8)
		var size := _spin(3, 20)
		var rank := OptionButton.new()
		rank.focus_mode = Control.FOCUS_NONE
		_flat_pick(rank)
		for r in RANKS:
			rank.add_item(r.capitalize())
		grid.add_child(groups)
		grid.add_child(size)
		grid.add_child(rank)
		groups.value_changed.connect(func(_v: float) -> void: _update_totals())
		size.value_changed.connect(func(_v: float) -> void: _update_totals())
		_rows[team].append({"groups": groups, "size": size, "rank": rank})
	var total := Label.new()
	total.add_theme_color_override("font_color", HudArt.INK)
	col.add_child(total)
	_totals.append(total)
	return col


func _flat_pick(o: OptionButton) -> void:
	## Drop-downs in the army table are plain parchment fields like the number boxes: a stone plaque
	## per row made the table too tall, and its frame ran into the arrow.
	var f := _field.duplicate() as StyleBoxFlat
	f.content_margin_top = 4
	f.content_margin_bottom = 4
	f.content_margin_right = 26
	var h := f.duplicate() as StyleBoxFlat
	h.bg_color = Color(1.0, 0.97, 0.88)
	for st in ["normal", "pressed", "focus", "disabled"]:
		o.add_theme_stylebox_override(st, f)
	o.add_theme_stylebox_override("hover", h)
	o.add_theme_stylebox_override("hover_pressed", h)
	o.add_theme_color_override("font_color", HudArt.INK)
	o.add_theme_color_override("font_hover_color", HudArt.INK_RED)
	o.add_theme_color_override("font_pressed_color", HudArt.INK)
	o.custom_minimum_size.x = 104


func _spin(lo: int, hi: int) -> SpinBox:
	var s := SpinBox.new()
	s.min_value = lo
	s.max_value = hi
	s.step = 1
	s.custom_minimum_size.x = 84
	s.get_line_edit().focus_mode = Control.FOCUS_CLICK
	return s


func apply(preset: Array) -> void:
	for team in 2:
		for i in units.size():
			var row: Dictionary = _rows[team][i]
			var entry := {}
			for e: Dictionary in preset[team]:
				if e["unit"] == units[i]["id"]:
					entry = e
			(row["groups"] as SpinBox).set_value_no_signal(int(entry.get("groups", 0)))
			(row["size"] as SpinBox).set_value_no_signal(int(entry.get("size", 6)))
			(row["rank"] as OptionButton).select(RANKS.find(String(entry.get("rank", "recruit"))))
	_update_totals()


func armies() -> Array:
	var out: Array = [[], []]
	for team in 2:
		for i in units.size():
			var row: Dictionary = _rows[team][i]
			var n := int((row["groups"] as SpinBox).value)
			if n > 0:
				out[team].append({"unit": units[i]["id"], "groups": n, "size": int((row["size"] as SpinBox).value),
					"rank": RANKS[(row["rank"] as OptionButton).selected], "era": String(units[i].get("_era", "tribal"))})
	return out


func _update_totals() -> void:
	var a := armies()
	for team in _totals.size():
		var groups := 0
		for e: Dictionary in a[team]:
			groups += int(e["groups"])
		_totals[team].text = "%d groups, %d men" % [groups, BattleSetup.count_men(a[team])]
