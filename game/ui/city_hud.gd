class_name CityHud
extends CanvasLayer
## The village's interface: goods and people on top, what can be built below, the picked building at
## the side, messages, and the sheets that stop time (menu, raid, report). Built in code, like BattleHud.

signal tool_pressed(id: String)
signal speed_pressed(s: int)
signal train_pressed
signal work_pressed
signal pull_pressed
signal battle_pressed
signal save_pressed
signal load_pressed
signal new_pressed
signal leave_pressed

const RED := Color(0.72, 0.13, 0.07)
const GREEN := Color(0.16, 0.42, 0.12)

var _root: Control
var _top: PanelContainer
var _bottom: PanelContainer
var _values: Dictionary = {}
var _speeds: Array[RoundButton] = []
var _tools: Dictionary = {}
var _music_btn: RoundButton
var _raid_label: Label
var _raid_plate: PanelContainer
var _fps: Label
var _note: Label
var _panel: CityPanel
var _messages: VBoxContainer
var _marks: Control
var _mark_of: Dictionary = {}
var _sheet: Control
var _can_close := true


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
	_root.add_child(_panel)
	_messages = VBoxContainer.new()
	_messages.position = Vector2(24, 150)
	_messages.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_messages)
	_note = HudArt.on_stone(Label.new(), 18)
	_note.mouse_filter = Control.MOUSE_FILTER_IGNORE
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
	for spec: Array in [["food", "city/food", "Food", 150], ["wood", "city/wood", "Wood", 150], ["people", "hud2/icons/armies", "People and homes", 150], ["warriors", "hud/icons/spear", "Spear Warriors", 110]]:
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
		var big := HudArt.ink(Label.new(), 24)
		var small := HudArt.ink(Label.new(), 14, HudArt.INK_SOFT)
		two.add_child(big)
		two.add_child(small)
		cell.add_child(two)
		row.add_child(cell)
		_values[spec[0]] = [big, small, cell]
	for i in 4:
		var b := _round(["pause", "normal", "fast", "fast"][i], ["Spc", "F1", "F2", "F3"][i], ["Pause  [Space]", "Normal speed  [F1]", "Twice as fast  [F2]", "Three times as fast  [F3]"][i], 50, "" if i == 0 else "%d×" % i)
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		b.pressed.connect(func() -> void: speed_pressed.emit(i))
		row.add_child(b)
		_speeds.append(b)
	var menu := _round("menu", "Esc", "Menu: save, load, leave  [Esc]", 50)
	menu.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	menu.pressed.connect(show_menu)
	row.add_child(menu)
	_raid_plate = PanelContainer.new()
	_raid_plate.add_theme_stylebox_override("panel", HudArt.plate("red"))
	_raid_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_raid_label = HudArt.on_stone(Label.new(), 22)
	_raid_plate.add_child(_raid_label)
	_root.add_child(_raid_plate)


func setup(sim: CitySim) -> void:
	_bottom = _bar()
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	_bottom.add_child(row)
	var list: Array = [["road", "line", "R", "Road", "Dirt road, free  [R]\nClick where it starts, then on from point to point. Right click ends it. It joins the roads it touches."]]
	for id: String in sim.kinds:
		var k: Dictionary = sim.kinds[id]
		if k.has("key"):
			list.append([id, "b_" + id, k["key"], k["name"], "%s  [%s]\n%s\n%s" % [k["name"], k["key"], _cost(k["cost"]), k["text"]]])
	list.append(["pull", "retreat", "X", "Pull down", "Pull down a building or a road  [X]\nHalf of the wood comes back."])
	for t: Array in list:
		var b := _round(t[1], t[2], t[4], 84, t[3])
		b.pressed.connect(func() -> void: tool_pressed.emit(t[0]))
		row.add_child(b)
		_tools[t[0]] = b


static func _cost(cost: Dictionary) -> String:
	var out: Array = []
	for g: String in cost:
		out.append("%d %s" % [int(cost[g]), g])
	return "Costs " + ", ".join(out)


# --- Every frame --------------------------------------------------------------

