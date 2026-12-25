class_name StatsScreen
extends PanelContainer
## Unit stats (0.1.26 test mode, zé): every number of every troop, ability and combat rule, to tune
## the battles by hand. Changes are kept in user://stats.json (GameData.USER_STATS) and apply from
## the next battle started. Export writes them to a file for Claude to make them the game's numbers.

signal closed
signal saved

## The rules most worth tuning, shown first with a short explanation; every other rule follows.
const MAIN_RULES := [
	["hit_chance", "Chance a shot hits"],
	["melee_block", "Chance a man without a shield blocks a blow from the front"],
	["shield_block_melee", "Chance a shield blocks a blow from the front"],
	["shield_block_missile", "Chance a shield blocks a shot from the front"],
	["crit_chance", "Chance a blow or shot that lands is a critical"],
	["crit_melee", "Critical blow: times the damage"],
	["crit_missile", "Critical shot: times the damage"],
	["flank_damage", "Blows from the side: times the damage"],
	["rear_damage", "Blows from behind: times the damage"],
	["height_damage", "From higher ground: times the damage"],
	["planted_damage", "A standing line strikes what comes at its front: times the damage"],
	["defensive_melee", "Hold (defensive stance): blows taken, times"],
	["defensive_missile", "Hold (defensive stance): shots taken, times"],
	["brace_counter", "Charging a standing line: counter blow, times the defender's damage"],
	["defensive_brace", "... more counter blow when the line is on Hold"],
	["melee_attackers", "How many can strike one man from the front"],
	["defend_front_attackers", "... a Hold or Shield Wall line across a narrow place"],
	["fight_min", "Lowest fighting strength (low morale, flanked, outnumbered)"],
	["outnumber_fight", "Fighting strength when badly outnumbered"],
	["morale_per_hit", "Morale lost per blow taken"],
	["morale_per_death", "Morale lost per man killed"],
	["walk_mult", "Walking speed, times the troop's speed"],
	["run_mult", "Running speed, times the troop's speed"],
	["ranged_melee_damage", "Missile troops hand to hand, times their damage (if no melee_damage)"],
	["forest_cover", "Shots into a forest: times the hit chance"],
	["ai_strength_easier", "Difficulty 'AI a bit weaker': red army's damage, times"],
	["ai_strength_easy", "Difficulty 'AI weaker': red army's damage, times"],
	["brawl", "Bad North melee on (1) or off (0)"],
	["brawl_radius", "Melee: how far (m) a man looks for a free foe"],
	["brawl_leash", "Melee: how far (m) a man may stray from his place"],
	["brawl_memory", "Melee: seconds after the last blow before the men re-form"],
]
const UNIT_HELP := {
	"hp": "Life", "damage": "Damage per blow (or per shot for missile troops)", "attack_time": "Seconds between blows or shots",
	"range": "Reach (m): spear length, or missile range", "speed": "Base pace (m/s)", "morale": "Morale",
	"armor": "Armour: taken off every blow", "melee_damage": "Missile troops: damage per blow hand to hand",
	"melee_attack_time": "Missile troops: seconds between blows hand to hand",
	"shield": "Has a shield (1) or not (0)", "anti_cavalry": "Strong against chariots and horses (1) or not (0)",
}

var _base: GameData
var _base_rules: Dictionary
## What zé changed: {"units": {id: {key: v}}, "abilities": {...}, "rules": {...}}.
var stats: Dictionary = {}
var _tab := "compare"
var _pick: OptionButton
var _filter: LineEdit
var _grid: GridContainer
var _scroll: ScrollContainer
var _compare: VBoxContainer
var _ids: Array[String] = []
var _note: Label
var _tab_buttons: Dictionary = {}


