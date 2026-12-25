class_name StorySheet
extends PanelContainer
## Story Mode on the main menu: what it is, whether the Shaman shows the way, and off it goes.

signal closed
signal begun

const WIDE := 620.0
## What of the painting is shown over it: middle and closeness (StoryPicture).
const VIEW := Vector3(0.40, 0.70, 1.55)


func _ready() -> void:
	theme = HudTheme.make()
	add_theme_stylebox_override("panel", HudArt.sheet(12))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	box.custom_minimum_size.x = WIDE
	add_child(box)
	var t := HudArt.title(Label.new(), 38)
	t.text = "Story Mode"
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(t)
	box.add_child(HudTheme.rule(0, HudArt.INK_RED))
	var picture := StoryPicture.new(load("res://assets/ui/story/beach.jpg"), VIEW)
	picture.custom_minimum_size = Vector2(WIDE, 210)
	box.add_child(picture)
	box.add_child(_words("Your people have lost their land. Hold the ford while the families reach the rafts, then raise a new village across the water.", 22, HudArt.INK))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	row.add_child(AdvisorCard.portrait(58))
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	words.add_theme_constant_override("separation", 0)
	row.add_child(words)
	var name := HudArt.ink(Label.new(), 22)
	name.text = "The Shaman shows you the way"
	words.add_child(name)
	var help := _words("Small cards in the corner. Off if you know how to play.", 18, HudArt.INK_SOFT)
	help.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	words.add_child(help)
	var tips := SwitchButton.new()
	tips.set_pressed_no_signal(GameSettings.tips)
	tips.toggled.connect(func(on: bool) -> void:
		GameSettings.tips = on
		GameSettings.save())
	row.add_child(tips)
	box.add_child(row)
	if not CitySave.read(CitySave.AUTO).is_empty():
		box.add_child(_words("The new village will take the place of the one that saved itself. A village you saved with F5 stays.", 18, HudArt.INK_SOFT))
	var below := HBoxContainer.new()
	below.alignment = BoxContainer.ALIGNMENT_CENTER
	below.add_theme_constant_override("separation", 16)
	box.add_child(below)
	var back := Button.new()
	back.text = "Back"
	back.add_theme_font_size_override("font_size", 21)
	back.pressed.connect(func() -> void: closed.emit())
	var begin := HudTheme.primary(Button.new(), 22)
	begin.text = "Begin the story"
	begin.pressed.connect(func() -> void: begun.emit())
	for b: Button in [back, begin]:
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(200 if b == back else 300, 58)
		below.add_child(b)


static func _words(text: String, size: int, col: Color) -> Label:
	var l := HudArt.ink(Label.new(), size, col)
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l
