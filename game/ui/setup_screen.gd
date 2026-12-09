class_name SetupScreen
extends PanelContainer
## Choose both armies before a battle: for each troop type, how many groups, men per group and rank.
## Test tool for the combat prototype, so scenarios are quick to try.

signal fight(armies: Array, map_file: String, options: Dictionary)
signal closed

const RANKS := ["recruit", "veteran", "elite"]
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
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.09, 0.08, 0.07, 0.95)
	sb.border_color = Color(0.96, 0.83, 0.48, 0.8)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(10)
	sb.set_content_margin_all(22)
	sb.shadow_color = Color(0, 0, 0, 0.5)
	sb.shadow_size = 12
	add_theme_stylebox_override("panel", sb)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	add_child(box)
	# The game's wordmark on top (zé's final logo, 2026-12-09), then the screen's own title.
	var logo := TextureRect.new()
	logo.texture = load("res://assets/ui/strata_wordmark.png")
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.custom_minimum_size = Vector2(0, 150)
	box.add_child(logo)
	var title := Label.new()
	title.text = "Battle Simulator · Choose the armies"
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", Color(0.96, 0.83, 0.48))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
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
			b.text = "%s\n%s" % [m["name"], "DEFEND" if m["mode"] == "defend" else "ATTACK"]
			b.add_theme_color_override("font_pressed_color", Color(1, 0.9, 0.55))
			var idx := i
			b.pressed.connect(func() -> void: pick_map(idx))
			mrow.add_child(b)
			_map_buttons.append(b)
		_map_text = Label.new()
		_map_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_map_text.add_theme_font_size_override("font_size", 13)
		_map_text.add_theme_color_override("font_color", Color(0.85, 0.82, 0.75))
		box.add_child(_map_text)
	box.add_child(_choice_row("Who attacks", ATTACKERS, _attacker_buttons, func(id: String) -> void: _swap_roles(id)))
	box.add_child(_choice_row("Enemy behaviour", STYLES, _style_buttons, func(id: String) -> void: set_style(id)))
	set_attacker("enemy")
	set_style("balanced")
	var plabel := Label.new()
	plabel.text = "Armies"
	plabel.add_theme_font_size_override("font_size", 12)
	plabel.add_theme_color_override("font_color", Color(0.75, 0.72, 0.65))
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
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 12)
	box.add_child(buttons)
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
	go.add_theme_color_override("font_color", Color(1, 0.9, 0.55))
	go.pressed.connect(func() -> void: fight.emit(armies(), map_file(), options()))
	buttons.add_child(go)
	if maps.is_empty():
		apply(PRESETS["Small raid"])
	else:
		pick_map(0)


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
	set_attacker("player" if m.get("mode", "defend") == "attack" else "enemy")


func options() -> Dictionary:
	var layouts: Array = []
	for p in _layout_pick:
		layouts.append(BattleSetup.LAYOUTS[p.selected])
	return {"attacker": attacker, "ai_style": style, "layouts": layouts}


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
	l.custom_minimum_size.x = 130
	l.add_theme_font_size_override("font_size", 13)
	l.add_theme_color_override("font_color", Color(0.75, 0.72, 0.65))
	row.add_child(l)
	for it: Array in items:
		var b := Button.new()
		b.toggle_mode = true
		b.focus_mode = Control.FOCUS_NONE
		b.text = it[1]
		b.custom_minimum_size.x = 118
		if it.size() > 2:
			b.tooltip_text = it[2]
		b.add_theme_color_override("font_pressed_color", Color(1, 0.9, 0.55))
		var id: String = it[0]
		b.pressed.connect(func() -> void: on_pick.call(id))
		row.add_child(b)
		store[id] = b
	return row


func _side(team: int) -> Control:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	var head := Label.new()
	head.text = "Your army" if team == 0 else "Enemy army (AI)"
	head.add_theme_font_size_override("font_size", 18)
	head.add_theme_color_override("font_color", Color(0.45, 0.65, 1.0) if team == 0 else Color(1.0, 0.45, 0.38))
	col.add_child(head)
	var lrow := HBoxContainer.new()
	lrow.add_theme_constant_override("separation", 8)
	col.add_child(lrow)
	var ll := Label.new()
	ll.text = "Starting formation"
	ll.add_theme_font_size_override("font_size", 12)
	ll.add_theme_color_override("font_color", Color(0.75, 0.72, 0.65))
	lrow.add_child(ll)
	var pick := OptionButton.new()
	pick.focus_mode = Control.FOCUS_NONE
	for id: String in BattleSetup.LAYOUTS:
		pick.add_item(id.capitalize())
	pick.tooltip_text = "Line: rows in the middle. Wide: spread across the map. Deep: one group behind the other.\nWings: two wings, open centre. Left / Right: all on one side. Scattered: spread at random."
	lrow.add_child(pick)
	_layout_pick.append(pick)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 6)
	col.add_child(grid)
	for text in ["Troop", "Groups", "Men each", "Rank"]:
		var l := Label.new()
		l.text = text
		l.add_theme_font_size_override("font_size", 12)
		l.add_theme_color_override("font_color", Color(0.75, 0.72, 0.65))
		grid.add_child(l)
	for u in units:
		var name := Label.new()
		name.text = String(u.get("name", u["id"]))
		if u.get("_era", "tribal") != "tribal" and not name.text.contains(String(u["_era"]).capitalize()):
			name.text += "  (%s)" % String(u["_era"]).capitalize()
			name.add_theme_color_override("font_color", Color(0.85, 0.75, 0.55))
		name.custom_minimum_size.x = 170
		grid.add_child(name)
		var groups := _spin(0, 8)
		var size := _spin(3, 20)
		var rank := OptionButton.new()
		rank.focus_mode = Control.FOCUS_NONE
		for r in RANKS:
			rank.add_item(r.capitalize())
		grid.add_child(groups)
		grid.add_child(size)
		grid.add_child(rank)
		groups.value_changed.connect(func(_v: float) -> void: _update_totals())
		size.value_changed.connect(func(_v: float) -> void: _update_totals())
		_rows[team].append({"groups": groups, "size": size, "rank": rank})
	var total := Label.new()
	total.add_theme_color_override("font_color", Color(0.85, 0.82, 0.75))
	col.add_child(total)
	_totals.append(total)
	return col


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
