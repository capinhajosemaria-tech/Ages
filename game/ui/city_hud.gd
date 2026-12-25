class_name CityHud
extends CanvasLayer
## The village's interface: goods and people on top, what can be built below, the picked building at
## the side, messages, and the sheets that stop time (menu, raid, report). Built in code, like BattleHud.

signal tool_pressed(id: String)
signal speed_pressed(s: int)
signal train_pressed
signal work_pressed
signal pull_pressed
## The building's panel was closed.
signal unpicked
signal battle_pressed
## The warriors are to march on this bandit camp.
signal camp_pressed(camp: Dictionary)
signal save_pressed
signal load_pressed
signal new_pressed
signal leave_pressed

## The player clicked news of something that happened there.
signal place_pressed(at: Vector2)

const RED := Color(0.72, 0.13, 0.07)
const GREEN := Color(0.16, 0.42, 0.12)
const BLUE := Color(0.13, 0.27, 0.6)

var _root: Control
var _top: PanelContainer
var _bottom: PanelContainer
var _values: Dictionary = {}
var _speeds: Array[RoundButton] = []
var _tools: Dictionary = {}
var _music_btn: RoundButton
var _raid_label: Label
var _raid_plate: PanelContainer
var _raid_time: Control
var _raid_beat := -1
var _fps: Label
var _note: PanelContainer
var _panel: CityPanel
var _messages: CityMessages
var _marks: Control
var _mark_of: Dictionary = {}
var _sheet: CitySheet
var _in_settings := false


func _ready() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = HudTheme.make()
	add_child(_root)
	_marks = Control.new()
	_marks.name = "Marks"
	_marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_marks)
	_build_top()
	_panel = CityPanel.new()
	_panel.train.connect(func() -> void: train_pressed.emit())
	_panel.work.connect(func() -> void: work_pressed.emit())
	_panel.pull.connect(func() -> void: pull_pressed.emit())
	_panel.closed.connect(func() -> void: unpicked.emit())
	_root.add_child(_panel)
	_messages = CityMessages.new()
	_messages.position = Vector2(24, 146)
	_messages.place_pressed.connect(place_pressed.emit)
	_root.add_child(_messages)
	_note = PanelContainer.new()
	_note.add_theme_stylebox_override("panel", HudTheme.dark(Color(0.09, 0.05, 0.035, 0.8), Color(0.62, 0.42, 0.26, 0.5), 11.0, 5.0))
	_note.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_note.add_child(HudArt.ink(Label.new(), 19, HudArt.CREAM))
	_note.visible = false
	_root.add_child(_note)
	_fps = HudArt.on_stone(Label.new(), 14)
	_fps.position = Vector2(12, 8)
	_fps.modulate.a = 0.7
	_fps.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_fps)
	_music_btn = _round("music_on", "N", "Music on or off  [N]")
	_music_btn.pressed.connect(toggle_music)
	_root.add_child(_music_btn)
	_music_icon()


func _exit_tree() -> void:
	HudArt.clear()


func _round(icon: String, key: String, tip: String, d := 52.0, label := "") -> RoundButton:
	var b := RoundButton.new()
	b.icon = icon
	b.key = key
	b.tooltip_text = tip
	b.diameter = d
	b.label = label
	return b


func _bar() -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", HudArt.bar(10))
	_root.add_child(p)
	return p


func _build_top() -> void:
	_top = _bar()
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	_top.add_child(row)
	for spec: Array in [["food", "city/food", "Food", 160], ["wood", "city/wood", "Wood", 160], ["people", "hud2/icons/people", "People and homes", 150], ["warriors", "hud/icons/spear", "Spear Warriors", 120]]:
		var cell := HBoxContainer.new()
		cell.add_theme_constant_override("separation", 6)
		cell.custom_minimum_size.x = spec[3]
		cell.tooltip_text = spec[2]
		var pic := HudArt.tex(spec[1])
		cell.add_child(HudArt.icon_rect(pic if pic != null else HudArt.unit_icon("spear_warrior"), 44))
		var two := VBoxContainer.new()
		two.alignment = BoxContainer.ALIGNMENT_CENTER
		two.add_theme_constant_override("separation", -4)
		two.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var big := HudArt.ink(Label.new(), 27)
		var small := HudArt.ink(Label.new(), 17, HudArt.INK_SOFT)
		two.add_child(big)
		two.add_child(small)
		cell.add_child(two)
		row.add_child(cell)
		_values[spec[0]] = [big, small, cell]
	for i in 4:
		var b := _round(["pause", "normal", "fast", "fastest"][i], ["Spc", "F1", "F2", "F3"][i], ["Pause  [Space]", "Normal speed  [F1]", "Twice as fast  [F2]", "Three times as fast  [F3]"][i], 50, "" if i == 0 else "%d×" % i)
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		b.pressed.connect(func() -> void: speed_pressed.emit(i))
		row.add_child(b)
		_speeds.append(b)
	var menu := _round("menu", "Esc", "Menu: save, load, settings, leave  [Esc]", 50)
	menu.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	menu.pressed.connect(show_menu)
	row.add_child(menu)
	_raid_plate = PanelContainer.new()
	_raid_plate.add_theme_stylebox_override("panel", HudArt.plate("red"))
	_raid_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var words := VBoxContainer.new()
	words.add_theme_constant_override("separation", 3)
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_raid_plate.add_child(words)
	_raid_label = HudArt.ink(Label.new(), 23, HudArt.INK_RED)
	_raid_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	words.add_child(_raid_label)
	var bar := HudTheme.groove("hud2/fill_red")
	bar.custom_minimum_size = Vector2(220, 9)
	words.add_child(bar)
	_raid_time = bar.get_child(0) as Control
	_root.add_child(_raid_plate)


