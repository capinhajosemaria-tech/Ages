class_name SetupScreen
extends MarginContainer
## Before a battle, over the whole window (0.2.4.2). Scenarios: ready-made battles (map, both armies in formation, who attacks), plus
## the ones saved from the sandbox. Sandbox: pick the map, who attacks, the enemy's behaviour and both
## armies (groups, men, rank) freely; while deploying both armies can be placed and the battle saved.

signal fight(armies: Array, map_file: String, options: Dictionary)
signal closed
signal main_menu
signal stats_pressed
signal settings_pressed

const RANKS := ["recruit", "veteran", "elite"]
const USER_DIR := "user://battles"
## Built-in scenarios (data/common/scenarios.json) and zé's own saved battles.
var scenarios: Array = []
var user_battles: Array = []
var scenario_index := 0
var mode := "scenarios"
var _mode_buttons: Dictionary = {}
var _scen_box: HBoxContainer
var _sand_box: Control
var _scen_grid: GridContainer
var _user_grid: GridContainer
var _user_title: Label
var _briefing: BriefingPanel
var _scen_buttons: Array[Button] = []
var _heads: Array[Control] = []
var _back: Button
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
const HOURS := [["map", "Map's own", "Every map has its hour."], ["dawn", "Dawn", "The sun comes up."], ["day", "Day", "The middle of the day."],
	["dusk", "Dusk", "Low sun and long shadows."], ["night", "Night", "Moonlight, fires and torches."]]
const HOUR_OF := {"dawn": 6.8, "day": 12.5, "dusk": 19.0, "night": 22.5}
var control := "player"
var hour := "map"
var _hour_buttons: Dictionary = {}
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
	theme = HudTheme.night()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side: Array in [["left", 80], ["right", 80], ["top", 44], ["bottom", 36]]:
		add_theme_constant_override("margin_" + String(side[0]), side[1])
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 20)
	add_child(box)
	box.add_child(_build_header())
	var body := MarginContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(body)
	_scen_box = HBoxContainer.new()
	_scen_box.add_theme_constant_override("separation", 30)
	_scen_box.alignment = BoxContainer.ALIGNMENT_CENTER
	body.add_child(_scen_box)
	_build_scenarios()
	_sand_box = _build_sandbox()
	body.add_child(_sand_box)
	box.add_child(_build_footer())
	if maps.is_empty():
		apply(PRESETS["Small raid"])
	else:
		pick_map(0)
	set_mode("scenarios" if not scenarios.is_empty() else "sandbox")


func _build_header() -> Control:
	## The screen's name, its two halves (ready-made battles, your own) and the way to the numbers.
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	var title := HudArt.title(Label.new(), 46, HudArt.CREAM)
	title.text = "Combat Simulator"
	title.add_theme_constant_override("outline_size", 8)
	title.add_theme_color_override("font_outline_color", Color(0.13, 0.05, 0.03, 0.6))
	row.add_child(title)
	var gap := Control.new()
	gap.custom_minimum_size.x = 30
	row.add_child(gap)
	for it: Array in [["scenarios", "Scenarios"], ["sandbox", "Sandbox"]]:
		var b := Button.new()
		b.toggle_mode = true
		b.focus_mode = Control.FOCUS_NONE
		b.text = it[1]
		b.custom_minimum_size = Vector2(190, 50)
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		b.add_theme_font_override("font", HudArt.title_font())
		b.add_theme_font_size_override("font_size", 21)
		var id: String = it[0]
		b.pressed.connect(func() -> void: set_mode(id))
		row.add_child(b)
		_mode_buttons[id] = b
	var spring := Control.new()
	spring.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spring)
	var stats := Button.new()
	stats.text = "Troop stats"
	stats.tooltip_text = "Change the numbers of every troop, ability and combat rule"
	stats.focus_mode = Control.FOCUS_NONE
	stats.custom_minimum_size = Vector2(150, 46)
	stats.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	stats.pressed.connect(func() -> void: stats_pressed.emit())
	row.add_child(stats)
	var tune := Button.new()
	tune.text = "Settings"
	tune.tooltip_text = "Music, screen and graphics"
	tune.focus_mode = Control.FOCUS_NONE
	tune.custom_minimum_size = Vector2(130, 46)
	tune.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tune.pressed.connect(func() -> void: settings_pressed.emit())
	row.add_child(tune)
	# The music button of the battle screen sits in the corner beyond.
	var corner := Control.new()
	corner.custom_minimum_size.x = 10
	row.add_child(corner)
	_heads.append(row)
	return row


