class_name CityGround
extends Node3D
## The land of the village: ground, water, trees and the dirt roads, drawn from a CityMap.

const CELL := CityMap.CELL
const BEYOND := CityMap.BEYOND
const MIST := Color(0.66, 0.72, 0.74)
const DIRT := Color(0.5, 0.39, 0.26)

var map: CityMap
var _roads: MeshInstance3D
var _pines: Array[MultiMeshInstance3D] = []
var _leafy: Array[MultiMeshInstance3D] = []
var _laid := ""
var _stones: MultiMeshInstance3D
var _stone_at := PackedVector2Array()


func build(m: CityMap) -> void:
	map = m
	_build_land()
	var water := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(2400, 2400)
	water.mesh = plane
	var wm := StandardMaterial3D.new()
	wm.albedo_color = Color(0.15, 0.36, 0.46, 0.82)
	wm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wm.roughness = 0.12
	water.material_override = wm
	water.position.y = CityMap.WATER_LEVEL
	add_child(water)
	_build_trees()
	_roads = MeshInstance3D.new()
	_roads.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var rm := StandardMaterial3D.new()
	rm.vertex_color_use_as_albedo = true
	rm.vertex_color_is_srgb = true
	rm.roughness = 1.0
	rm.cull_mode = BaseMaterial3D.CULL_DISABLED
	_roads.material_override = rm
	add_child(_roads)
	_build_stones()


func _build_land() -> void:
	var h0 := -map.half() - BEYOND
	var n := int((map.size + BEYOND * 2.0) / CELL) + 1
	# Every row is worked out by itself, on all the processor's cores.
	var rows: Array = []
	rows.resize(n)
	var task := WorkerThreadPool.add_group_task(func(iz: int) -> void: rows[iz] = _row(h0, n, iz), n, -1, true)
	WorkerThreadPool.wait_for_group_task_completion(task)
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	for r: Array in rows:
		verts.append_array(r[0])
		normals.append_array(r[1])
		colors.append_array(r[2])
	var index := PackedInt32Array()
	for iz in n - 1:
		for ix in n - 1:
			var i := iz * n + ix
			# Clockwise seen from above.
			index.append_array([i, i + 1, i + n, i + 1, i + n + 1, i + n])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = index
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = 0.95
	var mi := MeshInstance3D.new()
	mi.name = "Land"
	mi.mesh = mesh
	mi.material_override = mat
	add_child(mi)


func _row(h0: float, n: int, iz: int) -> Array:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var z := h0 + iz * CELL
	for ix in n:
		var p := Vector2(h0 + ix * CELL, z)
		var gx := map.height(p + Vector2(1, 0)) - map.height(p - Vector2(1, 0))
		var gz := map.height(p + Vector2(0, 1)) - map.height(p - Vector2(0, 1))
		verts.append(Vector3(p.x, map.height(p), p.y))
		normals.append(Vector3(-gx, 2.0, -gz).normalized())
		colors.append(_color(p, Vector2(gx, gz).length() * 0.5))
	return [verts, normals, colors]


func _color(p: Vector2, steep: float) -> Color:
	var d := map.to_water(p)
	var patch := map.patch(p)
	var c := Color(0.33, 0.49, 0.21).lerp(Color(0.46, 0.56, 0.26), patch)
	for f: Dictionary in map.forests:
		var k := p.distance_to(Vector2(float(f["x"]), float(f["z"]))) / float(f["r"])
		c = c.lerp(Color(0.24, 0.34, 0.16), 1.0 - smoothstep(0.75, 1.1, k))
	c = c.lerp(Color(0.5, 0.42, 0.3), smoothstep(0.3, 0.55, steep) * 0.8)
	c = c.lerp(Color(0.84, 0.75, 0.54).lerp(Color(0.76, 0.66, 0.46), patch), map.sand(p))
	if d < 0.0:
		c = Color(0.7, 0.64, 0.46).lerp(Color(0.18, 0.3, 0.33), smoothstep(0.0, 14.0, -d))
	var past := maxf(absf(p.x), absf(p.y)) - map.half()
	return c.lerp(MIST, smoothstep(-6.0, 60.0, past))


func height(p: Vector2) -> float:
	return map.height(p)


# --- Trees --------------------------------------------------------------------

func _build_trees() -> void:
	var trunk := TroopModels._cyl(0.16, 0.26, 2.2, 5)
	_pines = [_many(trunk, Color(0.35, 0.25, 0.15)), _many(TroopModels._cyl(0.0, 1.9, 3.4, 7), Color(0.15, 0.32, 0.17)), _many(TroopModels._cyl(0.0, 1.4, 2.8, 7), Color(0.18, 0.37, 0.19))]
	_leafy = [_many(trunk, Color(0.38, 0.27, 0.16)), _many(TroopModels._ball(1.9, 3.2, 8), Color(0.31, 0.46, 0.18)), _many(TroopModels._ball(1.2, 2.1, 7), Color(0.4, 0.53, 0.22))]
	refresh_trees()


