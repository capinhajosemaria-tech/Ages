class_name BattleScenery
extends Node3D
## The ground of a battle map and what stands on it, drawn from a BattleTerrain in the painted look of
## the village. The slow part (prepare) is plain arithmetic and may run in a thread while a loading
## screen shows; build makes the nodes. Plants are in BattleFlora, bridges, walls and huts in BattleBuilt.

## Size (m) of a square of the drawn ground on the map, of the land beyond it, and of the pictures of the
## ground that the grass and the water read.
const CELL := 0.75
const FAR_CELL := 3.0
const PIXEL := 1.5
## How far the land goes on past the edge of the map, only to look at.
const BEYOND := 90.0
const MIST := Color(0.66, 0.72, 0.74)
const EDGE_COLOR := Color(1.0, 0.95, 0.75, 0.3)

var terrain: BattleTerrain
var _mats: Dictionary = {}
var _land: ShaderMaterial


static func prepare(t: BattleTerrain) -> Dictionary:
	## The triangles of the ground, the pictures of it and the grass, worked out on every processor core.
	var n := int(t.size / CELL) + 1
	var wide := t.size + BEYOND * 2.0
	var m := int(wide / FAR_CELL) + 1
	var px := int(wide / PIXEL)
	var near := _on_all_cores(n, func(iz: int) -> Array: return _row(t, -t.half(), n, CELL, iz, 0.0))
	# The land beyond runs a little way under the map, so no gap shows between the two.
	var far := _on_all_cores(m, func(iz: int) -> Array: return _row(t, -wide * 0.5, m, FAR_CELL, iz, 0.5))
	var pictures := _on_all_cores(px, func(iz: int) -> Array: return _picture_row(t, -wide * 0.5, px, iz))
	var tint := PackedByteArray()
	var bed := PackedFloat32Array()
	for r: Array in pictures:
		tint.append_array(r[0])
		bed.append_array(r[1])
	return {"near": _weave(near, n, func(_ix: int, _iz: int) -> bool: return true),
		"far": _weave(far, m, func(ix: int, iz: int) -> bool:
			var c := Vector2(ix + 0.5, iz + 0.5) * FAR_CELL - Vector2.ONE * wide * 0.5
			return maxf(absf(c.x), absf(c.y)) > t.half() - FAR_CELL),
		"tint": Image.create_from_data(px, px, false, Image.FORMAT_RGBA8, tint),
		"bed": Image.create_from_data(px, px, false, Image.FORMAT_RF, bed.to_byte_array()),
		"grass": BattleFlora.prepare_grass(t)}


static func _on_all_cores(n: int, work: Callable) -> Array:
	var out: Array = []
	out.resize(n)
	var task := WorkerThreadPool.add_group_task(func(i: int) -> void: out[i] = work.call(i), n, -1, true)
	WorkerThreadPool.wait_for_group_task_completion(task)
	return out


static func _row(t: BattleTerrain, from: float, n: int, cell: float, iz: int, sink: float) -> Array:
	## One row of corners: places, normals, colours (alpha 0 on a cliff) and [wood, sand].
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var kinds := PackedVector2Array()
	for ix in n:
		var p := Vector2(from + ix * cell, from + iz * cell)
		var under := sink if maxf(absf(p.x), absf(p.y)) < t.half() - 0.01 else 0.0
		verts.append(Vector3(p.x, land_height(t, p) - under, p.y))
		var gx := land_height(t, p + Vector2(CELL, 0)) - land_height(t, p - Vector2(CELL, 0))
		var gz := land_height(t, p + Vector2(0, CELL)) - land_height(t, p - Vector2(0, CELL))
		normals.append(Vector3(-gx, 2.0 * CELL, -gz).normalized())
		colors.append(Color(land_color(t, p), 1.0 - cliff(t, p)))
		kinds.append(Vector2(wood(t, p), sand(t, p)))
	return [verts, normals, colors, kinds]


static func _weave(rows: Array, n: int, keep: Callable) -> Array:
	## Rows of corners -> the arrays of a mesh.
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	var parts := [PackedVector3Array(), PackedVector3Array(), PackedColorArray(), PackedVector2Array()]
	for r: Array in rows:
		for k in 4:
			parts[k].append_array(r[k])
	var index := PackedInt32Array()
	for iz in n - 1:
		for ix in n - 1:
			if keep.call(ix, iz):
				var i := iz * n + ix
				# Clockwise seen from above.
				index.append_array([i, i + 1, i + n, i + 1, i + n + 1, i + n])
	arrays[Mesh.ARRAY_VERTEX] = parts[0]
	arrays[Mesh.ARRAY_NORMAL] = parts[1]
	arrays[Mesh.ARRAY_COLOR] = parts[2]
	arrays[Mesh.ARRAY_TEX_UV2] = parts[3]
	arrays[Mesh.ARRAY_INDEX] = index
	return arrays