func _build_footer() -> Control:
	## The way out on the left, how the battle is played in the middle, and to the field on the right.
	var strip := PanelContainer.new()
	strip.add_theme_stylebox_override("panel", HudTheme.dark(Color(0.07, 0.035, 0.025, 0.72), Color(0.62, 0.42, 0.26, 0.4), 20.0, 14.0))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	strip.add_child(row)
	# One over the other: side by side they pushed "To the field" off the screen.
	var ways := VBoxContainer.new()
	ways.alignment = BoxContainer.ALIGNMENT_CENTER
	ways.add_theme_constant_override("separation", 6)
	row.add_child(ways)
	var menu := Button.new()
	menu.text = "Main menu"
	menu.focus_mode = Control.FOCUS_NONE
	menu.custom_minimum_size = Vector2(140, 42)
	menu.pressed.connect(func() -> void: main_menu.emit())
	ways.add_child(menu)
	_back = Button.new()
	_back.text = "Back to the battle"
	_back.focus_mode = Control.FOCUS_NONE
	_back.custom_minimum_size = Vector2(150, 42)
	_back.visible = false
	_back.pressed.connect(func() -> void: closed.emit())
	ways.add_child(_back)
	var middle := HBoxContainer.new()
	middle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	middle.alignment = BoxContainer.ALIGNMENT_CENTER
	middle.add_theme_constant_override("separation", 30)
	row.add_child(middle)
	middle.add_child(SetupWidgets.choices("Control", CONTROLS, _control_buttons, func(id: String) -> void: set_control(id)))
	middle.add_child(SetupWidgets.choices("Difficulty", DIFFICULTIES, _difficulty_buttons, func(id: String) -> void: set_difficulty(id)))
	middle.add_child(SetupWidgets.choices("Hour", HOURS, _hour_buttons, func(id: String) -> void: set_hour(id)))
	set_hour("map")
	set_control("player")
	set_difficulty("easier")
	var go := HudTheme.primary(Button.new(), 26)
	go.text = "To the field"
	go.focus_mode = Control.FOCUS_NONE
	go.custom_minimum_size = Vector2(280, 66)
	go.pressed.connect(_go)
	row.add_child(go)
	_heads.append(strip)
	return strip


func can_go_back(on: bool) -> void:
	## Opened in the middle of a battle: there is a battle to go back to.
	_back.visible = on


func arrive() -> void:
	## The screen comes in: title from above, the row of buttons from below, the cards one by one.
	Motion.rise(_heads[0], 0.0, Vector2(0, -24))
	Motion.rise(_heads[1], 0.1, Vector2(0, 30))
	if mode == "scenarios":
		Motion.rise_all(_scen_buttons.map(func(b: Button) -> Control: return b.get_parent() if b.has_meta("row") else b), 0.045, 0.05)
		Motion.rise(_briefing, 0.2, Vector2(40, 0))
	else:
		Motion.rise(_sand_box, 0.05)


