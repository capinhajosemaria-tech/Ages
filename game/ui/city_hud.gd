class_name CityHud
extends CanvasLayer
## The village's interface: goods and people on top, what can be built below, the picked building at
## the side, messages, and the sheets that stop time (menu, raid, report). Built in code, like BattleHud.

signal tool_pressed(id: String)
signal speed_pressed(s: int)
## The player wants to see how the stores are doing.
signal stores_pressed
signal train_pressed(unit: String)
## The elders are to turn to this.
signal study_pressed(id: String)
signal chief_pressed
## Everybody to the fire, or back to work.
signal hands_pressed
signal lore_pressed
signal bands_pressed
signal disband_pressed(id: int)
signal work_pressed
## Hands are wanted at the picked building before the others.
signal first_pressed
signal turn_pressed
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
var _top: CityTop
var _bottom: PanelContainer
var _tools: Dictionary = {}
var _music_btn: RoundButton
var _fire: FirePlate
## The room and the number of tools the build bar was last fitted to.
var _bar_fits := Vector2.ZERO
var _raid_label: Label
var _raid_plate: PanelContainer
var _raid_time: Control
var _raid_beat := -1
var _fps: Label
var _note: PanelContainer
var _panel: CityPanel
var _messages: CityMessages
var _tags: CityTags
var _sheet: CitySheet
var _in_settings := false


func _ready() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = HudTheme.make()
	add_child(_root)
	_tags = CityTags.new()
	_root.add_child(_tags)
	_build_top()
	_panel = CityPanel.new()
	_panel.train.connect(train_pressed.emit)
	_panel.lore.connect(lore_pressed.emit)
	_panel.work.connect(func() -> void: work_pressed.emit())
	_panel.first.connect(func() -> void: first_pressed.emit())
	_panel.turn.connect(func() -> void: turn_pressed.emit())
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
	_top = CityTop.new()
	_top.speed_pressed.connect(speed_pressed.emit)
	_top.menu_pressed.connect(show_menu)
	_top.stores_pressed.connect(stores_pressed.emit)
	_top.bands_pressed.connect(bands_pressed.emit)
	_root.add_child(_top)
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
	_fire = FirePlate.new()
	_fire.called.connect(func() -> void: hands_pressed.emit())
	_root.add_child(_fire)


func setup(sim: CitySim) -> void:
	_bottom = _bar()
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	_bottom.add_child(row)
	var list: Array = [["road", "road", "R", "Road", "Dirt road, free  [R]\nHold and draw it, or click from point to point. Right click ends it. It joins the roads it touches."]]
	var built := sim.kinds.keys().filter(func(id: String) -> bool: return sim.kinds[id].has("key"))
	built.sort_custom(func(a: String, b: String) -> bool: return (int(sim.kinds[a]["key"]) + 9) % 10 < (int(sim.kinds[b]["key"]) + 9) % 10)
	for id: String in built:
		var k: Dictionary = sim.kinds[id]
		list.append([id, "b_" + id, k["key"], k["name"], "%s  [%s]\n%s\n%s" % [k["name"], k["key"], _cost(k["cost"]), k["text"]]])
	list.append(["lore", "research", "F", "Elders", "What the elders know, and what they could learn  [F]"])
	list.append(["chief", "chief", "C", "Chieftain", "The Chieftain: his orders to the village, and what he does in a battle  [C]"])
	list.append(["scout", "scout", "B", "Scout", "Send the scout  [B]\nClick where he goes. He finds what lies in the unknown land."])
	list.append(["pull", "pull_down", "X", "Pull down", "Pull down a building or a road  [X]\nHalf of what it cost comes back."])
	for t: Array in list:
		var b := _round(t[1], t[2], t[4], 78, t[3])
		if sim.kinds.has(t[0]):
			# What it costs, always in sight.
			b.set_price(prices(sim.kinds[t[0]]["cost"]))
		else:
			b.set_price([["", {"road": "Free", "pull": "Half back", "lore": "", "chief": ""}.get(t[0], "Waiting")]])
		b.pressed.connect(func() -> void:
			if t[0] == "lore":
				lore_pressed.emit()
			elif t[0] == "chief":
				chief_pressed.emit()
			else:
				tool_pressed.emit(t[0]))
		row.add_child(b)
		_tools[t[0]] = b
	Motion.rise(_top, 0.25, Vector2(0, -110), 0.55)
	Motion.rise(_bottom, 0.35, Vector2(0, 130), 0.55)


static func _elders(sim: CitySim) -> String:
	if not sim.stands("elders_fire"):
		return "No fire yet"
	if sim.studying != "":
		return "%d%%" % int(sim.studied_share(sim.studying) * 100.0)
	return "Ask them!" if not sim.can_study().is_empty() else "Resting"


