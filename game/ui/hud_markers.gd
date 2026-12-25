class_name HudMarkers
extends Control
## A small marker over each group on the field: men left, a morale bar and an icon when something is
## wrong. The group's name and what it is doing show when it is picked or under the mouse.

signal pressed(group: BattleGroup, add: bool)
signal gate_toggled(gate: int)
signal gate_attacked(gate: int)

const TEAM_COLORS := [Color(0.35, 0.55, 0.95), Color(0.92, 0.35, 0.28)]
const LIFT := 3.0
const BAR := 30.0
## How far (px) a tag may move up to make room.
const FARTHEST := 64.0

var _markers: Dictionary = {}
var _gates: Array[GateMarker] = []


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func setup(sim: BattleSim) -> void:
	for b: Dictionary in _markers.values():
		(b["root"] as Control).queue_free()
	_markers.clear()
	for m in _gates:
		m.queue_free()
	_gates.clear()
	for i in sim.terrain.gates.size():
		var m := GateMarker.make(i)
		m.toggled.connect(func(gate: int) -> void: gate_toggled.emit(gate))
		m.attacked.connect(func(gate: int) -> void: gate_attacked.emit(gate))
		add_child(m)
		_gates.append(m)
	for g in sim.groups:
		add_group(g)


func add_group(g: BattleGroup) -> void:
	## A group that appears mid-battle (a split, a join).
	if not _markers.has(g):
		_markers[g] = _make(g)


func tag_of(g: BattleGroup) -> Control:
	return _markers[g]["root"] if _markers.has(g) else null


func rebuild(g: BattleGroup) -> void:
	## A new marker for a group whose size changed.
	if _markers.has(g):
		(_markers[g]["root"] as Control).queue_free()
	_markers[g] = _make(g)


func refresh(sim: BattleSim, selected: Array[BattleGroup], camera: Camera3D, holds_fort := false) -> void:
	for m in _gates:
		m.refresh(sim, camera, holds_fort)
	for g: BattleGroup in _markers:
		_update(sim, g, _markers[g], g in selected, camera)
	_spread()


func _spread() -> void:
	## Tags of groups that stand close together don't cover one another: the farther one moves up, but
	## never so far that it is no longer over its men.
	var shown: Array[Control] = []
	for b: Dictionary in _markers.values():
		if (b["root"] as Control).visible:
			shown.append(b["root"])
	shown.sort_custom(func(a: Control, b: Control) -> bool: return a.position.y + a.size.y > b.position.y + b.size.y)
	for i in shown.size():
		var home := shown[i].position.y
		for turn in 3:
			var moved := false
			for k in i:
				var both := shown[i].get_rect().intersection(shown[k].get_rect())
				if both.size.x > 2.0 and both.size.y > 2.0:
					shown[i].position.y = shown[k].position.y - shown[i].size.y - 2.0
					moved = true
			if not moved:
				break
		shown[i].position.y = maxf(shown[i].position.y, home - FARTHEST)


func _make(g: BattleGroup) -> Dictionary:
	## A small marker over each group: men left and a morale bar. Name and state show when the group
	## is selected or under the mouse, or when something is wrong (wavering, flanked).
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
			pressed.emit(grp, mb.shift_pressed)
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
	name_label.add_theme_font_size_override("font_size", 17)
	name_label.add_theme_color_override("font_color", col.darkened(0.45))
	box.add_child(name_label)
	var count := Label.new()
	count.mouse_filter = Control.MOUSE_FILTER_IGNORE
	count.add_theme_font_size_override("font_size", 18)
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
	bar_bg.custom_minimum_size = Vector2(BAR, 4)
	bar_bg.color = Color(0.2, 0.13, 0.08, 0.85)
	bar_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(bar_bg)
	var bar := ColorRect.new()
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.anchor_bottom = 1.0
	bar_bg.add_child(bar)
	var state := Label.new()
	state.mouse_filter = Control.MOUSE_FILTER_IGNORE
	state.add_theme_font_size_override("font_size", 17)
	box.add_child(state)
	add_child(root)
	rec.merge({"root": root, "plate": plate, "count": count, "bar": bar, "state": state, "name": name_label, "glyph": glyph, "hover": false})
	return rec


func _update(sim: BattleSim, g: BattleGroup, b: Dictionary, is_selected: bool, camera: Camera3D) -> void:
	var root: Control = b["root"]
	if not g.on_field() or camera == null:
		root.visible = false
		return
	var c := g.centroid()
	var world := Vector3(c.x, sim.terrain.height(c) + LIFT, c.y)
	if camera.is_position_behind(world):
		root.visible = false
		return
	root.visible = true
	var waver := sim.is_wavering(g)
	var trouble := waver or sim.is_flanked(g)
	var open: bool = is_selected or b["hover"]
	(b["name"] as Label).visible = open
	var count: Label = b["count"]
	count.text = str(g.alive_count())
	var bar: ColorRect = b["bar"]
	# A share of the groove, which is as wide as the tag: with the name open a full bar looked a third full.
	bar.anchor_right = clampf(g.morale / g.max_morale, 0.0, 1.0)
	bar.color = Color(0.3, 0.62, 0.22)
	if waver:
		bar.color = Color(0.85, 0.55, 0.1)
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
	if sim.is_surrounded(g):
		tcol = HudArt.INK_RED
	state.add_theme_color_override("font_color", tcol)
	root.reset_size()
	var screen := camera.unproject_position(world)
	root.position = (screen - Vector2(root.size.x * 0.5, root.size.y)).round()


static func fight_text(g: BattleGroup) -> String:
	return "fights at %d%%" % roundi(g.fight * 100.0)


static func state_text(sim: BattleSim, g: BattleGroup, with_fight := true) -> String:
	## Short state under a banner; empty when the group just holds.
	var parts: Array[String] = []
	if sim.is_surrounded(g):
		parts.append("SURROUNDED")
	elif sim.is_flanked(g):
		parts.append("Flanked!")
	if g.outnum >= float(sim.rules.get("outnumber_from", 1.8)):
		parts.append("Outnumbered")
	if sim.is_wavering(g):
		parts.append("Shaken")
	if with_fight and g.fight < 0.9:
		parts.append(fight_text(g))
	if g.charging:
		parts.append("Charging")
	elif g.shield_wall:
		parts.append("Shield Wall %d s" % ceili(maxf(0.0, g.wall_until - sim.time)))
	elif g.stance == "defensive":
		parts.append("Holding")
	elif g.order == "hold":
		parts.append("Standing")
	elif g.order == "move":
		parts.append("Moving")
	elif g.order == "form":
		parts.append("Forming up")
	elif g.order == "retreat":
		parts.append("Retreating")
	elif g.order == "flank":
		parts.append("Flanking")
	elif g.order == "encircle":
		parts.append("Encircling")
	elif g.order == "breach":
		parts.append("Ramming the gate" if g.ram_swing > 0.0 else "Going for the gate")
	elif g.order == "attack":
		parts.append("Attacking")
	elif g.order == "advance":
		parts.append("Advancing")
	if sim.time < g.fury_until:
		parts.append("Fury")
	if sim.terrain.on_walk(g.centroid()):
		parts.append("On the wall")
	elif sim.terrain.slope_at(g.centroid()) > float(sim.rules.get("climb_exposed_slope", 0.8)):
		parts.append("Climbing")
	if sim.time < g.aimed_until:
		parts.append("Aimed")
	return " · ".join(parts)