func refresh(sim: CitySim, picked: CityBuilding, tool: String, speed: int, camera: Camera3D, view: CityView) -> void:
	var size := _root.size
	_fps.text = "%d fps" % Engine.get_frames_per_second()
	for g: String in CitySim.GOODS:
		var a := sim.balance(g)
		_values[g][0].text = str(int(sim.stock[g]))
		_values[g][1].text = "%+d a minute" % roundi(a)
		_values[g][1].add_theme_color_override("font_color", RED if a < -0.5 else HudArt.INK_SOFT)
		_values[g][0].add_theme_color_override("font_color", RED if g == "food" and sim.stock[g] < 10.0 else HudArt.INK)
	_values["people"][0].text = "%d / %d" % [sim.people, sim.homes()]
	_values["people"][1].text = "%d idle" % sim.idle() if sim.idle() > 0 else "all at work"
	_values["people"][2].tooltip_text = "%d people, homes for %d.\nFamilies come while a home is free and there is food to spare." % [sim.people, sim.homes()]
	_values["warriors"][0].text = str(sim.warriors())
	_values["warriors"][1].text = "%d group%s" % [sim.groups.size(), "" if sim.groups.size() == 1 else "s"]
	for i in _speeds.size():
		_light(_speeds[i], i == speed, false)
	for id: String in _tools:
		_light(_tools[id], id == tool, sim.kinds.has(id) and sim.missing(sim.kinds[id]["cost"]) != "")
	_top.reset_size()
	_top.position = Vector2((size.x - _top.size.x) * 0.5, 8)
	_bottom.reset_size()
	_bottom.position = Vector2((size.x - _bottom.size.x) * 0.5, size.y - _bottom.size.y - 8)
	_music_btn.position = Vector2(size.x - 72, 14)
	_raid_plate.visible = sim.raid == "warning"
	if _raid_plate.visible:
		var left := int(ceil(sim.raid_in()))
		_raid_label.text = "Raiders in %d:%02d" % [int(left / 60.0), left % 60]
		_raid_plate.reset_size()
		_raid_plate.position = Vector2((size.x - _raid_plate.size.x) * 0.5, _top.position.y + _top.size.y + 6)
	_panel.refresh(sim, picked)
	_panel.position = Vector2(size.x - _panel.size.x - 16, size.y - _panel.size.y - 16)
	_note.position = _root.get_local_mouse_position() + Vector2(26, 8)
	_refresh_marks(sim, camera, view)
	for m: Control in _messages.get_children():
		var age := (Time.get_ticks_msec() - int(m.get_meta("at"))) / 1000.0
		m.modulate.a = clampf(7.0 - age, 0.0, 1.0)
		if age > 7.0:
			m.queue_free()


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
		var at := view.pos3(b.at, 6.5)
		if text == "" or camera.is_position_behind(at):
			continue
		used[b.id] = true
		if not _mark_of.has(b.id):
			var p := PanelContainer.new()
			p.mouse_filter = Control.MOUSE_FILTER_IGNORE
			p.add_child(HudArt.on_stone(Label.new(), 15))
			_marks.add_child(p)
			_mark_of[b.id] = p
		var plate: PanelContainer = _mark_of[b.id]
		if plate.get_meta("kind", "") != kind:
			plate.set_meta("kind", kind)
			plate.add_theme_stylebox_override("panel", HudArt.plate(kind))
		(plate.get_child(0) as Label).text = text
		plate.reset_size()
		plate.position = camera.unproject_position(at) - Vector2(plate.size.x * 0.5, plate.size.y)
	for id: int in _mark_of.keys():
		if not used.has(id):
			_mark_of[id].queue_free()
			_mark_of.erase(id)


func note(text: String) -> void:
	_note.text = text


func say(text: String, bad := false) -> void:
	var l := HudArt.on_stone(Label.new(), 20)
	l.text = text
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if bad:
		l.add_theme_color_override("font_color", Color(1.0, 0.68, 0.5))
	l.set_meta("at", Time.get_ticks_msec())
	_messages.add_child(l)
	if _messages.get_child_count() > 6:
		_messages.get_child(0).queue_free()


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
	if _sheet != null and _can_close:
		_drop()


func _drop() -> void:
	_sheet.queue_free()
	_sheet = null


func _cover() -> CenterContainer:
	## A shade over the village, and the middle of it for a new sheet (the last one goes).
	if _sheet != null:
		_drop()
	_can_close = true
	_sheet = ColorRect.new()
	(_sheet as ColorRect).color = Color(0.08, 0.03, 0.02, 0.45)
	_sheet.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(_sheet)
	var middle := CenterContainer.new()
	middle.set_anchors_preset(Control.PRESET_FULL_RECT)
	_sheet.add_child(middle)
	return middle