func setup(sim: CitySim) -> void:
	_bottom = _bar()
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	_bottom.add_child(row)
	var list: Array = [["road", "road", "R", "Road", "Dirt road, free  [R]\nClick where it starts, then on from point to point. Right click ends it. It joins the roads it touches."]]
	for id: String in sim.kinds:
		var k: Dictionary = sim.kinds[id]
		if k.has("key"):
			list.append([id, "b_" + id, k["key"], k["name"], "%s  [%s]\n%s\n%s" % [k["name"], k["key"], _cost(k["cost"]), k["text"]]])
	list.append(["scout", "scout", "B", "Scout", "Send the scout  [B]\nClick where he goes. He finds what lies in the unknown land."])
	list.append(["pull", "pull_down", "X", "Pull down", "Pull down a building or a road  [X]\nHalf of the wood comes back."])
	for t: Array in list:
		var b := _round(t[1], t[2], t[4], 84, t[3])
		if sim.kinds.has(t[0]):
			# What it costs, always in sight (all of it is wood in this age).
			b.set_price("city/wood", str(int(sim.kinds[t[0]]["cost"].get("wood", 0))))
		else:
			b.set_price("", {"road": "Free", "pull": "Half back"}.get(t[0], "Waiting"))
		b.pressed.connect(func() -> void: tool_pressed.emit(t[0]))
		row.add_child(b)
		_tools[t[0]] = b
	Motion.rise(_top, 0.25, Vector2(0, -110), 0.55)
	Motion.rise(_bottom, 0.35, Vector2(0, 130), 0.55)


static func _cost(cost: Dictionary) -> String:
	var out: Array = []
	for g: String in cost:
		out.append("%d %s" % [int(cost[g]), g])
	return "Costs " + ", ".join(out)


# --- Every frame --------------------------------------------------------------

