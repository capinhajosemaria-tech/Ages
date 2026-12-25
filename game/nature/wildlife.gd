class_name Wildlife
extends Node3D
## Small life that is only to look at: flocks of birds and butterflies by day, fireflies by night. All
## of it moves on the graphics card (bird.gdshader, mote.gdshader): three things to draw, whatever their number.

var _birds: MultiMeshInstance3D
var _butterflies: MultiMeshInstance3D
var _fireflies: MultiMeshInstance3D


func setup(half: float, height: Callable, seed_: int = 5) -> void:
	## half: how far the land reaches from the middle; height(Vector2) -> metres.
	name = "Wildlife"
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var flying: Array[Transform3D] = []
	for flock in 3:
		var c := Vector3(rng.randf_range(-0.5, 0.5) * half, rng.randf_range(24.0, 34.0), rng.randf_range(-0.5, 0.5) * half)
		for i in 7:
			flying.append(Transform3D(Basis.from_scale(Vector3.ONE * rng.randf_range(0.8, 1.1)), c + Vector3(rng.randf_range(-7, 7), rng.randf_range(-2, 2), rng.randf_range(-7, 7))))
	_birds = _many(_wings(0.62, 0.34, Color(0.16, 0.15, 0.17), Color(0.75, 0.74, 0.72)), flying, preload("res://nature/bird.gdshader"))
	_birds.material_override.set_shader_parameter("round_", 34.0)
	var dots := QuadMesh.new()
	dots.size = Vector2(0.09, 0.09)
	_fireflies = _many(dots, _spots(rng, 420, half, height, 0.5, 2.2), preload("res://nature/mote.gdshader"))
	_butterflies = _many(_wings(0.13, 0.12, Color(1.0, 0.72, 0.2), Color(0.98, 0.95, 0.85)), _spots(rng, 130, half, height, 0.5, 1.3), preload("res://nature/bird.gdshader"))
	_butterflies.material_override.set_shader_parameter("round_", 1.6)
	_butterflies.material_override.set_shader_parameter("beat", 17.0)
	_butterflies.material_override.set_shader_parameter("pace", 0.55)
	_butterflies.visibility_range_end = 0.0


func _process(_delta: float) -> void:
	_birds.visible = Hearth.lamp < 0.6
	_butterflies.visible = Hearth.lamp < 0.3
	_fireflies.visible = Hearth.lamp > 0.55


func _spots(rng: RandomNumberGenerator, n: int, half: float, height: Callable, low: float, high: float) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	for i in n * 3:
		var p := Vector2(rng.randf_range(-half, half), rng.randf_range(-half, half))
		var h: float = height.call(p)
		if h > 0.45 and out.size() < n:
			out.append(Transform3D(Basis(), Vector3(p.x, h + rng.randf_range(low, high), p.y)))
	return out


func _many(mesh: Mesh, spots: Array[Transform3D], shader: Shader) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = spots.size()
	for i in spots.size():
		mm.set_instance_transform(i, spots[i])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	var m := ShaderMaterial.new()
	m.shader = shader
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# They fly out of the box their starting places make.
	mi.extra_cull_margin = 60.0
	add_child(mi)
	return mi


static func _wings(span: float, long: float, dark: Color, light: Color) -> ArrayMesh:
	## A body and two wings, flying to -z. UV.x: how far out on the wing.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var put := func(x: float, z: float, out: float, c: Color) -> void:
		st.set_uv(Vector2(out, 0))
		st.set_color(c)
		st.set_normal(Vector3.UP)
		st.add_vertex(Vector3(x * span, 0, z * long))
	for g: float in [-1.0, 1.0]:
		for v: Array in [[0.0, -0.35, 0.0, dark], [0.5, -0.5, 0.5, dark], [0.0, 0.3, 0.0, light], [0.5, -0.5, 0.5, dark], [0.55, 0.15, 0.55, light], [0.0, 0.3, 0.0, light], [0.5, -0.5, 0.5, dark], [1.0, 0.0, 1.0, dark], [0.55, 0.15, 0.55, light]]:
			put.call(v[0] * g, v[1], v[2], v[3])
	for v: Array in [[0.0, -0.8], [0.1, -0.2], [-0.1, -0.2], [-0.1, -0.2], [0.1, -0.2], [0.0, 0.7], [0.0, 0.4], [0.14, 0.95], [-0.14, 0.95]]:
		put.call(v[0], v[1], 0.0, dark)
	return st.commit()
