class_name StoryScene
extends Control
## The story told in a few paintings, each with a line from the Shaman under it: the night the tribe had
## to flee, then the battle at the ford, then the landing and the village. The player turns the pages at
## his own pace (click, Space or Enter) or skips the lot (Esc). What is told is data: common/story/tale.json.

const SCENE := "res://story/story.tscn"
const BATTLE := "res://battle/battle.tscn"
const VILLAGE := "res://city/city.tscn"
const FORD := {"story": "common/story/ford.json", "map_file": "common/maps/the_ford.json", "name": "The Ford",
	"difficulty": "story", "painting": "story/beach"}
const DRIFT := 15.0
const WORDS := 35

## Set before the scene opens: which part is told, and how the battle went.
static var chapter := "flight"
static var held := true

var page := -1
var _panels: Array = []
var _go_text := ""
var _said := ""
var _picture: StoryPicture
var _shown := ""
var _move: Tween
var _words: RichTextLabel
var _writing: Tween
var _box: Control
var _on: Button
var _dots: Control
var _embers: CPUParticles2D
var _left := false


static func tell(from: Node, part: String, ford_held := true) -> void:
	chapter = part
	held = ford_held
	Flow.go(from, SCENE, "")


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	# A click anywhere turns the page: it has to get through to _unhandled_input.
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = HudTheme.night()
	var tale: Dictionary = GameData.read_json(GameData.DATA_DIR + "/common/story/tale.json")["chapters"][chapter]
	_panels = tale["panels"]
	_go_text = tale["go"]
	var dark := ColorRect.new()
	dark.color = Color(0.05, 0.03, 0.025)
	dark.set_anchors_preset(Control.PRESET_FULL_RECT)
	dark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dark)
	_embers = _sparks()
	add_child(_embers)
	var low := HudTheme.shade(Color(0.05, 0.025, 0.02, 0.0), Color(0.05, 0.025, 0.02, 0.94))
	low.anchor_top = 0.56
	add_child(low)

	_box = MarginContainer.new()
	_box.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	for side: Array in [["left", 90], ["right", 70], ["bottom", 46]]:
		_box.add_theme_constant_override("margin_" + side[0], side[1])
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_box)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 34)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.add_child(row)
	var face := AdvisorCard.portrait(150)
	face.size_flags_vertical = Control.SIZE_SHRINK_END
	row.add_child(face)
	var text := VBoxContainer.new()
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	text.custom_minimum_size.y = 172
	text.add_theme_constant_override("separation", 6)
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(text)
	var name := HudArt.title(Label.new(), 25, HudArt.GOLD)
	name.text = AdvisorCard.SPEAKER
	text.add_child(name)
	var room := MarginContainer.new()
	room.mouse_filter = Control.MOUSE_FILTER_IGNORE
	room.resized.connect(_break_well)
	text.add_child(room)
	_words = AdvisorCard.rich(WORDS)
	_words.add_theme_color_override("default_color", HudArt.CREAM)
	_words.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
	_words.add_theme_constant_override("shadow_offset_y", 2)
	room.add_child(_words)
	var side_box := VBoxContainer.new()
	side_box.size_flags_vertical = Control.SIZE_SHRINK_END
	side_box.add_theme_constant_override("separation", 12)
	side_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(side_box)
	_dots = Control.new()
	_dots.custom_minimum_size = Vector2(0, 14)
	_dots.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dots.draw.connect(_draw_dots)
	side_box.add_child(_dots)
	_on = HudTheme.primary(Button.new(), 22)
	_on.custom_minimum_size = Vector2(250, 60)
	_on.focus_mode = Control.FOCUS_NONE
	_on.tooltip_text = "Click, Space or Enter"
	_on.pressed.connect(turn)
	side_box.add_child(_on)
	var skip := Button.new()
	skip.text = "Skip  [Esc]"
	skip.focus_mode = Control.FOCUS_NONE
	skip.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	skip.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	skip.offset_right = -28
	skip.offset_left = -28
	skip.offset_top = 24
	skip.pressed.connect(leave)
	add_child(skip)
	var music := get_node_or_null("/root/Music") as MusicPlayer
	if music != null:
		music.story()
	turn()


func turn() -> void:
	## The next page; the first press only finishes the line that is still being written.
	if _left:
		return
	if _writing != null and _writing.is_running():
		_writing.kill()
		_words.visible_ratio = 1.0
		return
	if page + 1 >= _panels.size():
		leave()
		return
	page += 1
	var p: Dictionary = _panels[page]
	_look(p)
	_said = String(p["lost"] if not held and p.has("lost") else p["say"])
	_words.text = AdvisorCard.lit(_said, HudArt.GOLD.lightened(0.15))
	_break_well()
	_on.text = _go_text if page == _panels.size() - 1 else "Go on"
	_dots.queue_redraw()
	_embers.emitting = p.get("embers", false) and not Motion.still()
	if Motion.still():
		return
	_words.visible_ratio = 0.0
	_writing = create_tween()
	_writing.tween_property(_words, "visible_ratio", 1.0, 0.016 * _words.get_total_character_count()).set_delay(0.9 if page == 0 else 0.45)


