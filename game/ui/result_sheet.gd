class_name ResultSheet
extends Control
## The end of a battle: the field darkens, the banner comes down, the numbers run up, and then the ways on.

signal again
signal change
signal home

const SHADE := 0.5

var _shade: ColorRect
var _sheet: PanelContainer
var _banner: TextureRect
var _title: Label
var _where: Label
var _numbers: Array[Label] = []
var _row: HBoxContainer
## Buttons of the simulator, and the one that leads back to the village after a raid (or on with the story).
var _again: Button
var _change: Button
var _home: Button
var _kind := ""


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	visible = false
	_shade = ColorRect.new()
	_shade.color = Color(0.05, 0.025, 0.02, SHADE)
	_shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_shade)
	var middle := CenterContainer.new()
	middle.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(middle)
	_sheet = PanelContainer.new()
	_sheet.add_theme_stylebox_override("panel", HudArt.sheet(18))
	middle.add_child(_sheet)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	_sheet.add_child(box)
	_banner = HudArt.icon_rect(null, 120)
	_banner.custom_minimum_size = Vector2(560, 180)
	box.add_child(_banner)
	_title = HudArt.title(Label.new(), 56)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_title)
	_where = HudArt.ink(Label.new(), 21, HudArt.INK_SOFT)
	_where.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_where)
	box.add_child(HudTheme.rule(0, HudArt.INK_RED))
	var stats := HBoxContainer.new()
	stats.alignment = BoxContainer.ALIGNMENT_CENTER
	stats.add_theme_constant_override("separation", 50)
	box.add_child(stats)
	for t in ["Enemies killed", "Your losses", "Time"]:
		var col := VBoxContainer.new()
		col.custom_minimum_size.x = 150
		col.add_theme_constant_override("separation", -4)
		stats.add_child(col)
		var n := HudArt.title(Label.new(), 44, HudArt.INK)
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(n)
		_numbers.append(n)
		var l := HudArt.ink(Label.new(), 19, HudArt.INK_SOFT)
		l.text = t
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(l)
	_row = HBoxContainer.new()
	_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_row.add_theme_constant_override("separation", 14)
	box.add_child(_row)
	_again = _button("Play again", func() -> void: again.emit())
	_change = _button("Change armies", func() -> void: change.emit())
	_home = _button("Return to the village", func() -> void: home.emit())
	_home.visible = false


func _button(text: String, what: Callable) -> Button:
	var b := HudTheme.primary(Button.new(), 22)
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(230, 58)
	b.pressed.connect(what)
	_row.add_child(b)
	return b


func dress(kind: String) -> void:
	## "" for the simulator, "village" for a raid, "story" for the battle that opens the story.
	_kind = kind
	_home.visible = kind != ""
	_again.visible = kind != "village"
	_change.visible = kind == ""
	if kind == "story":
		_again.text = "Try again"


func open(won: bool, title: String, where: String, killed: int, lost: int, seconds: float) -> void:
	visible = true
	if _kind == "story":
		# Lost or won the tale goes on, but he may want to do better.
		title = "The ford is held" if won else "The ford has fallen"
		where = "The last raft is off the sand." if won else "The rafts left half empty. Hold longer, or go on with what is left."
		_again.visible = not won
		_home.text = "Go on"
	_banner.texture = HudArt.tex("hud2/banner_victory" if won else "hud2/banner_defeat")
	_title.text = title
	_where.text = where
	_where.visible = where != ""
	_numbers[2].text = "%d:%02d" % [int(seconds) / 60, int(seconds) % 60]
	# The last blows are seen first, then everything in its turn.
	Motion.rise(_shade, 0.35, Vector2.ZERO, 0.8)
	Motion.pop(_sheet, 0.7)
	Motion.rise(_banner, 0.85, Vector2(0, -50), 0.5)
	Motion.rise(_title, 1.05, Vector2(0, 14), 0.4)
	Motion.count(_numbers[0], killed, 1.2)
	Motion.count(_numbers[1], lost, 1.35)
	Motion.rise(_row, 1.6, Vector2(0, 16))
	# A click meant for the field, as the last man falls, must not press a button that is still coming.
	if not Motion.still():
		_row.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
		await get_tree().create_timer(1.7, true, false, true).timeout
		_row.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_INHERITED
