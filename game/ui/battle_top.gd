class_name BattleTop
extends PanelContainer
## The bar at the top of a battle: the clock, the speeds, the buttons for the whole battle, and how the
## two armies weigh against each other.

signal speed_pressed(mode: String)
signal stats_pressed
signal advance_pressed
signal menu_pressed

const WEIGH := 130.0
const SPEEDS := [["pause", "Spc", "Pause  [Space]"], ["slow", "T", "Slow motion  [T]"], ["normal", "", "Normal speed"]]

var _clock: Label
var _phase: Label
var _speeds: Dictionary = {}
var _advance: RoundButton
var _men: Label
var _ours: Control
var _theirs: NinePatchRect


func _init() -> void:
	add_theme_stylebox_override("panel", HudArt.bar(10))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(row)
	var time := _column(row, -2, 104.0)
	_clock = _words(time, 30, HudArt.INK)
	_phase = _words(time, 17, HudArt.INK_SOFT)
	row.add_child(divider())
	for spec: Array in SPEEDS:
		var mode: String = spec[0]
		_speeds[mode] = _button(row, mode, spec[1], spec[2], func() -> void: speed_pressed.emit(mode))
	row.add_child(divider())
	_button(row, "stats", "I", "Troops of this battle  [I]", stats_pressed.emit)
	_advance = _button(row, "advance_all", "Z", "General advance  [Z]\nEvery group of yours marches on the nearest enemy and attacks it.", advance_pressed.emit)
	_button(row, "menu", "Esc", "Battle menu  [Esc]\nThe battle waits while it is open.", menu_pressed.emit)
	row.add_child(divider())
	var weigh := _column(row, 5, WEIGH)
	weigh.tooltip_text = "Men on the field: yours in blue, the enemy's in red"
	_men = _words(weigh, 25, HudArt.INK)
	var scales := HudTheme.groove("hud2/fill_blue")
	scales.custom_minimum_size = Vector2(WEIGH, 10)
	weigh.add_child(scales)
	_ours = scales.get_child(0) as Control
	_theirs = _ours.duplicate() as NinePatchRect
	_theirs.texture = HudArt.tex("hud2/fill_red")
	scales.add_child(_theirs)


func speed_button(mode: String) -> RoundButton:
	return _speeds[mode]


func _column(row: Control, gap: int, wide: float) -> VBoxContainer:
	var c := VBoxContainer.new()
	c.add_theme_constant_override("separation", gap)
	c.alignment = BoxContainer.ALIGNMENT_CENTER
	c.custom_minimum_size.x = wide
	row.add_child(c)
	return c


func _words(box: Control, size: int, col: Color) -> Label:
	var l := HudArt.ink(Label.new(), size, col)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(l)
	return l


func _button(row: Control, icon: String, key: String, tip: String, what: Callable) -> RoundButton:
	var b := RoundButton.new()
	b.icon = icon
	b.key = key
	b.diameter = 52.0
	b.tooltip_text = tip
	b.pressed.connect(func() -> void: what.call())
	row.add_child(b)
	return b


static func divider() -> Control:
	var c := HudArt.icon_rect(HudArt.tex("hud2/divider"), 56)
	c.custom_minimum_size = Vector2(10, 58)
	c.stretch_mode = TextureRect.STRETCH_SCALE
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return c


func refresh(sim: BattleSim, speed_mode: String) -> void:
	var deploying := sim.phase == "deploy"
	_clock.text = "--:--" if deploying else "%d:%02d" % [int(sim.time) / 60, int(sim.time) % 60]
	_phase.text = "Deployment" if deploying else {"pause": "Paused", "slow": "Slow motion"}.get(speed_mode, "Battle")
	_phase.add_theme_color_override("font_color", HudArt.INK_RED if speed_mode == "pause" and not deploying else HudArt.INK_SOFT)
	for m: String in _speeds:
		(_speeds[m] as RoundButton).set_state(0.0, "", m == speed_mode, false)
	_advance.set_state(0.0, "", false, deploying)
	var men := [0, 0]
	for g in sim.groups:
		if g.on_field():
			men[g.team] += g.alive_count()
	_men.text = "%d  vs  %d" % [men[0], men[1]]
	var share := float(men[0]) / maxf(1.0, men[0] + men[1])
	_ours.size = Vector2(roundf(WEIGH * share), 10)
	_theirs.position.x = _ours.size.x
	_theirs.size = Vector2(WEIGH - _ours.size.x, 10)