func refresh(sim: CitySim, picked: CityBuilding, tool: String, speed: int, camera: Camera3D, view: CityView) -> void:
	var size := _root.size
	_fps.visible = GameSettings.show_fps
	_fps.text = "%d fps" % Engine.get_frames_per_second()
	for g: String in CitySim.GOODS:
		var a := sim.balance(g)
		_values[g][0].text = str(int(sim.stock[g]))
		_values[g][1].text = "%+d a minute" % roundi(a) if roundi(a) != 0 else "steady"
		_values[g][2].tooltip_text = _account(sim, g, a)
		_values[g][1].add_theme_color_override("font_color", RED if a < -0.5 else HudArt.INK_SOFT)
		_values[g][0].add_theme_color_override("font_color", RED if g == "food" and sim.stock[g] < 10.0 else HudArt.INK)
	_values["people"][0].text = "%d / %d" % [sim.people, sim.homes()]
	_values["people"][1].text = "%d idle" % sim.idle() if sim.idle() > 0 else "all at work"
	_values["people"][2].tooltip_text = "%d people, homes for %d.\nFamilies come while a home is free and there is food to spare." % [sim.people, sim.homes()]
	_values["warriors"][0].text = str(sim.warriors())
	# Those in training eat like the others but can't fight yet: say how many they are.
	var ready := 0
	for g in sim.groups:
		ready += int(g["size"])
	var learning := sim.warriors() - ready
	_values["warriors"][1].text = "none yet" if sim.warriors() == 0 else ("%d in training" % learning if learning > 0 else "%d group%s" % [sim.groups.size(), "" if sim.groups.size() == 1 else "s"])
	_values["warriors"][2].tooltip_text = "Spear Warriors\nA War Camp trains them, %d at a time; the tribe can keep %d groups." % [int(sim.rules["group_size"]), int(sim.rules["max_groups"])]
	for i in _speeds.size():
		_light(_speeds[i], i == speed, false)
	for id: String in _tools:
		var short := sim.kinds.has(id) and sim.missing(sim.kinds[id]["cost"]) != ""
		if id == "scout":
			(_tools[id] as RoundButton).set_price("", "On his way" if sim.scout.moving else "Waiting")
		_light(_tools[id], id == tool, short)
		(_tools[id] as RoundButton).set_short(short)
	_top.reset_size()
	_top.position = Vector2((size.x - _top.size.x) * 0.5, 8)
	_bottom.reset_size()
	_bottom.position = Vector2((size.x - _bottom.size.x) * 0.5, size.y - _bottom.size.y - 8)
	_music_btn.position = Vector2(size.x - 72, 14)
	_raid_plate.visible = sim.raid == "warning"
	if _raid_plate.visible:
		var left := int(ceil(sim.raid_in()))
		_raid_label.text = "Raiders in %d:%02d" % [int(left / 60.0), left % 60]
		var r: Dictionary = sim.rules["raid"]
		_raid_time.size = Vector2(maxf(220.0, (_raid_time.get_parent() as Control).size.x) * clampf(sim.raid_in() / (float(r["arrives"]) - float(r["warning"])), 0.0, 1.0), 9)
		# Every half minute it draws the eye, and in the last ten seconds each second.
		if left != _raid_beat and (left % 30 == 0 or left <= 10):
			Motion.beat(_raid_plate)
		_raid_beat = left
		_raid_plate.reset_size()
		_raid_plate.position = Vector2((size.x - _raid_plate.size.x) * 0.5, _top.position.y + _top.size.y + 6)
	_panel.refresh(sim, picked)
	_panel.position = Vector2(size.x - _panel.size.x - 16, size.y - _panel.size.y - 16)
	if _panel.position.x < _bottom.position.x + _bottom.size.x + 8:
		# A narrow window or a large interface: over the build bar instead of beside it.
		_panel.position.y = _bottom.position.y - _panel.size.y - 8
	# Beside the mouse, and on its other side near the right edge.
	_note.reset_size()
	var at := _root.get_local_mouse_position() + Vector2(26, 10)
	if at.x + _note.size.x > size.x - 8.0:
		at.x -= _note.size.x + 40.0
	_note.position = Vector2(at.x, minf(at.y, size.y - _note.size.y - 8.0))
	_refresh_marks(sim, camera, view)
	_messages.refresh()


static func _account(sim: CitySim, good: String, balance: float) -> String:
	## Where a good comes from and goes to, and how long the stores last if it goes on like this.
	var made := 0.0
	for b in sim.buildings:
		made += float(sim.makes(b).get(good, 0.0))
	var out := "%s\n%+d a minute brought in" % [good.capitalize(), roundi(made)]
	if good == "food":
		out += "\n%d a minute eaten by %d people" % [roundi(sim.people * float(sim.rules["food_per_person"])), sim.people]
		if balance < -0.5:
			out += "\nThe stores last about %d min. Build a Gatherers' Camp among trees." % maxi(1, roundi(float(sim.stock[good]) / -balance)) if sim.stock[good] > 0.0 else "\nThe stores are empty!"
	return out


func _light(b: RoundButton, active: bool, disabled: bool) -> void:
	if b.active != active or b.disabled != disabled:
		b.active = active
		b.disabled = disabled
		b.queue_redraw()


func _refresh_marks(sim: CitySim, camera: Camera3D, view: CityView) -> void:
	## A small tag over each building that is going up, training or in trouble, saying what.
	var used := {}
	for b in sim.buildings:
		var text := ""
		var kind := "blue"
		if not b.done():
			text = "Building %d%%" % int(b.built / float(b.kind["build"]) * 100.0)
		elif sim.problem(b) != "":
			text = sim.problem(b)
			kind = "red"
		elif b.training > 0.0:
			text = "Training  %d s" % int(ceil(b.training))
		elif sim.hint(b) != "":
			text = sim.hint(b)
		if text != "":
			_tag(str(b.id), text, kind, view.pos3(b.at, 6.5), camera, used)
	# The bandit camps the scout has found, which a click attacks.
	for site: Dictionary in sim.sites.list:
		if site["kind"] == "camp" and site["found"] and not site["done"]:
			_tag(String(site["id"]), String(site["name"]), "red", view.pos3(site["at"], 9.0), camera, used)
	for id: Variant in _mark_of.keys():
		if not used.has(id):
			_mark_of[id].queue_free()
			_mark_of.erase(id)