func _break_well() -> void:
	## The words as narrow as they can be without taking another line: no word stands alone on the last one.
	var room := _words.get_parent() as MarginContainer
	var wide := room.size.x
	if wide < 100.0 or _said == "":
		return
	var lines := TextParagraph.new()
	var parts := _said.split("**")
	for i in parts.size():
		lines.add_string(parts[i], HudArt.font(i % 2 == 1), WORDS)
	lines.width = wide
	var n := lines.get_line_count()
	while lines.width > 200.0 and lines.get_line_count() == n:
		wide = lines.width
		lines.width -= 16.0
	room.add_theme_constant_override("margin_right", int(room.size.x - wide))


func _look(p: Dictionary) -> void:
	var to := _view(p["to"])
	var moved := page > 0 and String(p["picture"]) == _shown
	if not moved:
		var old := _picture
		_picture = StoryPicture.new(load("res://assets/ui/story/%s.jpg" % p["picture"]), _view(p.get("from", p["to"])))
		_shown = p["picture"]
		add_child(_picture)
		move_child(_picture, _embers.get_index())
		if old != null:
			Motion.rise(_picture, 0.0, Vector2.ZERO, 0.9)
			get_tree().create_timer(1.0).timeout.connect(old.queue_free)
	if _move != null:
		_move.kill()
	if Motion.still():
		_picture.view = to
		return
	_move = create_tween()
	_move.tween_property(_picture, "view", to, 5.0 if moved else DRIFT).set_trans(Tween.TRANS_SINE) \
		.set_ease(Tween.EASE_IN_OUT if moved else Tween.EASE_OUT)


static func _view(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])


func leave() -> void:
	## On to what comes after this part of the tale.
	if _left:
		return
	_left = true
	if chapter == "flight":
		BattleScene.encounter = FORD.duplicate()
		BattleScene.outcome = {}
		Flow.go(self, BATTLE, "The Ford")
	elif chapter == "age_end":
		# Back to the village that won it.
		CityScene.open_save = CitySave.AUTO
		Flow.go(self, VILLAGE, "The Village")
	else:
		CityScene.open_save = ""
		Flow.go(self, VILLAGE, "A new shore")


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		leave()
	elif event.is_action_pressed("ui_accept"):
		turn()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		turn()
	else:
		return
	get_viewport().set_input_as_handled()


func _draw_dots() -> void:
	var n := _panels.size()
	for i in n:
		var c := Vector2(_dots.size.x * 0.5 + (i - (n - 1) * 0.5) * 20.0, 7)
		if i == page:
			_dots.draw_circle(c, 5.5, HudArt.GOLD, true, -1.0, true)
		else:
			_dots.draw_circle(c, 4.0, Color(HudArt.CREAM_SOFT, 0.75 if i < page else 0.4), i < page, -1.0 if i < page else 1.5, true)


func _sparks() -> CPUParticles2D:
	## Embers that drift up over the burning huts.
	var p := CPUParticles2D.new()
	p.emitting = false
	p.amount = 46
	p.lifetime = 7.0
	p.preprocess = 4.0
	p.position = Vector2(700, 760)
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(620, 120)
	p.direction = Vector2(0.35, -1)
	p.spread = 22.0
	p.gravity = Vector2(6, -14)
	p.initial_velocity_min = 25.0
	p.initial_velocity_max = 85.0
	p.scale_amount_min = 0.05
	p.scale_amount_max = 0.16
	p.color = Color(1.0, 0.58, 0.2)
	var fade := Gradient.new()
	fade.set_color(0, Color(1.0, 0.75, 0.35, 0.0))
	fade.set_color(1, Color(0.9, 0.25, 0.05, 0.0))
	fade.add_point(0.15, Color(1.0, 0.72, 0.32, 0.95))
	fade.add_point(0.7, Color(1.0, 0.42, 0.12, 0.7))
	p.color_ramp = fade
	var dot := GradientTexture2D.new()
	var soft := Gradient.new()
	soft.set_color(0, Color.WHITE)
	soft.set_color(1, Color(1, 1, 1, 0))
	soft.add_point(0.35, Color(1, 1, 1, 0.9))
	dot.gradient = soft
	dot.fill = GradientTexture2D.FILL_RADIAL
	dot.fill_from = Vector2(0.5, 0.5)
	dot.fill_to = Vector2(1.0, 0.5)
	p.texture = dot
	return p
