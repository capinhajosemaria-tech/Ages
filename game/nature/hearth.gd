class_name Hearth
extends OmniLight3D
## The light of a fire, a torch or a lit doorway: it flickers, and grows as the day fades. Also makes
## the smoke and the sparks of a fire.

const FIRE := Color(1.0, 0.56, 0.22)
const WINDOW := Color(1.0, 0.66, 0.34)

## Its strength in the dark, and how much of it shows by day.
var power := 1.0
var by_day := 0.25
var unrest := 0.16
var _seed := 0.0
var _kind := ""
var _lit := true

static var _smoke_mat: StandardMaterial3D
static var _tongue: ShaderMaterial
static var _soft: GradientTexture2D
static var _spots: Dictionary = {}
## 0 by day .. 1 in the dark (set by DayCycle).
static var lamp := 0.0


## No shadows: they would draw everything round each fire six times over (measured: four times the triangles).
static func make(kind: String, at: Vector3, big := 1.0) -> Hearth:
	## kind: "fire", "torch" or "window".
	var h := Hearth.new()
	h.position = at
	h._kind = kind
	h._seed = at.x * 3.7 + at.z * 5.1
	h.light_color = WINDOW if kind == "window" else FIRE
	h.light_specular = 0.3
	h.light_size = 0.12
	h.omni_attenuation = 1.25
	h.distance_fade_enabled = true
	h.distance_fade_length = 40.0
	match kind:
		"fire":
			h.power = 3.6 * big
			h.omni_range = 11.0
		"torch":
			h.power = 2.6 * big
			h.omni_range = 8.0
		"window":
			h.power = 1.7 * big
			h.omni_range = 5.5
			h.by_day = 0.0
			h.unrest = 0.06
	return h


func _ready() -> void:
	Graphics.follow(self)


func apply_quality() -> void:
	distance_fade_begin = float(Graphics.of("light_far"))
	_lit = _kind != "window" or Graphics.of("window_lights")


func _process(_delta: float) -> void:
	var t := Time.get_ticks_msec() * 0.001 + _seed
	var flick := 1.0 + unrest * (sin(t * 7.3) * 0.5 + sin(t * 12.7 + 1.3) * 0.3 + sin(t * 23.1) * 0.2)
	light_energy = power * lerpf(by_day, 1.0, lamp) * flick
	visible = _lit and light_energy > 0.03


static func light_up(parent: Node3D, model: String, place := Transform3D.IDENTITY) -> void:
	## Puts the lights, smoke and sparks of a model (data/common/spots.json) standing at place on a node.
	if _spots.is_empty():
		_spots = GameData.read_json("res://data/common/spots.json")
	for s: Array in _spots.get(model, []):
		var at := place * Vector3(s[1], s[2], s[3])
		if s[0] == "smoke":
			parent.add_child(smoke(at, s[4]))
		else:
			parent.add_child(make(s[0], at, s[4]))
			if s[0] == "fire":
				parent.add_child(sparks(at))


static func soft_dot() -> GradientTexture2D:
	if _soft == null:
		_soft = GradientTexture2D.new()
		_soft.fill = GradientTexture2D.FILL_RADIAL
		_soft.fill_from = Vector2(0.5, 0.5)
		_soft.fill_to = Vector2(0.5, 0.0)
		_soft.gradient = Gradient.new()
		_soft.gradient.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0)])
	return _soft


static func smoke_material() -> StandardMaterial3D:
	## One for all smoke, so the hour can colour it (DayCycle).
	if _smoke_mat == null:
		_smoke_mat = _puff_material()
	return _smoke_mat


static func _puff_material() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = soft_dot()
	return m


static func smoke(at: Vector3, big := 1.0) -> CPUParticles3D:
	var s := _particles(at, 18, 7.0)
	s.direction = Vector3(0.35, 1, 0.1)
	s.spread = 7.0
	s.gravity = Vector3(0.14, 0.05, 0.03)
	s.initial_velocity_min = 0.6
	s.initial_velocity_max = 0.95
	s.angle_max = 180.0
	var grow := Curve.new()
	grow.max_value = 4.0
	grow.add_point(Vector2(0, 0.45))
	grow.add_point(Vector2(1, 3.2))
	s.scale_amount_curve = grow
	var fade := Gradient.new()
	fade.colors = PackedColorArray([Color(0.85, 0.85, 0.87, 0.0), Color(0.85, 0.85, 0.87, 0.34), Color(0.9, 0.9, 0.92, 0.14), Color(0.95, 0.95, 0.95, 0.0)])
	fade.offsets = PackedFloat32Array([0.0, 0.12, 0.6, 1.0])
	s.color_ramp = fade
	var puff := QuadMesh.new()
	puff.size = Vector2(0.75, 0.75) * big
	puff.material = smoke_material()
	s.mesh = puff
	return s


static func sparks(at: Vector3) -> CPUParticles3D:
	var s := _particles(at, 9, 1.7)
	s.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	s.emission_sphere_radius = 0.16
	s.direction = Vector3(0.1, 1, 0)
	s.spread = 18.0
	s.gravity = Vector3(0.25, 0.35, 0.1)
	s.initial_velocity_min = 0.7
	s.initial_velocity_max = 1.5
	var fade := Gradient.new()
	fade.colors = PackedColorArray([Color(4.0, 2.2, 0.7, 1.0), Color(3.0, 1.0, 0.25, 1.0), Color(1.0, 0.2, 0.05, 0.0)])
	fade.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	s.color_ramp = fade
	var dot := QuadMesh.new()
	dot.size = Vector2(0.05, 0.05)
	dot.material = _puff_material()
	s.mesh = dot
	return s


static func flames(at: Vector3, room: Vector3, amount: int) -> CPUParticles3D:
	## Tongues of fire that rise from a whole roof.
	var s := _particles(at, amount, 0.9)
	s.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	s.emission_box_extents = room
	s.direction = Vector3(0.12, 1, 0.05)
	s.spread = 12.0
	s.gravity = Vector3(0.5, 2.2, 0.1)
	s.initial_velocity_min = 0.9
	s.initial_velocity_max = 2.0
	var shape := Curve.new()
	shape.add_point(Vector2(0, 0.45))
	shape.add_point(Vector2(0.25, 1.0))
	shape.add_point(Vector2(1, 0.12))
	s.scale_amount_curve = shape
	# Each tongue is its own: the shader draws and moves its edge by this number.
	s.anim_offset_min = 0.0
	s.anim_offset_max = 1.0
	var fade := Gradient.new()
	fade.colors = PackedColorArray([Color(1, 1, 1, 0.0), Color(1, 1, 1, 1.0), Color(1, 1, 1, 0.9), Color(1, 1, 1, 0.0)])
	fade.offsets = PackedFloat32Array([0.0, 0.12, 0.6, 1.0])
	s.color_ramp = fade
	var tongue := QuadMesh.new()
	tongue.size = Vector2(1.5, 2.5)
	if _tongue == null:
		_tongue = ShaderMaterial.new()
		_tongue.shader = preload("res://nature/tongue.gdshader")
	tongue.material = _tongue
	s.mesh = tongue
	return s


static func _particles(at: Vector3, amount: int, life: float) -> CPUParticles3D:
	var s := CPUParticles3D.new()
	s.position = at
	s.amount = amount
	s.lifetime = life
	s.preprocess = life
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	s.add_to_group(Graphics.SMOKE)
	s.visibility_range_end = float(Graphics.of("smoke_far"))
	return s