func _tag(id: String, text: String, kind: String, at: Vector3, camera: Camera3D, used: Dictionary) -> void:
	if camera.is_position_behind(at):
		return
	# Not half hidden behind one of the bars.
	var spot := camera.unproject_position(at)
	var room := Rect2(spot - Vector2(50, 26), Vector2(100, 26))
	if _top.get_rect().intersects(room) or _bottom.get_rect().intersects(room):
		return
	used[id] = true
	if not _mark_of.has(id):
		var p := PanelContainer.new()
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.add_child(HudArt.ink(Label.new(), 17))
		_marks.add_child(p)
		_mark_of[id] = p
	var plate: PanelContainer = _mark_of[id]
	if plate.get_meta("kind", "") != kind:
		plate.set_meta("kind", kind)
		plate.add_theme_stylebox_override("panel", HudArt.plate(kind))
		(plate.get_child(0) as Label).add_theme_color_override("font_color", HudArt.INK_RED if kind == "red" else HudArt.INK)
	(plate.get_child(0) as Label).text = text
	plate.reset_size()
	plate.position = (spot - Vector2(plate.size.x * 0.5, plate.size.y)).round()


func note(text: String, bad := false) -> void:
	## A line beside the mouse on what the tool in hand would do there; red when it can't.
	var l := _note.get_child(0) as Label
	l.text = text
	l.add_theme_color_override("font_color", Color(1.0, 0.72, 0.55) if bad else HudArt.CREAM)
	_note.visible = text != ""


func say(text: String, bad := false, at := Vector2.INF) -> void:
	_messages.say(text, bad, at)


# --- For the advisor ----------------------------------------------------------

func add_beside(c: Control) -> void:
	## Over the bars and the panel, under the sheets.
	_root.add_child(c)


func spot(what: String) -> Control:
	## Something to press, by name: "tool:road", "tool:hut", "speed:2", "train".
	var id := what.get_slice(":", 1)
	match what.get_slice(":", 0):
		"tool":
			return _tools.get(id)
		"speed":
			return _speeds[int(id)]
		"train":
			return _panel.train_button()
	return null


func top_bar() -> Rect2:
	return _top.get_global_rect()


func panel_rect() -> Rect2:
	## The picked building's panel, empty while there is none.
	return _panel.get_rect() if _panel.visible else Rect2()


func lies_over(r: Rect2) -> bool:
	for c: Control in [_top, _bottom, _panel, _raid_plate]:
		if c.is_visible_in_tree() and c.get_global_rect().intersects(r):
			return true
	return false


func toggle_music() -> void:
	var m := get_node_or_null("/root/Music") as MusicPlayer
	if m != null:
		m.toggle()
	_music_icon()


func _music_icon() -> void:
	var m := get_node_or_null("/root/Music") as MusicPlayer
	_music_btn.icon = "music_off" if m != null and m.muted else "music_on"
	_music_btn.queue_redraw()


# --- Sheets -------------------------------------------------------------------

func sheet_open() -> bool:
	return _sheet != null


func close_sheet() -> void:
	## Esc: one step back, from the Settings to the menu they came from.
	if _sheet == null or not _sheet.can_close:
		return
	if _in_settings:
		_leave_settings()
	else:
		_drop()


func accept_sheet() -> void:
	if _sheet != null:
		_sheet.accept()


func _drop() -> void:
	if _sheet != null:
		_sheet.queue_free()
		_sheet = null
	_in_settings = false


func _show(s: CitySheet) -> void:
	_drop()
	_sheet = s
	s.closed.connect(_drop)
	_root.add_child(s)


func show_welcome() -> void:
	var s := CitySheet.make("A new shore", "Your people have landed. Draw a road from the Chieftain's Hut to the woods, then build a Gatherers' Camp and a Woodcutter among the trees. Huts bring more people, and a War Camp turns some of them into warriors.")
	s.words("You may not be alone here.", 20, HudArt.INK_SOFT)
	s.button("Begin", "", func() -> void: pass)
	_show(s)


func show_menu() -> void:
	var s := CitySheet.make("The Village")
	s.button("Back to the village", "", func() -> void: pass)
	s.button("Save", "[F5]", func() -> void: save_pressed.emit())
	if CitySave.newest() != "":
		s.button("Load the last save", "What you did since then is lost", func() -> void: load_pressed.emit())
	s.button("Settings", "Sound, picture, camera and the list of keys", show_settings)
	s.button("New village", "Start again on the empty shore", _ask_new)
	s.button("Main menu", "The village is saved by itself", func() -> void: leave_pressed.emit())
	_show(s)