func _build_stones() -> void:
	## Grey stones scattered in the grass and on the shore, only to look at.
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	_stones = _many(TroopModels._ball(0.55, 0.7, 6), Color(0.47, 0.46, 0.43))
	while _stone_at.size() < 110:
		var p := Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * map.half()
		if map.to_water(p) > -1.5:
			_stone_at.append(p)


func _put_stones(sim: CitySim) -> void:
	var free: Array = []
	for i in _stone_at.size():
		var near := sim.roads.nearest(_stone_at[i])
		if (near.is_empty() or near["d"] > 2.6) and not sim.buildings.any(func(b: CityBuilding) -> bool: return b.at.distance_to(_stone_at[i]) < b.size().length() * 0.5 + 1.0):
			free.append(i)
	_stones.multimesh.instance_count = free.size()
	for k in free.size():
		var i: int = free[k]
		var big := 0.4 + 1.1 * fposmod(i * 0.618, 1.0)
		_stones.multimesh.set_instance_transform(k, Transform3D(Basis(Vector3.UP, i).scaled(Vector3(big, big * 0.8, big * 1.2)), Vector3(_stone_at[i].x, map.height(_stone_at[i]), _stone_at[i].y)))


func _many(mesh: Mesh, color: Color) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = CityModels.mat(color)
	add_child(mi)
	return mi


func refresh_trees() -> void:
	## Every standing tree; called when some were felled or grew back.
	var spots: Array = [[], []]
	for i in map.trees.size():
		if map.tree_back[i] == 0.0:
			(spots[map.tree_kinds[i]] as Array).append(i)
	_put(_pines, spots[0], [1.0, 3.3, 5.2], [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO])
	_put(_leafy, spots[1], [1.0, 3.4, 4.6], [Vector3.ZERO, Vector3.ZERO, Vector3(0.7, 0, 0.4)])


func _put(parts: Array[MultiMeshInstance3D], trees: Array, lifts: Array, shifts: Array) -> void:
	for k in parts.size():
		var mm := parts[k].multimesh
		mm.instance_count = trees.size()
		for j in trees.size():
			var i: int = trees[j]
			var p := map.trees[i]
			var big := 0.8 + 0.5 * fposmod(sin(i * 12.9898) * 43758.5, 1.0)
			var b := Basis(Vector3.UP, i * 2.4).scaled(Vector3.ONE * big)
			mm.set_instance_transform(j, Transform3D(b, Vector3(p.x, map.height(p) - 0.1, p.y) + b * (shifts[k] as Vector3) + Vector3(0, float(lifts[k]) * big, 0)))


# --- Roads --------------------------------------------------------------------

func refresh_roads(sim: CitySim) -> void:
	## Redrawn when a road or a building came or went; the stones make way too.
	var roads := sim.roads
	var width := float(sim.rules["road_width"])
	var now := str(roads.points, roads.links, sim.buildings.size())
	if now == _laid:
		return
	_laid = now
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for l in roads.links:
		strip(st, map, roads.points[l.x], roads.points[l.y], width, DIRT)
	for i in roads.points.size():
		disc(st, map, roads.points[i], width * 0.5, DIRT)
	_roads.mesh = st.commit() if not roads.links.is_empty() else null
	_put_stones(sim)


static func strip(st: SurfaceTool, m: CityMap, a: Vector2, b: Vector2, width: float, color: Color, lift := 0.09) -> void:
	## A ribbon along the ground, darker in the two ruts.
	var n := maxi(1, int(a.distance_to(b) / 1.5))
	var side := (b - a).normalized().orthogonal()
	var across := [-0.5, -0.32, -0.12, 0.12, 0.32, 0.5]
	var shade := [0.9, 1.0, 0.82, 0.82, 1.0, 0.9]
	for i in n:
		var p := a.lerp(b, float(i) / n)
		var q := a.lerp(b, float(i + 1) / n)
		for k in 5:
			var s0: Vector2 = side * (width * float(across[k]))
			var s1: Vector2 = side * (width * float(across[k + 1]))
			for v: Array in [[p + s0, k], [p + s1, k + 1], [q + s0, k], [p + s1, k + 1], [q + s1, k + 1], [q + s0, k]]:
				_vertex(st, m, v[0], Color(color * float(shade[v[1]]), color.a), lift)


static func disc(st: SurfaceTool, m: CityMap, c: Vector2, r: float, color: Color, lift := 0.08) -> void:
	for k in 12:
		for p: Vector2 in [c, c + Vector2.from_angle(k * TAU / 12.0) * r, c + Vector2.from_angle((k + 1) * TAU / 12.0) * r]:
			_vertex(st, m, p, color, lift)


static func _vertex(st: SurfaceTool, m: CityMap, p: Vector2, color: Color, lift: float) -> void:
	st.set_color(color)
	st.set_normal(Vector3.UP)
	st.add_vertex(Vector3(p.x, m.height(p) + lift, p.y))
