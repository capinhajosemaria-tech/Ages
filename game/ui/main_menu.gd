class_name MainMenu
extends Control
## The title screen (zé, 2026-12-09): the painted island with the ages stacked on it, the menu on the
## left over the sea. Since 0.2.4.2 the painting moves, the menu is a list of carved names (mouse or
## arrow keys) and sheets open over it. With a village saved, Continue comes first. The music is the
## Music autoload, so it carries on.

const BATTLE_SCENE := "res://battle/battle.tscn"
const VILLAGE_SCENE := "res://city/city.tscn"
## [label, id, what it is]. Two short lines at most: a long one would run over the ship in the painting.
const ITEMS := [
	["Story Mode", "story", "A tribe driven from its land,\na ford to hold, and a new shore."],
	["The Village", "village", "Build, feed and defend\nthe first village of your people."],
	["Combat Simulator", "simulator", "Ready-made battles,\nor your own armies on any map."],
	["Troop Stats", "stats", "Every troop side by side,\nand every number to tune."],
	["Settings", "settings", "Sound, picture, camera\nand the list of keys."],
	["Credits", "credits", "Who and what the game is made with."],
	["Quit", "quit", "Back to the desktop."],
]
var buttons: Dictionary = {}
var _column: VBoxContainer
var _about: Label
var _about_of := ""
## The sheet lying over the menu (with its shade), if one is open.
var _sheet: Control
## The long opening is for the first time only; coming back from a battle the menu is there sooner.
static var _opened := false


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = HudTheme.make()
	add_child(MenuPainting.new())
	# A soft shade over the sea on the left, so the names read clearly, and one along the bottom.
	var left := HudTheme.shade(Color(0.07, 0.025, 0.02, 0.78), Color(0.07, 0.025, 0.02, 0.0), true)
	left.anchor_right = 0.52
	add_child(left)
	var low := HudTheme.shade(Color(0.05, 0.02, 0.02, 0.0), Color(0.05, 0.02, 0.02, 0.6))
	low.anchor_top = 0.82
	add_child(low)

	_column = VBoxContainer.new()
	_column.anchor_bottom = 1.0
	_column.offset_left = 130
	_column.offset_right = 130 + 620
	_column.alignment = BoxContainer.ALIGNMENT_CENTER
	_column.add_theme_constant_override("separation", 4)
	add_child(_column)
	# The logo zé chose on 2026-12-11: pale stone, a rim of bronze and the amber gem.
	var logo := TextureRect.new()
	logo.name = "Logo"
	logo.texture = load("res://assets/ui/strata_logo.png")
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.custom_minimum_size = Vector2(620, 184)
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_column.add_child(logo)
	var under := HudArt.on_stone(Label.new(), 26)
	under.text = "A city through seven ages"
	under.add_theme_color_override("font_color", HudArt.GOLD.lightened(0.2))
	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_left", 8)
	pad.add_theme_constant_override("margin_top", 10)
	pad.add_theme_constant_override("margin_bottom", 34)
	pad.add_child(under)
	_column.add_child(pad)
	var items := ITEMS.duplicate()
	var save := CitySave.newest()
	if save != "":
		var d := CitySave.read(save)
		items.push_front(["Continue", "continue", "Back to your village: %d people,\nsaved %s." % [int(d["people"]), String(d["saved"]).left(16)]])
	for item: Array in items:
		var b := MenuItem.make(item[0])
		b.pressed.connect(_on_pressed.bind(item[1]))
		b.focus_entered.connect(_tell.bind(String(item[1]), String(item[2])))
		buttons[item[1]] = b
		_column.add_child(b)
	_about = HudArt.on_stone(Label.new(), 21)
	_about.custom_minimum_size.y = 60
	var about_pad := MarginContainer.new()
	about_pad.add_theme_constant_override("margin_left", 30)
	about_pad.add_theme_constant_override("margin_top", 20)
	about_pad.add_child(_about)
	_column.add_child(about_pad)

	var version := HudArt.on_stone(Label.new(), 18)
	version.text = str(ProjectSettings.get_setting("application/config/version", ""))
	version.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	version.offset_left = -300
	version.offset_right = -28
	version.offset_top = -48
	version.offset_bottom = -18
	version.modulate.a = 0.75
	version.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(version)

	var pace := 0.35 if _opened else 1.0
	_opened = true
	Motion.rise(logo, 0.35 * pace, Vector2(0, -26), 0.9 * pace)
	Motion.rise(under, 0.8 * pace, Vector2(-20, 0), 0.6 * pace)
	Motion.rise_all(buttons.values(), 0.07 * pace, 0.9 * pace, Vector2(-46, 0))
	Motion.rise(about_pad, 1.5 * pace, Vector2.ZERO, 0.4)
	(buttons.values()[0] as MenuItem).grab_focus.call_deferred(true)
	var music := get_node_or_null("/root/Music") as MusicPlayer
	if music != null:
		music.play_theme()


func _tell(id: String, text: String) -> void:
	## What the lit line is about, under the menu.
	if id == _about_of:
		return
	_about_of = id
	_about.text = text
	Motion.rise(_about, 0.0, Vector2(-12, 0), 0.25)


func _on_pressed(id: String) -> void:
	match id:
		"continue":
			CityScene.open_save = CitySave.newest()
			Flow.go(self, VILLAGE_SCENE, "The Village")
		"story":
			var s := StorySheet.new()
			s.begun.connect(func() -> void:
				# A new story shows the way from the first step, also in the village.
				GameSettings.village_known = false
				GameSettings.save()
				StoryScene.tell(self, "flight"))
			_open(s)
		"village":
			_open(_village_sheet())
		"simulator":
			Flow.go(self, BATTLE_SCENE, "Combat Simulator")
		"settings":
			_open(SettingsScreen.new())
		"credits":
			_open(CreditsScreen.new())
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
		Flow.go(self, VILLAGE_SCENE, "The Village"))
	return p


func _open(sheet: Control) -> void:
	_drop()
	var shade := ColorRect.new()
	shade.color = Color(0.06, 0.025, 0.02, 0.55)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_sheet = shade
	add_child(shade)
	var middle := CenterContainer.new()
	middle.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.add_child(middle)
	middle.add_child(sheet)
	sheet.connect("closed", _close)
	# The menu steps back while the sheet is open, and the arrow keys leave it alone.
	Motion.fade(_column, 0.0, 0.2)
	_column.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	Motion.rise(shade, 0.0, Vector2.ZERO, 0.2)
	Motion.pop(sheet, 0.05)


func _close() -> void:
	if _sheet == null:
		return
	var old := _sheet
	_sheet = null
	old.mouse_filter = Control.MOUSE_FILTER_IGNORE
	Motion.leave(old, old.queue_free, false)
	Motion.fade(_column, 1.0)
	_column.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
	var again := buttons.get(_about_of) as MenuItem
	if again != null:
		again.grab_focus(true)


func _drop() -> void:
	if _sheet != null:
		_sheet.queue_free()
		_sheet = null


func _input(event: InputEvent) -> void:
	if Flow.escape(self, event):
		_unhandled_input(event)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		_close()