func _open(title: String, text: String, buttons: Array, can_close := true, banner := "") -> void:
	## buttons: [[label, tooltip, Callable], ...]; each closes the sheet first.
	var middle := _cover()
	_can_close = can_close
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", HudArt.sheet(12))
	middle.add_child(p)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	p.add_child(box)
	if banner != "":
		var b := HudArt.icon_rect(HudArt.tex(banner), 120)
		b.custom_minimum_size = Vector2(460, 150)
		box.add_child(b)
	var t := HudArt.ink(Label.new(), 30, HudArt.INK_RED)
	t.text = title
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(t)
	if text != "":
		var l := HudArt.ink(Label.new(), 19)
		l.text = text
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = 620
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(l)
	for spec: Array in buttons:
		var b := Button.new()
		b.text = spec[0]
		b.tooltip_text = spec[1]
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(320, 48)
		b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		b.pressed.connect(func() -> void:
			_drop()
			(spec[2] as Callable).call())
		box.add_child(b)


func show_welcome() -> void:
	_open("A new shore", "Your people have landed. Draw a road from the Chieftain's Hut to the woods, then build a Gatherers' Camp and a Woodcutter among the trees. Huts bring more people, and a War Camp turns some of them into warriors.\n\nYou may not be alone here.",
		[["Begin", "", func() -> void: pass]])


func show_menu() -> void:
	var list: Array = [["Back to the village", "[Esc]", func() -> void: pass], ["Save", "[F5]", func() -> void: save_pressed.emit()]]
	if CitySave.newest() != "":
		list.append(["Load the last save", "What you did since then is lost", func() -> void: load_pressed.emit()])
	list.append(["New village", "Start again on the empty shore. This village is lost unless you saved it.", func() -> void: new_pressed.emit()])
	list.append(["Settings", "Music, screen and graphics", show_settings])
	list.append(["Main menu", "The village is saved by itself", func() -> void: leave_pressed.emit()])
	_open("The Village", "", list)


func show_settings() -> void:
	var middle := _cover()
	var s := SettingsScreen.new()
	s.closed.connect(func() -> void:
		_drop()
		_music_icon())
	middle.add_child(s)


func show_raid(sim: CitySim) -> void:
	# Those still in training don't fight.
	var men := 0
	for g in sim.groups:
		men += int(g["size"])
	var foes := 0
	for g: Dictionary in sim.rules["raid"]["groups"]:
		foes += int(g["size"])
	if sim.groups.is_empty():
		_open("The raiders are here", "%d raiders walk in, and there are no warriors to stop them. The people hide in the woods." % foes, [["Let them pass", "", func() -> void: battle_pressed.emit()]], false)
	else:
		_open("The raiders are here", "%d raiders come over the fields. %d of yours take up their spears.\nThe village waits for the outcome." % [foes, men],
			[["Lead the defence", "To the battle", func() -> void: battle_pressed.emit()]], false)


func show_report(r: Dictionary) -> void:
	var lines: Array = []
	if int(r["dead"]) + int(r["survivors"]) > 0:
		lines.append("%s of your warriors fell, %s came home." % ["None" if int(r["dead"]) == 0 else str(int(r["dead"])), "none" if int(r["survivors"]) == 0 else str(int(r["survivors"]))])
	var goods: Array = []
	for g: String in r["goods"]:
		if int(r["goods"][g]) != 0:
			goods.append("%d %s" % [absi(int(r["goods"][g])), g])
	if not goods.is_empty():
		lines.append(("The raiders left behind %s." if r["won"] else "They carried off %s.") % " and ".join(goods))
	if r["burned"] != "":
		lines.append("A hut burned down.")
	lines.append("The village is safe for now. This is as far as the story goes in this version; keep building as long as you like." if r["won"] else "The village lives on. This is as far as the story goes in this version; keep building, or start again and be ready next time.")
	_open("The village stands!" if r["won"] else "Plundered", "\n".join(lines), [["Back to work", "", func() -> void: pass]], true, "hud2/banner_victory" if r["won"] else "hud2/banner_defeat")