func _build_sandbox() -> Control:
	## The table of armies, on parchment.
	var sheet := PanelContainer.new()
	sheet.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	sheet.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sheet.add_theme_stylebox_override("panel", HudArt.sheet(2))
	var th := HudTheme.make()
	# Smaller stone buttons here: the table has many rows.
	for type in ["Button", "OptionButton"]:
		for st: Array in [["normal", ""], ["hover", "hover"], ["pressed", "pressed"], ["hover_pressed", "pressed"]]:
			th.set_stylebox(st[0], type, HudArt.button(st[1], 8, 16))
		th.set_constant("icon_max_width", type, 30)
	var edit := (th.get_stylebox("normal", "LineEdit") as StyleBoxFlat).duplicate() as StyleBoxFlat
	edit.set_border_width_all(1)
	edit.set_content_margin_all(2)
	edit.content_margin_left = 6
	th.set_stylebox("normal", "LineEdit", edit)
	th.set_stylebox("focus", "LineEdit", edit)
	_field = edit
	sheet.theme = th
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	sheet.add_child(box)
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
			b.custom_minimum_size = Vector2(190, 58)
			b.text = "%s\n%s" % [m["name"], {"defend": "Defend", "attack": "Attack", "open": "Open battle"}.get(String(m["mode"]), "")]
			var idx := i
			b.pressed.connect(func() -> void: pick_map(idx))
			mrow.add_child(b)
			_map_buttons.append(b)
		_map_text = HudArt.ink(Label.new(), 18)
		_map_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_map_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_map_text.custom_minimum_size.x = 1200
		box.add_child(_map_text)
	box.add_child(SetupWidgets.choice_row("Who attacks", ATTACKERS, _attacker_buttons, func(id: String) -> void: _swap_roles(id)))
	box.add_child(SetupWidgets.choice_row("Enemy behaviour", STYLES, _style_buttons, func(id: String) -> void: set_style(id)))
	set_attacker("enemy")
	set_style("balanced")
	var presets := HBoxContainer.new()
	presets.alignment = BoxContainer.ALIGNMENT_CENTER
	presets.add_theme_constant_override("separation", 8)
	box.add_child(presets)
	presets.add_child(SetupWidgets.row_title("Armies"))
	for name: String in PRESETS:
		var b := Button.new()
		b.text = name
		b.focus_mode = Control.FOCUS_NONE
		var n := name
		b.pressed.connect(func() -> void: apply(PRESETS[n]))
		presets.add_child(b)
	box.add_child(HudTheme.rule(0, HudArt.INK_SOFT))
	var sides := HBoxContainer.new()
	sides.alignment = BoxContainer.ALIGNMENT_CENTER
	sides.add_theme_constant_override("separation", 70)
	box.add_child(sides)
	for team in 2:
		sides.add_child(_side(team))
	var tip := HudArt.ink(Label.new(), 17, HudArt.INK_SOFT)
	tip.text = "While deploying you can pick and place the enemy too, then Save battle to keep it under Scenarios > Your battles."
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(tip)
	return sheet


func _go() -> void:
	if mode == "sandbox":
		fight.emit(armies(), map_file(), options())
		return
	var sc := _current_scenario()
	if sc.is_empty():
		return
	var opts := {"attacker": String(sc.get("attacker", "enemy")), "ai_style": String(sc.get("ai_style", "balanced")),
		"teams": sc["teams"], "scenario": String(sc.get("name", "")), "control": control, "difficulty": difficulty}
	if hour != "map":
		opts["hour"] = HOUR_OF[hour]
	elif sc.has("hour"):
		opts["hour"] = sc["hour"]
	if sc.get("turned", false):
		opts["turned"] = true
	if sc.has("deploy_line"):
		opts["deploy_line"] = sc["deploy_line"]
	fight.emit([], _scenario_map_file(sc), opts)


func set_mode(id: String) -> void:
	var other := id != mode
	mode = id
	for k: String in _mode_buttons:
		(_mode_buttons[k] as Button).set_pressed_no_signal(k == id)
	_scen_box.visible = id == "scenarios"
	_sand_box.visible = id == "sandbox"
	if other and is_visible_in_tree():
		Motion.rise(_scen_box if id == "scenarios" else _sand_box, 0.0, Vector2(-30 if id == "scenarios" else 30, 0))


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
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size.x = 1100
	_scen_box.add_child(scroll)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 18)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list.alignment = BoxContainer.ALIGNMENT_CENTER
	scroll.add_child(list)
	_scen_grid = GridContainer.new()
	_scen_grid.columns = 3
	_user_grid = GridContainer.new()
	_user_grid.columns = 3
	_user_title = HudArt.title(Label.new(), 22, HudArt.CREAM)
	_user_title.text = "Your battles"
	for grid: GridContainer in [_scen_grid, _user_grid]:
		grid.add_theme_constant_override("h_separation", 18)
		grid.add_theme_constant_override("v_separation", 18)
	list.add_child(_scen_grid)
	list.add_child(_user_title)
	list.add_child(_user_grid)
	_briefing = BriefingPanel.new()
	_briefing.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_scen_box.add_child(_briefing)
	load_user_battles()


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
		var mine := i >= scenarios.size()
		var b := ScenarioCard.make(_photo_of(sc), String(sc.get("name", "?")), _map_name(sc) if mine else _map_label(sc),
			String(sc.get("attacker", "enemy")), Vector2(300, 130) if mine else Vector2(352, 256))
		var idx := i
		b.pressed.connect(func() -> void: pick_scenario(idx))
		_scen_buttons.append(b)
		if not mine:
			_scen_grid.add_child(b)
			continue
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		b.set_meta("row", true)
		row.add_child(b)
		var del := Button.new()
		del.text = "✕"
		del.focus_mode = Control.FOCUS_NONE
		del.custom_minimum_size.x = 44
		del.tooltip_text = "Delete this saved battle"
		var path := String(sc["_file"])
		del.pressed.connect(func() -> void:
			DirAccess.remove_absolute(path)
			load_user_battles())
		row.add_child(del)
		_user_grid.add_child(row)
	_user_title.visible = not user_battles.is_empty()
	pick_scenario(clampi(scenario_index, 0, maxi(0, all.size() - 1)))


