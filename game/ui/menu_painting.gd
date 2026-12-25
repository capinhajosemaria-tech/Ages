class_name MenuPainting
extends Control
## The title screen's painting, alive: sea, clouds and fire move in the shader, sparks rise from the
## camp fire, and the picture leans a little after the mouse. With menu animations off it stands still.

const PICTURE := Vector2(1920, 1080)
const FIRE := Vector2(0.4733, 0.795)

var _pic: TextureRect
var _mat: ShaderMaterial
var _look := Vector2.ZERO
var _zoom := 1.03
var _sparks: CPUParticles2D


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true


func _ready() -> void:
	_pic = TextureRect.new()
	_pic.texture = load("res://assets/ui/menu_bg.jpg")
	_pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_pic.stretch_mode = TextureRect.STRETCH_SCALE
	_pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_pic)
	resized.connect(_fit)
	if not Motion.still():
		_mat = ShaderMaterial.new()
		_mat.shader = load("res://ui/menu_painting.gdshader")
		_pic.material = _mat
		_sparks = _make_sparks()
		_pic.add_child(_sparks)
		# The picture settles into place as the game opens.
		_zoom = 1.09
		create_tween().tween_property(self, "_zoom", 1.03, 5.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_fit()


func _fit() -> void:
	## Covers the window whatever its shape, without stretching.
	var k := maxf(size.x / PICTURE.x, size.y / PICTURE.y)
	_pic.size = PICTURE * k
	_pic.position = (size - _pic.size) * 0.5


func _make_sparks() -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.amount = 26
	p.lifetime = 4.5
	p.preprocess = 4.0
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 7.0
	p.direction = Vector2(0.25, -1)
	p.spread = 22.0
	p.gravity = Vector2(5, -9)
	p.initial_velocity_min = 14.0
	p.initial_velocity_max = 38.0
	p.scale_amount_min = 1.2
	p.scale_amount_max = 3.0
	var g := Gradient.new()
	g.set_color(0, Color(1.0, 0.86, 0.45, 0.95))
	g.set_color(1, Color(0.9, 0.25, 0.08, 0.0))
	g.add_point(0.5, Color(1.0, 0.5, 0.15, 0.8))
	p.color_ramp = g
	return p


func _process(delta: float) -> void:
	if _mat == null:
		return
	var view := get_viewport_rect().size
	var mouse := (get_viewport().get_mouse_position() / view * 2.0 - Vector2.ONE).clamp(-Vector2.ONE, Vector2.ONE)
	_look = _look.lerp(mouse, 1.0 - exp(-delta * 2.0))
	_mat.set_shader_parameter("look", _look)
	_mat.set_shader_parameter("zoom", _zoom)
	# The sparks stay on the fire while the picture leans and zooms.
	_sparks.position = ((FIRE - _look * Vector2(0.008, 0.006) - Vector2(0.5, 0.5)) * _zoom + Vector2(0.5, 0.5)) * _pic.size
