class_name MainMenu
extends Control
## The title screen (zé, 2026-12-09): the painted island with the ages stacked on it, the menu on the
## left over the sea. Story Mode and Credits are shown but locked until they exist;
## The Village is the first playable slice of the city (0.2.1); Combat Simulator opens the battle setup, Troop Stats every number of the game. The music is the Music autoload, so it carries on.

const BATTLE_SCENE := "res://battle/battle.tscn"
const VILLAGE_SCENE := "res://city/city.tscn"
## [label, id, ready?]
const ITEMS := [
	["Story Mode", "story", false],
	["The Village", "village", true],
	["Combat Simulator", "simulator", true],
	["Troop Stats", "stats", true],
	["Settings", "settings", true],
	["Credits", "credits", false],
	["Quit", "quit", true],
]
var buttons: Dictionary = {}
## The Settings or Troop Stats sheet lying over the menu, if one is open.
var _sheet: Control


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = _make_theme()
	var bg := TextureRect.new()
	bg.texture = load("res://assets/ui/menu_bg.jpg")
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	# A soft shade over the sea on the left, so the logo and buttons read clearly.
	var shade := TextureRect.new()
	var grad := Gradient.new()
	grad.set_color(0, Color(0.08, 0.03, 0.02, 0.62))
	grad.set_color(1, Color(0.08, 0.03, 0.02, 0.0))
	grad.add_point(0.55, Color(0.08, 0.03, 0.02, 0.38))
	var gt := GradientTexture2D.new()
	gt.gradient = grad
	gt.width = 256
	gt.height = 4
	shade.texture = gt
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	shade.anchor_bottom = 1.0
	shade.anchor_right = 0.5
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)

	var col := VBoxContainer.new()
	col.anchor_top = 0.0
	col.anchor_bottom = 1.0
	col.offset_left = 150
	col.offset_right = 150 + 520
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 14)
	add_child(col)
	var logo := Label.new()
	logo.text = "STRATA"
	logo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	HudArt.on_stone(logo, 128)
	logo.add_theme_constant_override("outline_size", 22)
	logo.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.5))
	logo.add_theme_constant_override("shadow_offset_x", 4)
	logo.add_theme_constant_override("shadow_offset_y", 6)
	col.add_child(logo)
	var gap := Control.new()
	gap.custom_minimum_size.y = 26
	col.add_child(gap)
	for item: Array in ITEMS:
		var b := _menu_button(item[0], item[2])
		b.pressed.connect(_on_pressed.bind(item[1]))
		buttons[item[1]] = b
		var row := CenterContainer.new()
		row.add_child(b)
		col.add_child(row)

	var version := Label.new()
	version.text = str(ProjectSettings.get_setting("application/config/version", ""))
	HudArt.on_stone(version, 16)
	version.anchor_left = 1.0
	version.anchor_right = 1.0
	version.anchor_top = 1.0
	version.anchor_bottom = 1.0
	version.offset_left = -300
	version.offset_right = -24
	version.offset_top = -44
	version.offset_bottom = -16
	version.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(version)
	var music := get_node_or_null("/root/Music") as MusicPlayer
	if music != null:
		music.play_theme()


func _menu_button(label: String, can_use: bool) -> Button:
	var b := Button.new()
	b.text = label
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(380, 66)
	b.add_theme_font_size_override("font_size", 28)
	if not can_use:
		b.disabled = true
		b.icon = HudArt.tex("hud2/icons/lock")
		b.tooltip_text = "Coming soon"
		# Disabled controls ignore the mouse for tooltips unless they still pass it on.
		b.mouse_filter = Control.MOUSE_FILTER_PASS
	return b


func _on_pressed(id: String) -> void:
	match id:
		"village":
			_open(_village_sheet())
		"simulator":
			get_tree().change_scene_to_file(BATTLE_SCENE)
		"settings":
			_open(SettingsScreen.new())
		"stats":
			var stats := StatsScreen.new()
			stats.theme = HudTheme.make()
			_open(stats)
			stats.open()
		"quit":
			get_tree().quit()


func _village_sheet() -> Control:
	## Go on with the last village, or land on a new shore.
	var p := VillageSheet.new()
	p.chosen.connect(func(save: String) -> void:
		CityScene.open_save = save
		get_tree().change_scene_to_file(VILLAGE_SCENE))
	return p


func _open(sheet: Control) -> void:
	_close()
	_sheet = ColorRect.new()
	(_sheet as ColorRect).color = Color(0.08, 0.03, 0.02, 0.6)
	_sheet.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_sheet)
	var middle := CenterContainer.new()
	middle.set_anchors_preset(Control.PRESET_FULL_RECT)
	_sheet.add_child(middle)
	middle.add_child(sheet)
	sheet.connect("closed", _close)


func _close() -> void:
	if _sheet != null:
		_sheet.queue_free()
		_sheet = null


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		_close()


func _make_theme() -> Theme:
	var th := Theme.new()
	th.default_font = HudArt.font(true)
	th.set_stylebox("normal", "Button", HudArt.button("", 12, 28))
	th.set_stylebox("hover", "Button", HudArt.button("hover", 12, 28))
	th.set_stylebox("pressed", "Button", HudArt.button("pressed", 12, 28))
	th.set_stylebox("hover_pressed", "Button", HudArt.button("pressed", 12, 28))
	th.set_stylebox("disabled", "Button", HudArt.button("disabled", 12, 28))
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		th.set_color(c, "Button", HudArt.INK)
	th.set_color("font_hover_color", "Button", HudArt.INK_RED)
	th.set_color("font_disabled_color", "Button", Color(0.36, 0.3, 0.26))
	th.set_constant("outline_size", "Button", 0)
	th.set_constant("icon_max_width", "Button", 30)
	th.set_constant("h_separation", "Button", 12)
	th.set_stylebox("panel", "TooltipPanel", HudArt.tooltip())
	th.set_color("font_color", "TooltipLabel", HudArt.INK)
	th.set_font_size("font_size", "TooltipLabel", 18)
	return th
