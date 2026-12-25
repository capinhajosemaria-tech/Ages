class_name Missiles
extends Node3D
## Stones and arrows in the air, drawn in three strokes however many they are: one MultiMesh for the
## stones, one for arrows and javelins, one for the pale streaks behind them.

## How high they rise, as a part of the distance.
const ARC := 0.12
const STONE := Color(0.85, 0.82, 0.74)
const SHAFT := Color(0.95, 0.82, 0.55)

## In the air: {"from", "to", "flight", "t", "stone", "spin"}
var flying: Array[Dictionary] = []
var _stones: MultiMesh
var _arrows: MultiMesh
var _streaks: MultiMesh


func _init() -> void:
	# Easy to follow (0.1.26, zé, Bad North): bigger than life and light, with a streak behind.
	_stones = _many(_stone_mesh(), _paint(0.35), true)
	_arrows = _many(_arrow_mesh(), _paint(0.45), true)
	var pale := _paint(0.6)
	pale.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pale.cull_mode = BaseMaterial3D.CULL_DISABLED
	_streaks = _many(_streak_mesh(), pale, false)


func shoot(e: Dictionary) -> void:
	## A "shot" event.
	flying.append({"from": e["from"], "to": e["to"], "flight": maxf(float(e["flight"]), 0.05), "t": 0.0,
		"stone": e["unit"] == "slinger", "spin": randf_range(8.0, 16.0)})


func fly(dt: float) -> Array[Dictionary]:
	## Moves and draws them; gives those that came down.
	var landed: Array[Dictionary] = []
	var keep: Array[Dictionary] = []
	for p in flying:
		p["t"] = float(p["t"]) + dt
		(landed if float(p["t"]) >= float(p["flight"]) else keep).append(p)
	flying = keep
	var room := ceili(flying.size() / 32.0) * 32
	for mm: MultiMesh in [_stones, _arrows, _streaks]:
		if mm.instance_count < room:
			mm.instance_count = room
	var stones := 0
	var arrows := 0
	var n := 0
	for p in flying:
		var a: Vector3 = p["from"]
		var b: Vector3 = p["to"]
		var k := float(p["t"]) / float(p["flight"])
		var way := b - a
		var rise := a.distance_to(b) * ARC * 4.0
		var at := a + way * k + Vector3(0, rise * k * (1.0 - k), 0)
		var ahead := way + Vector3(0, rise * (1.0 - 2.0 * k), 0)
		var basis_ := Basis.IDENTITY
		if ahead.length_squared() > 0.0001 and absf(ahead.normalized().y) < 0.999:
			basis_ = Basis.looking_at(ahead)
		# The streak grows out of the hand instead of starting behind the man.
		var tail := minf(1.0, float(p["t"]) / 0.12)
		_streaks.set_instance_transform(n, Transform3D(basis_.scaled_local(Vector3(1, 1, maxf(tail, 0.01))), at))
		n += 1
		if p["stone"]:
			_stones.set_instance_transform(stones, Transform3D(basis_ * Basis(Vector3.RIGHT, -float(p["t"]) * float(p["spin"])), at))
			stones += 1
		else:
			_arrows.set_instance_transform(arrows, Transform3D(basis_, at))
			arrows += 1
	_stones.visible_instance_count = stones
	_arrows.visible_instance_count = arrows
	_streaks.visible_instance_count = n
	return landed


func _many(mesh: Mesh, paint: Material, shadow: bool) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = paint
	mi.custom_aabb = AABB(Vector3(-200, -20, -200), Vector3(400, 100, 400))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mm


static func _paint(glow: float) -> StandardMaterial3D:
	## Lit, with a little light of its own so that it is seen against a dark wood.
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = 1.0
	m.emission_enabled = true
	m.emission = Color(1.0, 0.93, 0.8)
	m.emission_energy_multiplier = glow * 0.35
	return m


static func _stone_mesh() -> Mesh:
	## An uneven pebble.
	var sm := SphereMesh.new()
	sm.radius = 0.12
	sm.height = 0.2
	sm.radial_segments = 6
	sm.rings = 3
	var st := SurfaceTool.new()
	var arrays := sm.get_mesh_arrays()
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in arrays[Mesh.ARRAY_INDEX]:
		var v := points[i]
		st.set_smooth_group(-1)
		st.set_color(STONE)
		st.add_vertex(v * (1.0 + 0.18 * sin(v.x * 40.0 + v.y * 25.0)))
	st.generate_normals()
	return st.commit()


static func _arrow_mesh() -> Mesh:
	## Points to -z, 1 m long: shaft, stone head and feathers.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_spike(st, 0.028, 0.028, -0.5, 0.5, SHAFT, SHAFT)
	_spike(st, 0.0, 0.075, -0.68, -0.46, Color(0.8, 0.82, 0.84), Color(0.62, 0.64, 0.68))
	for turn in 2:
		var side := Vector3(0.12, 0, 0) if turn == 0 else Vector3(0, 0.12, 0)
		var q := [Vector3(0, 0, 0.26), side + Vector3(0, 0, 0.38), side + Vector3(0, 0, 0.54), Vector3(0, 0, 0.46), -side + Vector3(0, 0, 0.54), -side + Vector3(0, 0, 0.38)]
		for tri: Array in [[0, 1, 2], [0, 2, 3], [0, 3, 4], [0, 4, 5]]:
			for order: Array in [tri, [tri[0], tri[2], tri[1]]]:
				for i: int in order:
					st.set_smooth_group(-1)
					st.set_color(Color(0.97, 0.96, 0.92))
					st.add_vertex(q[i])
	st.generate_normals()
	return st.commit()


static func _streak_mesh() -> Mesh:
	## Thins out behind the missile and fades away.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_spike(st, 0.045, 0.004, 0.1, 2.1, Color(1, 1, 0.94, 0.5), Color(1, 1, 0.94, 0.0))
	st.generate_normals()
	return st.commit()


static func _spike(st: SurfaceTool, front: float, back: float, z0: float, z1: float, c0: Color, c1: Color) -> void:
	## A square rod along z, as thick as front at z0 and as back at z1.
	for i in 4:
		var a := Vector2.from_angle(i * PI * 0.5)
		var b := Vector2.from_angle((i + 1) * PI * 0.5)
		var p := [Vector3(a.x * front, a.y * front, z0), Vector3(b.x * front, b.y * front, z0), Vector3(b.x * back, b.y * back, z1), Vector3(a.x * back, a.y * back, z1)]
		for j: int in [0, 1, 2, 0, 2, 3]:
			st.set_smooth_group(-1)
			st.set_color(c0 if j < 2 else c1)
			st.add_vertex(p[j])