static func _picture_row(t: BattleTerrain, from: float, n: int, iz: int) -> Array:
	## The colour of the ground (alpha: how well grass grows there), and its height for the water.
	var tint := PackedByteArray()
	var bed := PackedFloat32Array()
	for ix in n:
		var p := Vector2(from + (ix + 0.5) * PIXEL, from + (iz + 0.5) * PIXEL)
		var c := land_color(t, p)
		tint.append_array([c.r8, c.g8, c.b8, int(meadow(t, p) * 255.0)])
		bed.append(land_height(t, p))
	return [tint, bed]


# --- What the land is like at a point ------------------------------------------

static func land_height(t: BattleTerrain, p: Vector2) -> float:
	## The ground of the rules on the map; past its edge it runs on, evens out and keeps its river.
	var out := maxf(absf(p.x), absf(p.y)) - t.half()
	if out <= 0.0:
		return t.ground_height(p)
	var low := 0.4 + 2.2 * t._value_noise(p / 37.0 + Vector2(9, 71))
	var h := lerpf(t.ground_height(p), low, smoothstep(0.0, BEYOND * 0.7, out))
	if p.y > t.sea - BattleTerrain.BEACH:
		return lerpf(minf(h, 0.05 + maxf(0.0, t.sea - p.y) * 0.1), BattleTerrain.DEEP_BED * 1.6, smoothstep(t.sea, t.sea + 16.0, p.y))
	if t.has_river:
		var dz := absf(p.y - t.river_center(p.x))
		h = lerpf(maxf(h, 0.2), BattleTerrain.DEEP_BED, 1.0 - smoothstep(t.river_hw, t.river_hw + BattleTerrain.BANK, dz)) if dz < t.river_hw + BattleTerrain.BANK else maxf(h, 0.2)
	return h


static func wood(t: BattleTerrain, p: Vector2) -> float:
	## 0 open land .. 1 under the trees, the edge where the rules put it.
	var most := 0.0
	for f in t.forests:
		most = maxf(most, 1.0 - smoothstep(0.9, 1.06, p.distance_to(Vector2(f["x"], f["z"])) / float(f["r"])))
	return most


static func sand(t: BattleTerrain, p: Vector2) -> float:
	var beach := smoothstep(t.sea - BattleTerrain.BEACH, t.sea - BattleTerrain.BEACH * 0.5, p.y)
	if not t.has_river:
		return beach
	return maxf(beach, 1.0 - smoothstep(BattleTerrain.BANK * 0.7, BattleTerrain.BANK + 1.4, absf(p.y - t.river_center(p.x)) - t.river_hw))


static func cliff(t: BattleTerrain, p: Vector2) -> float:
	## 1 on bare rock. Past the edge of the map nobody walks, so there the steepness alone tells.
	var from_edge := maxf(absf(p.x), absf(p.y)) - t.half()
	var bare := 0.0
	if from_edge > -1.5:
		var gx := land_height(t, p + Vector2(1, 0)) - land_height(t, p - Vector2(1, 0))
		var gz := land_height(t, p + Vector2(0, 1)) - land_height(t, p - Vector2(0, 1))
		bare = smoothstep(0.75, 1.15, Vector2(gx, gz).length() * 0.5)
		if from_edge > 0.0:
			return bare
	var sum := 0.0
	for q: Vector2 in [Vector2.ZERO, Vector2(0.5, 0.5), Vector2(-0.5, 0.5), Vector2(0.5, -0.5), Vector2(-0.5, -0.5)]:
		sum += 0.2 if t.is_cliff(p + q) else 0.0
	return maxf(sum, bare)


static func meadow(t: BattleTerrain, p: Vector2) -> float:
	## How well grass grows: not in the woods or on the banks, thin on steep ground, none on cliffs.
	var steep := 0.0 if maxf(absf(p.x), absf(p.y)) > t.half() else smoothstep(0.45, 0.85, t.slope_at(p))
	return clampf(1.0 - maxf(maxf(wood(t, p) * 0.8, sand(t, p) * 1.6), maxf(steep * 0.8, cliff(t, p))), 0.0, 1.0)


