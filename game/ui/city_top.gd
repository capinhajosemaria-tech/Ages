class_name CityTop
extends PanelContainer
## The bar on top of the village: goods, people, morale and warriors, the speeds and the menu. Each cell
## tells more when the mouse rests on it; a click on the goods opens the ledger of the stores.

signal speed_pressed(s: int)
signal menu_pressed
signal stores_pressed
signal bands_pressed

const SOFT := Color(0.62, 0.36, 0.06)

var speeds: Array[RoundButton] = []
var _values: Dictionary = {}


func _init() -> void:
	add_theme_stylebox_override("panel", HudArt.bar(10))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	add_child(row)
	for g: String in CitySim.GOODS:
		var cell := _cell(row, g, "city/" + g, 104)
		cell.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		cell.gui_input.connect(func(e: InputEvent) -> void:
			if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
				stores_pressed.emit())
	_cell(row, "people", "hud2/icons/people", 118)
	_cell(row, "morale", "city/morale", 100)
	var men := _cell(row, "warriors", "", 108)
	men.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	men.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			bands_pressed.emit())
	for i in 4:
		var b := _round(["pause", "normal", "fast", "fastest"][i], ["Spc", "F1", "F2", "F3"][i], ["Pause  [Space]", "Normal speed  [F1]", "Twice as fast  [F2]", "Four times as fast  [F3]"][i], ["", "1×", "2×", "4×"][i])
		b.pressed.connect(func() -> void: speed_pressed.emit(i))
		row.add_child(b)
		speeds.append(b)
	var menu := _round("menu", "Esc", "Menu: save, load, settings, leave  [Esc]", "")
	menu.pressed.connect(menu_pressed.emit)
	row.add_child(menu)


func _cell(row: Control, id: String, art: String, wide: float) -> Control:
	var cell := HBoxContainer.new()
	cell.add_theme_constant_override("separation", 6)
	cell.custom_minimum_size.x = wide
	cell.mouse_filter = Control.MOUSE_FILTER_STOP
	var pic := HudArt.tex(art) if art != "" else HudArt.unit_icon("spear_warrior")
	cell.add_child(HudArt.icon_rect(pic, 42))
	var two := VBoxContainer.new()
	two.alignment = BoxContainer.ALIGNMENT_CENTER
	two.add_theme_constant_override("separation", -4)
	two.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var big := HudArt.ink(Label.new(), 25)
	var small := HudArt.ink(Label.new(), 16, HudArt.INK_SOFT)
	two.add_child(big)
	two.add_child(small)
	cell.add_child(two)
	row.add_child(cell)
	_values[id] = [big, small, cell]
	return cell


static func _round(icon: String, key: String, tip: String, label: String) -> RoundButton:
	var b := RoundButton.new()
	b.icon = icon
	b.key = key
	b.tooltip_text = tip
	b.diameter = 48
	b.label = label
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return b


static func light(b: RoundButton, active: bool, disabled: bool) -> void:
	if b.active != active or b.disabled != disabled:
		b.active = active
		b.disabled = disabled
		b.queue_redraw()


func _say(id: String, big: String, small: String, tip: String, big_col := HudArt.INK, small_col := HudArt.INK_SOFT) -> void:
	var v: Array = _values[id]
	(v[0] as Label).text = big
	(v[1] as Label).text = small
	(v[0] as Label).add_theme_color_override("font_color", big_col)
	(v[1] as Label).add_theme_color_override("font_color", small_col)
	(v[2] as Control).tooltip_text = tip


func refresh(sim: CitySim, speed: int) -> void:
	for g: String in CitySim.GOODS:
		var n := roundi(sim.balance(g))
		var full := sim.is_full(g) and n >= 0
		_say(g, str(int(sim.stock[g])), "full" if full else ("%+d / min" % n if n != 0 else "steady"), account(sim, g),
			CityHud.RED if (g == "food" and sim.stock[g] < 10.0) else HudArt.INK, SOFT if full else (CityHud.RED if n < 0 else HudArt.INK_SOFT))
	_say("people", "%d / %d" % [sim.people, sim.homes()], "%d idle" % sim.idle() if sim.idle() > 0 else "all at work", _homes(sim))
	var going := sim.heading()
	_say("morale", str(roundi(sim.morale)), "rising" if going > sim.morale + 1.0 else ("falling" if going < sim.morale - 1.0 else "steady"), feelings(sim),
		CityHud.RED if not sim.content() else HudArt.INK, CityHud.RED if going < sim.morale - 1.0 else HudArt.INK_SOFT)
	# Those in training eat like the others but can't fight yet: say how many they are.
	var ready := 0
	for g in sim.groups:
		ready += int(g["size"])
	var learning := sim.warriors() - ready
	_say("warriors", str(sim.warriors()), "none yet" if sim.warriors() == 0 else ("%d training" % learning if learning > 0 else "%d band%s" % [sim.groups.size(), "" if sim.groups.size() == 1 else "s"]),
		"Warriors\nA War Camp trains them. They eat like everybody, but do no other work.\n[V] or click: all your bands")
	for i in speeds.size():
		light(speeds[i], i == speed, false)


static func _homes(sim: CitySim) -> String:
	var out := "%d people, homes for %d" % [sim.people, sim.homes()]
	if sim.people >= sim.homes():
		return out + "\nEvery home is full: a new hut would bring more people."
	if not sim.content():
		return out + "\nNobody wants to come while the morale is under %d." % int(sim.rules["morale"]["welcome"])
	if sim.stock["food"] < sim.used("food") * float(sim.rules["grow_food_minutes"]):
		return out + "\nNew families wait until there is food to spare."
	return out + "\nNew families are on their way."


static func feelings(sim: CitySim) -> String:
	var out := "Morale, from 0 to 100\nHappy people work better, and new families come."
	for m: Array in sim.moods():
		out += "\n%+d  %s" % [roundi(m[1]), m[0]]
	return out + "\nIt is going to %d. Work goes at %d%%." % [roundi(sim.heading()), roundi(sim.spirit() * 100.0)]


static func account(sim: CitySim, good: String) -> String:
	## Where a good comes from and goes to, and how long the stores last if it goes on like this.
	var out := "%s: %d, room for %d\n%+d a minute brought in" % [good.capitalize(), int(sim.stock[good]), int(sim.limit(good)), roundi(sim.made(good))]
	if sim.used(good) > 0.0:
		out += "\n%.*f a minute %s by %d people" % [0 if good == "food" else 1, -sim.used(good), "eaten" if good == "food" else "worn out", sim.people]
	if sim.spoiled(good) >= 0.5:
		out += "\n%d a minute goes bad in the stores" % -roundi(sim.spoiled(good))
	if sim.lost(good) >= 0.5:
		out += "\nThe stores are full: %d a minute is lost" % roundi(sim.lost(good))
	var less := -sim.balance(good)
	if good == "food" and less > 0.5:
		out += "\nThe stores last about %d min. Build a Gatherers' Camp among trees." % maxi(1, roundi(float(sim.stock[good]) / less)) if sim.stock[good] > 0.0 else "\nThe stores are empty!"
	return out + "\n[G] or click: all about the stores"
