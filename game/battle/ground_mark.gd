class_name GroundMark
extends Node3D
## A place to go to, lit on the ground while the advisor speaks of it: a gold ring that follows the lie of
## the land, a faint column of light over it and an arrow that points down at it.

const SIDES := 56
const RINGS := 7
const TALL := 4.5
const LIFT := 0.2
## Drawn after the water, the smoke and the mist over the unknown land, so it shows through them.
const OVER := 20

var at := Vector2.ZERO
## Height of the land in the middle of it.
var ground := 0.0
var _arrow: MeshInstance3D
var _mat: ShaderMaterial
var _time := 0.0
var _seen := 0.0
var _over := 0.0


static func make(place: Vector2, radius: float, height: Callable) -> GroundMark:
	## height: Vector2 -> metres, the ground there.
	var m := GroundMark.new()
	m.at = place
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var cols := PackedColorArray()
	var index := PackedInt32Array()
	for part in 2:
		var first := verts.size()
		var steps := RINGS if part == 0 else 2
		for i in SIDES + 1:
			var way := Vector2.from_angle(TAU * i / SIDES)
			for j in steps + 1:
				var k := float(j) / steps
				var p := place + way * radius * (k if part == 0 else 0.94)
				verts.append(Vector3(p.x, float(height.call(p)) + LIFT + (k * TALL if part == 1 else 0.0), p.y))
				uvs.append(Vector2(float(i) / SIDES, k))
				cols.append(Color(float(part), 0, 0))
		for i in SIDES:
			for j in steps:
				var a := first + i * (steps + 1) + j
				var b := a + steps + 1
				index.append_array([a, a + 1, b, b, a + 1, b + 1])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_COLOR] = cols
	arrays[Mesh.ARRAY_INDEX] = index
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	m._mat = ShaderMaterial.new()
	m._mat.shader = load("res://battle/ground_mark.gdshader")
	m._mat.set_shader_parameter("seen", 0.0)
	m._mat.render_priority = OVER
	var ring := MeshInstance3D.new()
	ring.mesh = mesh
	ring.material_override = m._mat
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.add_child(ring)
	m._arrow = MeshInstance3D.new()
	var cone := CylinderMesh.new()
	cone.top_radius = 0.62
	cone.bottom_radius = 0.0
	cone.height = 1.15
	cone.radial_segments = 4
	cone.rings = 0
	m._arrow.mesh = cone
	var gold := StandardMaterial3D.new()
	gold.albedo_color = Color(1.0, 0.7, 0.2)
	gold.emission_enabled = true
	gold.emission = Color(0.9, 0.5, 0.08)
	gold.emission_energy_multiplier = 0.6
	gold.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gold.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_ALWAYS
	gold.render_priority = OVER + 1
	m._arrow.material_override = gold
	m._arrow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.ground = float(height.call(place))
	m._over = m.ground + 3.4
	m._arrow.position = Vector3(place.x, m._over, place.y)
	m.add_child(m._arrow)
	return m


func _process(delta: float) -> void:
	_time += delta
	_seen = minf(1.0, _seen + delta * 2.5)
	_mat.set_shader_parameter("seen", _seen)
	if not Motion.still():
		_arrow.position.y = _over + 0.35 * sin(_time * 3.2)
		_arrow.rotation.y = _time * 1.1