static func land_color(t: BattleTerrain, p: Vector2) -> Color:
	## Meadow in patches, paler and drier higher up, darker in the woods, lost in mist far beyond the map.
	var c := Color(0.355, 0.455, 0.20).lerp(Color(0.545, 0.545, 0.275), t._value_noise(p / 9.0 + Vector2(40, 40)))
	c = c.lerp(Color(0.60, 0.59, 0.33), clampf((land_height(t, p) - 2.0) / 12.0, 0.0, 0.5))
	c = c.lerp(Color(0.3, 0.42, 0.19), wood(t, p) * 0.7)
	return c.lerp(MIST, smoothstep(-2.0, BEYOND, maxf(absf(p.x), absf(p.y)) - t.half()))


# --- Nodes -----------------------------------------------------------------------

func build(t: BattleTerrain, ground: Dictionary) -> void:
	## Everything on the map. ground comes from prepare().
	terrain = t
	var worn := WornMap.new(t.size)
	var built := BattleBuilt.new()
	built.name = "Built"
	add_child(built)
	built.build(t, worn)
	worn.show_changes()
	_build_ground(ground, worn)
	Painted.mesh("nature/grass", true)
	var flora := BattleFlora.new()
	flora.name = "Flora"
	add_child(flora)
	flora.build(t, ground["grass"], worn)
	_land.set_shader_parameter("litter", Plants.litter_map(flora.litter, t.size))
	_land.set_shader_parameter("litter_size", t.size)
	Painted.set_for_all("ground_color", ImageTexture.create_from_image(ground["tint"]))
	Painted.set_for_all("ground_size", t.size + BEYOND * 2.0)
	Painted.set_for_all("worn", worn.texture)
	Painted.set_for_all("worn_size", t.size)


func _build_ground(ground: Dictionary, worn: WornMap) -> void:
	_land = Painted.land(worn.texture, terrain.size)
	_land.set_shader_parameter("battle", true)
	_land.set_shader_parameter("water_level", BattleTerrain.WATER_LEVEL)
	for part: String in ["near", "far"]:
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, ground[part])
		var mi := MeshInstance3D.new()
		mi.name = "Terrain" if part == "near" else "Beyond"
		mi.mesh = mesh
		mi.material_override = _land
		if part == "far":
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
	var wide := terrain.size + BEYOND * 2.0
	var mist := MeshInstance3D.new()
	mist.name = "Mist"
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * 3000.0
	mist.mesh = plane
	mist.material_override = mat_of("mist", MIST.darkened(0.12))
	mist.position.y = -0.4 if not terrain.has_river else BattleTerrain.DEEP_BED - 0.4
	add_child(mist)
	if terrain.has_river:
		var water := MeshInstance3D.new()
		water.name = "Water"
		plane = PlaneMesh.new()
		plane.size = Vector2.ONE * wide
		water.mesh = plane
		water.material_override = Painted.water(ImageTexture.create_from_image(ground["bed"]), wide)
		water.position.y = BattleTerrain.WATER_LEVEL
		water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(water)
	_build_edge()


func _build_edge() -> void:
	## A pale line round the map: the armies stay inside it. None on a beach, the sea tells it well enough.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var h := terrain.half()
	for side in 4:
		var turn := side * PI * 0.5
		for i in int(terrain.size):
			var a := i - h
			if Vector2(a, -h).rotated(turn).y > terrain.sea - BattleTerrain.BEACH:
				continue
			for q: Vector2 in [Vector2(a, -h), Vector2(a + 1.0, -h), Vector2(a, -h + 0.22), Vector2(a + 1.0, -h), Vector2(a + 1.0, -h + 0.22), Vector2(a, -h + 0.22)]:
				var p := q.rotated(turn)
				st.add_vertex(Vector3(p.x, maxf(terrain.ground_height(p), BattleTerrain.WATER_LEVEL) + 0.12, p.y))
	var mi := MeshInstance3D.new()
	mi.name = "Edge"
	mi.mesh = st.commit()
	mi.material_override = mat_of("edge", EDGE_COLOR, true, EDGE_COLOR.a)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func mat_of(key: String, color: Color, unshaded := false, alpha := 1.0) -> StandardMaterial3D:
	## One plain material per kind of thing (rings, flags, missiles), made the first time it is asked for.
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(color, alpha)
	if unshaded:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if alpha < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mats[key] = m
	return m