func _ready() -> void:
	_base = GameData.new()
	var was := GameData.use_user_stats
	GameData.use_user_stats = false
	_base = GameData.load_all()
	_base_rules = BattleSim.load_rules()
	GameData.use_user_stats = was
	stats = GameData.user_stats()
	for k in ["units", "abilities", "rules"]:
		if not stats.has(k):
			stats[k] = {}
	add_theme_stylebox_override("panel", HudArt.sheet(6))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	add_child(box)
	var title := HudArt.title(Label.new(), 38)
	title.text = "Troop stats"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	var tip := Label.new()
	tip.text = "These numbers count for the whole game: every battle, your troops and the enemy's. Numbers you changed show in red, beside the game's own; saved changes apply from the next battle."
	tip.add_theme_font_size_override("font_size", 18)
	tip.add_theme_color_override("font_color", HudArt.INK_SOFT)
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip.custom_minimum_size.x = 1240
	box.add_child(tip)
	var tabs := HBoxContainer.new()
	tabs.alignment = BoxContainer.ALIGNMENT_CENTER
	tabs.add_theme_constant_override("separation", 8)
	box.add_child(tabs)
	for it: Array in [["compare", "Compare"], ["units", "Change a troop"], ["abilities", "Abilities"], ["rules", "Combat rules"]]:
		var b := Button.new()
		b.text = it[1]
		b.toggle_mode = true
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(170, 40)
		b.add_theme_color_override("font_pressed_color", HudArt.INK_RED)
		var id: String = it[0]
		b.pressed.connect(func() -> void: set_tab(id))
		tabs.add_child(b)
		_tab_buttons[id] = b
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	box.add_child(row)
	_pick = OptionButton.new()
	_pick.focus_mode = Control.FOCUS_NONE
	_pick.custom_minimum_size.x = 260
	_pick.item_selected.connect(func(_i: int) -> void: _fill())
	row.add_child(_pick)
	_filter = LineEdit.new()
	_filter.placeholder_text = "Find a rule…"
	_filter.custom_minimum_size.x = 260
	_filter.text_changed.connect(func(_t: String) -> void: _fill())
	row.add_child(_filter)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(1240, 560)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	_scroll = scroll
	_compare = VBoxContainer.new()
	_compare.custom_minimum_size = Vector2(1240, 560)
	_compare.add_theme_constant_override("separation", 10)
	box.add_child(_compare)
	_grid = GridContainer.new()
	_grid.columns = 4
	_grid.add_theme_constant_override("h_separation", 14)
	_grid.add_theme_constant_override("v_separation", 4)
	scroll.add_child(_grid)
	_note = Label.new()
	_note.add_theme_font_size_override("font_size", 18)
	_note.add_theme_color_override("font_color", HudArt.INK_RED)
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_note)
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 10)
	box.add_child(buttons)
	for it: Array in [["Reset this", "Put this troop or ability (or every rule) back to the game's numbers", _reset_this],
			["Reset all", "Put every number back to the game's", _reset_all],
			["Export", "Write your numbers to a file on the Desktop, to send to Claude", _export],
			["Save", "Keep the changes (they apply from the next battle)", _save],
			["Close", "Close without saving the last changes", func() -> void: closed.emit()]]:
		var b := Button.new()
		b.text = it[0]
		b.tooltip_text = it[1]
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(130, 40)
		b.pressed.connect(it[2])
		buttons.add_child(b)
	set_tab("compare")


func _height() -> float:
	## What is left for the table when the window, or a large interface, leaves less.
	return clampf(get_viewport_rect().size.y - 420.0, 260.0, 560.0)


func open() -> void:
	for table: Control in [_scroll, _compare]:
		table.custom_minimum_size.y = _height()
	stats = GameData.user_stats()
	for k in ["units", "abilities", "rules"]:
		if not stats.has(k):
			stats[k] = {}
	_note.text = ""
	_fill()
	visible = true


