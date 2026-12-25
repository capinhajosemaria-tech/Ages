class_name LoadingScreen
extends CanvasLayer
## Shown while a battle is being made ready (zé, 0.1.28): one of the painted scenes in a stone frame in
## the middle of the screen, never the same twice in a row, with what is loading, how far along it is,
## and a tip. Behind it the same painting, large, dark and out of focus (0.2.4.2).

const ART := ["island", "landing", "camp", "first_raid", "village", "bronze", "hill_fort", "hill_battle"]
const TIPS := [
	"A line on Hold beats a charge. Let them come to you.",
	"Blows from the side and from behind can't be blocked.",
	"Missile troops on a hill hit harder. Keep spears in front of them.",
	"A Shield Wall lasts 8 seconds. Raise it when the arrows are in the air.",
	"Narrow ground helps the smaller army: a ford, a bridge, a gap between cliffs.",
	"Press J to join the groups you picked into one.",
	"Space pauses the battle. You can still give orders.",
	"Surrounded men fight much worse. So do the enemy's.",
]
static var _last_art := -1
static var _last_tip := -1

var _all: Control
var _art: TextureRect
var _what: Label
var _bar: Control
var _time := 0.0
var _shown := 0.0
var _goal := 0.0


func _init() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS


func open(title: String, painting := "") -> void:
	## painting: a file under assets/ui/ to show; else one of ART.
	_last_art = _other(_last_art, ART.size())
	var pic: Texture2D = load("res://assets/ui/%s.jpg" % (painting if painting != "" else "loading/" + ART[_last_art]))
	_all = Control.new()
	_all.set_anchors_preset(Control.PRESET_FULL_RECT)
	_all.theme = HudTheme.make()
	add_child(_all)
	var back := _picture(_blurred(pic))
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	back.modulate = Color(0.42, 0.36, 0.34)
	_all.add_child(back)
	var centre := CenterContainer.new()
	centre.set_anchors_preset(Control.PRESET_FULL_RECT)
	_all.add_child(centre)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 16)
	centre.add_child(box)
	var name := HudArt.title(Label.new(), 50, HudArt.CREAM)
	name.text = title
	name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(name)
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", HudArt.sheet(-8))
	box.add_child(frame)
	# The painting comes slowly closer while you wait.
	var window := Control.new()
	window.custom_minimum_size = Vector2(1008, 567)
	window.clip_contents = true
	frame.add_child(window)
	_art = _picture(pic)
	_art.size = window.custom_minimum_size
	_art.pivot_offset = _art.size * 0.5
	window.add_child(_art)
	_bar = Control.new()
	_bar.custom_minimum_size = Vector2(1008, 6)
	_bar.draw.connect(_draw_bar)
	box.add_child(_bar)
	_what = _line("", 20, HudArt.CREAM_SOFT)
	box.add_child(_what)
	_last_tip = _other(_last_tip, TIPS.size())
	var tip := _line(TIPS[_last_tip], 25, HudArt.CREAM)
	box.add_child(tip)
	var logo := _picture(load("res://assets/ui/strata_logo.png"))
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	logo.offset_left = -268
	logo.offset_top = -96
	logo.offset_right = -36
	logo.offset_bottom = -28
	logo.modulate.a = 0.85
	_all.add_child(logo)
	Motion.rise_all([name, frame, tip], 0.08, 0.0, Vector2(0, 16))


func close() -> void:
	## Everything is ready behind it: the bar fills up, then the screen clears.
	_shown = 1.0
	_bar.queue_redraw()
	# While it clears, the mouse already reaches what is behind it.
	_all.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	Motion.leave(_all, queue_free, false, 0.45)


func progress(part: float, what: String) -> void:
	## part: 0..1 of the work done; what: the step now running.
	_goal = part
	_what.text = what


func _process(delta: float) -> void:
	# The bar glides to its mark, so long steps don't look stuck.
	_shown = move_toward(_shown, _goal, delta * maxf(0.25, (_goal - _shown) * 4.0))
	if _bar != null:
		_bar.queue_redraw()
	if _art != null and not Motion.still():
		_time += delta
		_art.scale = Vector2.ONE * (1.0 + 0.05 * (1.0 - exp(-_time * 0.12)))


func _draw_bar() -> void:
	var w := _bar.size.x
	_bar.draw_rect(Rect2(0, 1, w, 4), Color(0.0, 0.0, 0.0, 0.5))
	_bar.draw_rect(Rect2(0, 1, w * _shown, 4), HudArt.GOLD)
	for i in 3:
		_bar.draw_circle(Vector2(w * _shown, 3), 5.0 + i * 4.0, Color(1.0, 0.8, 0.45, 0.6 / (1 + i * 2)), true, -1.0, true)


static func _picture(t: Texture2D) -> TextureRect:
	var r := TextureRect.new()
	r.texture = t
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


static func _blurred(t: Texture2D) -> Texture2D:
	## Shrunk to a few dozen pixels and drawn large: out of focus, for next to nothing.
	var img := t.get_image()
	if img == null or img.is_empty():
		return t
	if img.is_compressed():
		img.decompress()
	img.clear_mipmaps()
	img.resize(48, 27, Image.INTERPOLATE_LANCZOS)
	img.resize(384, 216, Image.INTERPOLATE_CUBIC)
	return ImageTexture.create_from_image(img)


static func _other(last: int, n: int) -> int:
	var i := randi() % n
	return i if i != last else (i + 1) % n


static func _line(text: String, size: int, col: Color) -> Label:
	var l := HudArt.ink(Label.new(), size, col)
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l
