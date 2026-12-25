class_name BriefingPanel
extends PanelContainer
## The battle picked on the Combat Simulator: its map, what it is about, and who fights on each side.

var _photo: TextureRect
var _name: Label
var _tags: HBoxContainer
var _text: Label
var _sides: Array[VBoxContainer] = []
var _box: VBoxContainer


func _init() -> void:
	theme = HudTheme.make()
	add_theme_stylebox_override("panel", HudArt.sheet(0))
	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", 12)
	add_child(_box)
	_photo = TextureRect.new()
	_photo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_photo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_photo.custom_minimum_size = Vector2(500, 210)
	_box.add_child(_photo)
	var head := HBoxContainer.new()
	_box.add_child(head)
	_name = HudArt.title(Label.new(), 32)
	_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name.clip_text = true
	head.add_child(_name)
	_tags = HBoxContainer.new()
	head.add_child(_tags)
	_text = HudArt.ink(Label.new(), 20)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.custom_minimum_size.x = 500
	_box.add_child(_text)
	_box.add_child(HudTheme.rule(0, HudArt.INK_SOFT))
	var both := HBoxContainer.new()
	both.add_theme_constant_override("separation", 24)
	_box.add_child(both)
	for team in 2:
		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_theme_constant_override("separation", 4)
		both.add_child(col)
		_sides.append(col)


func show_battle(title: String, text: String, role: String, picture: Texture2D, armies: Array) -> void:
	## armies: for each side, a list of [unit id, name, groups] and the men in all.
	_photo.texture = picture
	_photo.visible = picture != null
	_name.text = title
	for c in _tags.get_children():
		c.queue_free()
	if role != "":
		_tags.add_child(ScenarioCard.chip(role))
	_text.text = text
	for team in armies.size():
		var col := _sides[team]
		for c in col.get_children():
			c.queue_free()
		var side: Dictionary = armies[team]
		var head := HudArt.ink(Label.new(), 21, Color(0.1, 0.22, 0.55) if team == 0 else Color(0.6, 0.12, 0.06))
		head.text = "%s  ·  %d men" % ["You" if team == 0 else "Enemy", side["men"]]
		col.add_child(head)
		for u: Array in side["units"]:
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 8)
			row.add_child(HudArt.icon_rect(HudArt.unit_icon(u[0]), 28))
			var l := HudArt.ink(Label.new(), 19)
			l.text = "%s  ×%d" % [u[1], u[2]]
			row.add_child(l)
			col.add_child(row)
	Motion.rise(_box, 0.0, Vector2(18, 0), 0.25)