static func prices(cost: Dictionary) -> Array:
	return cost.keys().map(func(g: String) -> Array: return ["city/" + g, str(int(cost[g]))])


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
	_top.refresh(sim, speed)
	for id: String in _tools:
		var short := sim.kinds.has(id) and sim.missing(sim.kinds[id]["cost"]) != ""
		# Only what the village knows how to build is on the bar.
		if sim.kinds.has(id) and _tools[id].visible != sim.opened(id):
			_tools[id].visible = sim.opened(id)
			if sim.time > 1.0:
				Motion.beat(_tools[id])
		if id == "lore":
			(_tools[id] as RoundButton).set_price([["", _elders(sim)]])
			(_tools[id] as RoundButton).accent = CityTop.SOFT
		elif id == "chief":
			(_tools[id] as RoundButton).set_price([["", ChiefSheet.state(sim)]])
			(_tools[id] as RoundButton).accent = CityTop.SOFT
		elif id == "scout":
			(_tools[id] as RoundButton).set_price([["", "On his way" if sim.scout.moving else "Waiting"]])
		CityTop.light(_tools[id], id == tool, short)
		(_tools[id] as RoundButton).set_short(short)
	_fit_bar(size.x - 16.0)
	_top.reset_size()
	_top.position = Vector2((size.x - _top.size.x) * 0.5, 8)
	_bottom.reset_size()
	_bottom.position = Vector2((size.x - _bottom.size.x) * 0.5, size.y - _bottom.size.y - 8)
	_music_btn.position = Vector2(size.x - 72, 14)
	_raid_plate.visible = sim.raid == "warning"
	if _raid_plate.visible:
		var left := int(ceil(sim.raid_in()))
		_raid_label.text = "Raiders in %d:%02d" % [int(left / 60.0), left % 60]
		var r := sim.plan()
		_raid_time.size = Vector2(maxf(220.0, (_raid_time.get_parent() as Control).size.x) * clampf(sim.raid_in() / (float(r["arrives"]) - float(r["warning"])), 0.0, 1.0), 9)
		# Every half minute it draws the eye, and in the last ten seconds each second.
		if left != _raid_beat and (left % 30 == 0 or left <= 10):
			Motion.beat(_raid_plate)
		_raid_beat = left
		_raid_plate.reset_size()
		_raid_plate.position = Vector2((size.x - _raid_plate.size.x) * 0.5, _top.position.y + _top.size.y + 6)
	_fire.refresh(sim)
	if _fire.visible:
		_fire.position = Vector2((size.x - _fire.size.x) * 0.5, _top.position.y + _top.size.y + 6)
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
	_tags.refresh(sim, camera, view, [_top.get_rect(), _bottom.get_rect()])
	_messages.refresh()


func _fit_bar(room: float) -> void:
	## The bar grows with what the village learns: first the names go, then the prices, until it has room.
	# (The names and prices are in the words beside the mouse too.)
	var shown := _tools.values().filter(func(b: RoundButton) -> bool: return b.visible)
	var fits := Vector2(room, shown.size())
	if fits == _bar_fits:
		return
	_bar_fits = fits
	for level in 3:
		for b: RoundButton in _tools.values():
			b.set_spare(level)
		(_bottom.get_child(0) as HBoxContainer).add_theme_constant_override("separation", 12 if level == 0 else 6)
		if _bottom.get_combined_minimum_size().x <= room:
			return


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
	## Something to press, by name: "tool:road", "tool:hut", "speed:2", "train", "fire".
	var id := what.get_slice(":", 1)
	match what.get_slice(":", 0):
		"tool":
			return _tools.get(id)
		"speed":
			return _top.speeds[int(id)]
		"train":
			return _panel.train_button()
		"fire":
			return _fire.call_button() if _fire.visible else null
	return null


func top_bar() -> Rect2:
	return _top.get_global_rect()


func panel_rect() -> Rect2:
	## The picked building's panel, empty while there is none.
	return _panel.get_rect() if _panel.visible else Rect2()


func lies_over(r: Rect2) -> bool:
	for c: Control in [_top, _bottom, _panel, _raid_plate, _fire]:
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
	_show(CitySheets.welcome())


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
	_show(CitySheets.start_again(new_pressed.emit))


func show_settings() -> void:
	var screen := SettingsScreen.new()
	screen.closed.connect(_leave_settings)
	_show(CitySheet.holding(screen))
	_in_settings = true


func _leave_settings() -> void:
	_music_icon()
	show_menu()


func show_lore(sim: CitySim) -> void:
	var tree := TechSheet.new()
	tree.setup(sim)
	tree.asked.connect(func(id: String) -> void:
		study_pressed.emit(id)
		_drop())
	tree.closed.connect(_drop)
	_show(CitySheet.holding(tree))


func show_chief(sim: CitySim) -> void:
	var s := ChiefSheet.new()
	s.setup(sim)
	s.closed.connect(_drop)
	_show(CitySheet.holding(s))


func show_bands(sim: CitySim) -> void:
	_show(CitySheets.bands(sim, disband_pressed.emit))


func show_stores(sim: CitySim) -> void:
	_show(CitySheets.stores(sim))


func show_raid(sim: CitySim) -> void:
	_show(CitySheets.raid(sim, battle_pressed.emit))


func show_camp(sim: CitySim, camp: Dictionary) -> void:
	## Before the march: who waits there, who would go, and what there is to win.
	_show(CitySheets.camp(sim, camp, camp_pressed.emit.bind(camp)))


func show_camp_report(r: Dictionary, then := Callable()) -> void:
	_show(CitySheets.camp_report(r, then))


func show_report(r: Dictionary) -> void:
	_show(CitySheets.raid_report(r))