func _photo_of(sc: Dictionary) -> Texture2D:
	## Its own picture, or that of a ready-made battle on the same map.
	var own := ScenarioCard.photo(String(sc.get("id", "")))
	if own != null:
		return own
	for other: Dictionary in scenarios:
		if _scenario_map_file(other) == _scenario_map_file(sc) and other.get("attacker", "") == sc.get("attacker", ""):
			return ScenarioCard.photo(String(other["id"]))
	for other: Dictionary in scenarios:
		if _scenario_map_file(other) == _scenario_map_file(sc):
			return ScenarioCard.photo(String(other["id"]))
	return null


func pick_scenario(i: int) -> void:
	scenario_index = i
	for k in _scen_buttons.size():
		_scen_buttons[k].set_pressed_no_signal(k == i)
	var sc := _current_scenario()
	if sc.is_empty():
		_briefing.show_battle("No scenarios", "", "", null, [])
		return
	var sides: Array = []
	for team in 2:
		var count := {}
		var men := 0
		for g: Dictionary in sc["teams"][team]:
			var id := String(g["unit"])
			count[id] = int(count.get(id, 0)) + 1
			men += int(g.get("size", 8))
		sides.append({"men": men, "units": count.keys().map(func(id: String) -> Array: return [id, _unit_name(id), count[id]])})
	_briefing.show_battle(String(sc.get("name", "?")), String(sc.get("text", "")), String(sc.get("attacker", "enemy")), _photo_of(sc), sides)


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
	var out := {"attacker": attacker, "ai_style": style, "layouts": layouts, "control": control, "difficulty": difficulty}
	if hour != "map":
		out["hour"] = HOUR_OF[hour]
	return out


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


func set_hour(id: String) -> void:
	hour = id
	for k: String in _hour_buttons:
		(_hour_buttons[k] as Button).set_pressed_no_signal(k == id)


func set_style(id: String) -> void:
	style = id
	for k: String in _style_buttons:
		(_style_buttons[k] as Button).set_pressed_no_signal(k == id)


func _side(team: int) -> Control:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	var head := Label.new()
	head.text = "Blue army" if team == 0 else "Red army"
	head.add_theme_font_size_override("font_size", 22)
	head.add_theme_color_override("font_color", Color(0.1, 0.22, 0.55) if team == 0 else Color(0.6, 0.12, 0.06))
	col.add_child(head)
	var lrow := HBoxContainer.new()
	lrow.add_theme_constant_override("separation", 8)
	col.add_child(lrow)
	var ll := Label.new()
	ll.text = "Starting formation"
	ll.add_theme_font_size_override("font_size", 17)
	ll.add_theme_color_override("font_color", HudArt.INK_SOFT)
	lrow.add_child(ll)
	var pick := OptionButton.new()
	pick.focus_mode = Control.FOCUS_NONE
	SetupWidgets.flat_pick(pick, _field)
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
		l.add_theme_font_size_override("font_size", 17)
		l.add_theme_color_override("font_color", HudArt.INK_SOFT)
		grid.add_child(l)
	for u in units:
		var name := Label.new()
		name.text = String(u.get("name", u["id"]))
		if u.get("_era", "tribal") != "tribal" and not name.text.contains(String(u["_era"]).capitalize()):
			name.text += "  (%s)" % String(u["_era"]).capitalize()
			name.add_theme_color_override("font_color", HudArt.INK_RED)
		name.custom_minimum_size.x = 210
		grid.add_child(name)
		var groups := SetupWidgets.spin(0, 8)
		var size := SetupWidgets.spin(3, 20)
		var rank := OptionButton.new()
		rank.focus_mode = Control.FOCUS_NONE
		SetupWidgets.flat_pick(rank, _field)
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
