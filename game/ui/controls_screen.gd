class_name ControlsScreen
extends VBoxContainer
## Every key and mouse button of the game, in the Settings.

const LISTS := [
	["Everywhere", [
		["W A S D, arrows", "Move the camera"],
		["Q  E, middle mouse", "Turn it"],
		["Mouse wheel", "Closer and farther"],
		["Space", "Pause"],
		["N", "Music on or off"],
		["Esc", "One step back, then the menu"],
	]],
	["Village", [
		["Left click", "Pick a building, place, draw a road"],
		["Shift + click", "Place and keep it in hand"],
		["Right click", "Put down what is in hand"],
		["R", "Road: hold and draw, or click by click"],
		["T", "Turn the building in hand, or the one picked"],
		["0 to 9", "The buildings, as on the bar"],
		["B   X", "Send the scout, pull down"],
		["C   F   G   V", "Chieftain, elders, stores, warriors"],
		["F1  F2  F3", "Speed"],
		["F5", "Save"],
	]],
	["Battle: choosing", [
		["Click", "A group, its tag or its card"],
		["Double click a card", "Go to the group"],
		["Drag a box", "Loose soldiers"],
		["Shift", "Add to those chosen"],
		["1 to 8", "Your groups (twice: go there)"],
		["Ctrl + A", "Everybody"],
		["T", "Slow motion"],
		["I", "Troops of the battle"],
		["Enter", "Start the battle"],
	]],
	["Battle: orders", [
		["Click ground or enemy", "Move, attack"],
		["Z", "Advance (nobody chosen: all)"],
		["H   R", "Hold, retreat"],
		["L   C", "Draw a line, a column"],
		["B", "Encircle"],
		["X   J", "Split, join"],
		["F   G   V", "Abilities"],
		["O", "Open or shut your gate"],
	]],
]


func _init() -> void:
	add_theme_constant_override("separation", 18)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 56)
	grid.add_theme_constant_override("v_separation", 18)
	add_child(grid)
	for list: Array in LISTS:
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 3)
		grid.add_child(col)
		var t := HudArt.title(Label.new(), 22)
		t.text = list[0]
		col.add_child(t)
		for line: Array in list[1]:
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 14)
			col.add_child(row)
			var k := HudArt.ink(Label.new(), 18, HudArt.INK)
			k.text = line[0]
			k.custom_minimum_size.x = 188
			row.add_child(k)
			var what := HudArt.ink(Label.new(), 18, HudArt.INK_SOFT)
			what.text = line[1]
			what.custom_minimum_size.x = 340
			row.add_child(what)
