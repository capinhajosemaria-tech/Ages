class_name LoadingScreen
extends CanvasLayer
## Shown while a battle or the village is being made ready (zé, 0.1.28): one of the painted scenes in
## a stone frame in the middle of the screen, never the same twice in a row, with what is loading, how
## far along it is, and a tip.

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

var _panel: PanelContainer
var _what: Label
var _bar: ColorRect
var _fill: NinePatchRect
var _shown := 0.0
var _goal := 0.0


func _init() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS


func open(title: String) -> void:
	var shade := ColorRect.new()
	shade.color = Color(0.09, 0.05, 0.035)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var centre := CenterContainer.new()
	centre.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(centre)
	_panel = PanelContainer.new()
	_panel.theme = HudTheme.make()
	_panel.add_theme_stylebox_override("panel", HudArt.sheet(6))
	centre.add_child(_panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	_panel.add_child(box)
	var name := _line(title, 28, HudArt.INK_RED)
	box.add_child(name)
	_last_art = _other(_last_art, ART.size())
	var art := TextureRect.new()
	art.texture = load("res://assets/ui/loading/%s.jpg" % ART[_last_art])
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art.custom_minimum_size = Vector2(896, 504)
	box.add_child(art)
	_bar = ColorRect.new()
	_bar.color = Color(0.24, 0.15, 0.09, 0.9)
	_bar.custom_minimum_size = Vector2(896, 14)
	box.add_child(_bar)
	_fill = NinePatchRect.new()
	_fill.texture = HudArt.tex("hud2/fill_gold")
	_fill.patch_margin_left = 6
	_fill.patch_margin_right = 6
	_fill.position = Vector2(2, 2)
	_bar.add_child(_fill)
	_what = _line("", 17, HudArt.INK_SOFT)
	box.add_child(_what)
	_last_tip = _other(_last_tip, TIPS.size())
	box.add_child(_line(TIPS[_last_tip], 19, HudArt.INK))
	_process(0.0)


func progress(part: float, what: String) -> void:
	## part: 0..1 of the work done; what: the step now running.
	_goal = part
	_what.text = what


func _process(delta: float) -> void:
	# The bar glides to its mark, so long steps don't look stuck.
	_shown = move_toward(_shown, _goal, delta * maxf(0.25, (_goal - _shown) * 4.0))
	if _fill != null:
		_fill.size = Vector2(maxf(12.0, (_bar.custom_minimum_size.x - 4.0) * _shown), 10)


static func _other(last: int, n: int) -> int:
	var i := randi() % n
	return i if i != last else (i + 1) % n


static func _line(text: String, size: int, col: Color) -> Label:
	var l := HudArt.ink(Label.new(), size, col)
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l