func set_tab(id: String) -> void:
	_tab = id
	for k: String in _tab_buttons:
		(_tab_buttons[k] as Button).set_pressed_no_signal(k == id)
	_pick.clear()
	_ids.clear()
	if id == "units":
		for era in ["tribal", "bronze"]:
			for u: Dictionary in _base.rosters.get(era, []):
				if not u["id"] in _ids:
					_ids.append(String(u["id"]))
					_pick.add_item("%s  (%s)" % [u.get("name", u["id"]), era.capitalize()])
	elif id == "abilities":
		for a: String in _base.abilities:
			_ids.append(a)
			_pick.add_item(String(_base.abilities[a].get("name", a)))
	_pick.visible = id in ["units", "abilities"]
	_scroll.visible = id != "compare"
	_compare.visible = id == "compare"
	_filter.visible = id == "rules"
	_fill()


func _record(id: String) -> Dictionary:
	if _tab == "units":
		for era in ["tribal", "bronze"]:
			for u: Dictionary in _base.rosters.get(era, []):
				if u["id"] == id:
					return u
		return {}
	return _base.abilities.get(id, {})


func _fill_compare() -> void:
	## Every troop side by side with your numbers in place, in the game's own ages.
	for c in _compare.get_children():
		c.queue_free()
	var rules := _base_rules.duplicate()
	rules.merge(stats["rules"], true)
	for era: String in ["tribal", "bronze"]:
		_compare.add_child(_label(era.capitalize(), 24, HudArt.INK_RED))
		var rows: Array = []
		for u: Dictionary in _base.rosters.get(era, []):
			var rec := u.duplicate()
			rec.merge(stats["units"].get(u["id"], {}), true)
			rows.append([rec, "Missile" if UnitTable.shoots(u) else "Melee"])
		_compare.add_child(UnitTable.make(rows, rules, "Kind"))
	_compare.add_child(_label("DPS is damage per second when every blow lands. The best number of each column is in green.", 18, HudArt.INK_SOFT))


func _fill() -> void:
	if _tab == "compare":
		_fill_compare()
		return
	for c in _grid.get_children():
		c.queue_free()
	for t in ["Number", "Yours", "Game's", "What it does"]:
		_grid.add_child(_label(t, 17, HudArt.INK_SOFT))
	if _tab == "rules":
		var shown := {}
		var keys: Array = []
		for r: Array in MAIN_RULES:
			keys.append(r[0])
			shown[r[0]] = r[1]
		var rest: Array = []
		for k: String in _base_rules:
			if not k.begins_with("_") and not shown.has(k) and _is_number(_base_rules[k]):
				rest.append(k)
		rest.sort()
		keys.append_array(rest)
		var f := _filter.text.strip_edges().to_lower()
		for k: String in keys:
			if not _base_rules.has(k):
				continue
			if f != "" and not k.contains(f) and not String(shown.get(k, "")).to_lower().contains(f):
				continue
			_row("rules", "", k, float(_base_rules[k]), String(shown.get(k, "")))
		return
	if _pick.selected < 0 or _pick.selected >= _ids.size():
		return
	var id := _ids[_pick.selected]
	var rec := _record(id)
	for k: String in rec:
		if k.begins_with("_") or k in ["era"]:
			continue
		var v: Variant = rec[k]
		if typeof(v) == TYPE_BOOL:
			_row(_tab, id, k, 1.0 if v else 0.0, String(UNIT_HELP.get(k, "")), true)
		elif _is_number(v):
			_row(_tab, id, k, float(v), String(UNIT_HELP.get(k, "")))


static func _is_number(v: Variant) -> bool:
	return typeof(v) == TYPE_FLOAT or typeof(v) == TYPE_INT