func _ask_new() -> void:
	var s := CitySheet.make("Start again?", "A new village begins on the empty shore. This one is lost, unless you saved it.")
	s.button("Keep this village", "", func() -> void: pass)
	s.button("Start again", "", func() -> void: new_pressed.emit())
	_show(s)


func show_settings() -> void:
	var screen := SettingsScreen.new()
	screen.closed.connect(_leave_settings)
	_show(CitySheet.holding(screen))
	_in_settings = true


func _leave_settings() -> void:
	_music_icon()
	show_menu()


func show_raid(sim: CitySim) -> void:
	# Those still in training don't fight.
	var men := 0
	for g in sim.groups:
		men += int(g["size"])
	var foes := 0
	for g: Dictionary in sim.rules["raid"]["groups"]:
		foes += int(g["size"])
	var s: CitySheet
	if sim.groups.is_empty():
		s = CitySheet.make("The raiders are here", "%d raiders walk in, and there are no warriors to stop them. The people hide in the woods." % foes)
		s.button("Let them pass", "", func() -> void: battle_pressed.emit())
	else:
		s = CitySheet.make("The raiders are here", "They come over the fields, and your warriors take up their spears. The village waits for the outcome.")
		s.figures([[str(men), "Your warriors", BLUE], [str(foes), "Raiders", RED]])
		s.button("Lead the defence", "To the battle", func() -> void: battle_pressed.emit())
	s.can_close = false
	_show(s)


func show_camp(sim: CitySim, camp: Dictionary) -> void:
	## Before the march: who waits there, who would go, and what there is to win.
	var foes := 0
	for g: Dictionary in camp["groups"]:
		foes += int(g["size"])
	var men := 0
	for g in sim.groups:
		men += int(g["size"])
	var why := sim.attack_problem(camp)
	var s := CitySheet.make(camp["name"], "They guard a deposit of stone. The village waits while your warriors are away.")
	s.figures([[str(men), "Your warriors", BLUE if men > 0 else RED], [str(foes), "Bandits", RED]])
	s.words("In the camp: %s." % goods(camp["loot"]), 19, HudArt.INK_SOFT)
	if why != "":
		s.words(why + ".", 20, RED)
		s.button("Not now", "", func() -> void: pass)
	else:
		s.button("March on the camp", "To the battle", func() -> void: camp_pressed.emit(camp))
		s.button("Not now", "", func() -> void: pass)
	_show(s)


func show_camp_report(r: Dictionary) -> void:
	var won := bool(r["won"])
	var s := CitySheet.make("The camp is cleared" if won else "Beaten back", "", "hud2/banner_victory" if won else "hud2/banner_defeat")
	s.figures(_figures(r))
	s.words("The stone is yours for the days to come." if won else "The bandits keep their camp. Train more warriors and try again.", 19, HudArt.INK_SOFT)
	s.button("Back to work", "", func() -> void: pass)
	_show(s)


static func goods(loot: Dictionary) -> String:
	## "120 wood and 60 food", or "nothing".
	var parts: Array = []
	for g: String in loot:
		if int(loot[g]) != 0:
			parts.append("%d %s" % [absi(int(loot[g])), g])
	return " and ".join(parts) if not parts.is_empty() else "nothing"


static func _figures(r: Dictionary) -> Array:
	## The numbers of a battle's report: men first, then goods won or lost.
	var list: Array = []
	if int(r["dead"]) + int(r["survivors"]) > 0:
		list.append([str(int(r["survivors"])), "Came home", HudArt.INK])
		list.append([str(int(r["dead"])), "Fell", RED if int(r["dead"]) > 0 else HudArt.INK])
	for g: String in r["goods"]:
		var n := int(r["goods"][g])
		if n != 0:
			list.append(["%+d" % n, g.capitalize(), GREEN if n > 0 else RED])
	return list


func show_report(r: Dictionary) -> void:
	var won := bool(r["won"])
	var s := CitySheet.make("The village stands!" if won else "Plundered", "", "hud2/banner_victory" if won else "hud2/banner_defeat")
	var list := _figures(r)
	if not list.is_empty():
		s.figures(list)
	if r["burned"] != "":
		s.words("The raiders burned down a hut.")
	s.words("The village is safe for now. This is as far as the story goes in this version; keep building as long as you like." if won else "The village lives on. This is as far as the story goes in this version; keep building, or start again and be ready next time.", 19, HudArt.INK_SOFT)
	s.button("Back to work", "", func() -> void: pass)
	_show(s)
