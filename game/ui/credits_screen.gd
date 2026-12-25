class_name CreditsScreen
extends PanelContainer
## Who and what the game is made with.

signal closed

const LINES := [
	["A game by", "zé"],
	["Design and code", "zé, with Claude"],
	["Paintings, icons and music", "made with Google Gemini"],
	["Ground textures", "made with ChatGPT"],
	["Engine and models", "Godot Engine · Blender"],
	["Sounds", "Kenney (CC0)\nWildfire Games, 0 A.D. (CC BY-SA 3.0)\nwildfiregames.com · creativecommons.org/licenses/by-sa/3.0"],
	["Letters", "Cinzel (The Cinzel Project Authors)\nAlegreya Sans (The Alegreya Sans Project Authors)\nboth under the SIL Open Font License 1.1"],
]


func _ready() -> void:
	theme = HudTheme.make()
	add_theme_stylebox_override("panel", HudArt.sheet(16))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 11)
	box.custom_minimum_size.x = 620
	add_child(box)
	var t := HudArt.title(Label.new(), 38)
	t.text = "Credits"
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(t)
	box.add_child(HudTheme.rule(0, HudArt.INK_RED))
	for line: Array in LINES:
		var pair := VBoxContainer.new()
		pair.add_theme_constant_override("separation", 0)
		box.add_child(pair)
		for i in 2:
			var l := HudArt.ink(Label.new(), 17 if i == 0 else 22, HudArt.INK_SOFT if i == 0 else HudArt.INK)
			l.text = line[i]
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			pair.add_child(l)
	var back := HudTheme.primary(Button.new(), 22)
	back.text = "Back"
	back.focus_mode = Control.FOCUS_NONE
	back.custom_minimum_size = Vector2(220, 56)
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	back.pressed.connect(func() -> void: closed.emit())
	box.add_child(back)