func _row(section: String, id: String, key: String, base: float, help: String, flag := false) -> void:
	var store: Dictionary = stats[section] if section == "rules" else stats[section].get(id, {})
	var mine: float = float(store.get(key, base)) if not flag else (1.0 if store.get(key, base > 0.5) else 0.0)
	var name := _label(key, 19, HudArt.INK)
	name.custom_minimum_size.x = 240
	_grid.add_child(name)
	var spin := SpinBox.new()
	spin.min_value = 0.0
	spin.max_value = 1.0 if flag else 100000.0
	spin.step = 1.0 if flag else 0.01
	spin.allow_greater = not flag
	spin.custom_minimum_size.x = 120
	spin.value = mine
	spin.get_line_edit().focus_mode = Control.FOCUS_CLICK
	_grid.add_child(spin)
	var game := _label(_num(base), 19, HudArt.INK_SOFT)
	game.custom_minimum_size.x = 70
	_grid.add_child(game)
	var h := _label(help, 18, HudArt.INK_SOFT)
	h.custom_minimum_size.x = 700
	h.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_grid.add_child(h)
	_mark(name, spin, base)
	spin.value_changed.connect(func(v: float) -> void:
		_store(section, id, key, v, base, flag)
		_mark(name, spin, base))


func _mark(name: Label, spin: SpinBox, base: float) -> void:
	var changed := absf(spin.value - base) > 0.0001
	name.add_theme_color_override("font_color", HudArt.INK_RED if changed else HudArt.INK)
	spin.get_line_edit().add_theme_color_override("font_color", HudArt.INK_RED if changed else HudArt.INK)


func _store(section: String, id: String, key: String, v: float, base: float, flag: bool) -> void:
	var store: Dictionary
	if section == "rules":
		store = stats["rules"]
	else:
		if not stats[section].has(id):
			stats[section][id] = {}
		store = stats[section][id]
	if absf(v - base) < 0.0001:
		store.erase(key)
	elif flag:
		store[key] = v > 0.5
	else:
		store[key] = int(v) if is_equal_approx(v, roundf(v)) and is_equal_approx(base, roundf(base)) else v
	if section != "rules" and store.is_empty():
		stats[section].erase(id)
	_note.text = "Not saved yet."


static func _num(v: float) -> String:
	return str(int(v)) if is_equal_approx(v, roundf(v)) else ("%.3f" % v).rstrip("0")


func _label(t: String, size: int, col: Color) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	return l


func _reset_this() -> void:
	if _tab == "rules":
		stats["rules"] = {}
	elif _tab == "compare":
		_note.text = "Pick a troop or an ability first (the other tabs)."
		return
	elif _pick.selected >= 0 and _pick.selected < _ids.size():
		stats[_tab].erase(_ids[_pick.selected])
	_note.text = "Not saved yet."
	_fill()


func _reset_all() -> void:
	stats = {"units": {}, "abilities": {}, "rules": {}}
	_note.text = "Every number back to the game's. Not saved yet."
	_fill()


func _changes() -> int:
	var n: int = (stats["rules"] as Dictionary).size()
	for sec in ["units", "abilities"]:
		for id: String in stats[sec]:
			n += (stats[sec][id] as Dictionary).size()
	return n


func _save() -> void:
	var f := FileAccess.open(GameData.USER_STATS, FileAccess.WRITE)
	if f == null:
		_note.text = "Could not save."
		return
	stats["format"] = GameData.STATS_FORMAT
	f.store_string(JSON.stringify(stats, "  "))
	f.close()
	_note.text = "Saved: %d numbers of yours. They apply from the next battle." % _changes()
	saved.emit()


func _export() -> void:
	_save()
	var rec := stats.duplicate(true)
	rec["game_version"] = String(ProjectSettings.get_setting("application/config/version"))
	rec["exported"] = Time.get_datetime_string_from_system()
	var dir := OS.get_system_dir(OS.SYSTEM_DIR_DESKTOP)
	if dir == "":
		dir = OS.get_user_data_dir()
	var path := dir.path_join("Strata-stats.json")
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		path = OS.get_user_data_dir().path_join("Strata-stats.json")
		f = FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		_note.text = "Could not write the file."
		return
	f.store_string(JSON.stringify(rec, "  "))
	f.close()
	_note.text = "Exported %d numbers to %s — send this file to Claude." % [_changes(), path]
