class_name CityGround
extends Node3D
## The land of the village: ground, water, roads and yards, drawn from a CityMap. Roads and yards are
## painted on a map of worn ground that the land and everything that grows on it read.

const CELL := CityMap.CELL
const BEYOND := CityMap.BEYOND
const MIST := Color(0.66, 0.72, 0.74)
## Squares of land on a side of one piece of it: what is out of sight is not drawn.
const PIECE := 30
## Heights (m) of the banks of mist over the unknown land.
const BANKS := [7.0, 10.5, 13.5, 16.5]

var map: CityMap
var flora: CityFlora
var _laid := ""
var _n := 0
var _worn: WornMap
## What the player has seen: a small picture of CityFog, read by the land, the grass and the trees.
var _known: ImageTexture
var _land: ShaderMaterial
var _mounds: MeshInstance3D
var _banks: Array[MeshInstance3D] = []


func build(m: CityMap) -> void:
	map = m
	_worn = WornMap.new(map.size)
	_land = Painted.land(_worn.texture, map.size)
	_build_land()
	flora = CityFlora.new()
	flora.name = "Flora"
	add_child(flora)
	flora.build(map, self)
	_land.set_shader_parameter("litter", flora.litter())
	_land.set_shader_parameter("litter_size", map.size)
	Painted.set_for_all("worn", _worn.texture)
	Painted.set_for_all("worn_size", map.size)
	_mounds = MeshInstance3D.new()
	_mounds.material_override = _land
	add_child(_mounds)
	for i in BANKS.size():
		var bank := MeshInstance3D.new()
		var plane := PlaneMesh.new()
		plane.size = Vector2.ONE * (map.size + BEYOND * 4.0)
		bank.mesh = plane
		var mist := ShaderMaterial.new()
		mist.shader = preload("res://nature/mist.gdshader")
		mist.set_shader_parameter("turn", float(i))
		mist.render_priority = i + 1
		bank.material_override = mist
		bank.position.y = BANKS[i]
		bank.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(bank)
		_banks.append(bank)
	Graphics.follow(self)


func apply_quality() -> void:
	# The highest bank lies over the tops of the trees; the ones under it give it depth.
	for i in _banks.size():
		var few := int(Graphics.of("mist_banks"))
		_banks[i].visible = i >= _banks.size() - few
		# A bank alone must hide the land by itself.
		(_banks[i].material_override as ShaderMaterial).set_shader_parameter("thick", 1.0 if few == 1 else 0.86)
		(_banks[i].material_override as ShaderMaterial).set_shader_parameter("thin", 0.93 if few == 1 else (0.6 if few == 2 else 0.28))


func _build_land() -> void:
	var wide := map.size + BEYOND * 2.0
	_n = int(wide / CELL) + 1
	var h0 := -wide * 0.5
	# Every row is worked out by itself, on all the processor's cores.
	var rows: Array = []
	rows.resize(_n)
	var task := WorkerThreadPool.add_group_task(func(iz: int) -> void: rows[iz] = _row(h0, iz), _n, -1, true)
	WorkerThreadPool.wait_for_group_task_completion(task)
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var kinds := PackedVector2Array()
	for r: Array in rows:
		verts.append_array(r[0])
		normals.append_array(r[1])
		colors.append_array(r[2])
		kinds.append_array(r[3])
	var land := Node3D.new()
	land.name = "Land"
	add_child(land)
	for pz in range(0, _n - 1, PIECE):
		for px in range(0, _n - 1, PIECE):
			land.add_child(_piece(Vector2i(px, pz), verts, normals, colors, kinds))
	# The same colours as a picture for the grass (alpha: how much of a meadow it is), and the heights for the water.
	var tint := Image.create_empty(_n, _n, false, Image.FORMAT_RGBA8)
	var bed := Image.create_empty(_n, _n, false, Image.FORMAT_RF)
	for i in verts.size():
		var c := colors[i]
		c.a = clampf(1.0 - maxf(kinds[i].x * 0.8, kinds[i].y * 1.6), 0.0, 1.0)
		tint.set_pixel(i % _n, int(i / float(_n)), c)
		bed.set_pixel(i % _n, int(i / float(_n)), Color(verts[i].y, 0, 0))
	# Pixels sit on the corners of the land: the picture is one square wider than it.
	var across := wide + CELL
	Painted.mesh("nature/grass", true)
	Painted.set_for_all("ground_color", ImageTexture.create_from_image(tint))
	Painted.set_for_all("ground_size", across)
	var water := MeshInstance3D.new()
	water.name = "Water"
	var plane := PlaneMesh.new()
	plane.size = Vector2(2400, 2400)
	water.mesh = plane
	water.material_override = Painted.water(ImageTexture.create_from_image(bed), across)
	water.position.y = CityMap.WATER_LEVEL
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(water)


func _piece(from: Vector2i, verts: PackedVector3Array, normals: PackedVector3Array, colors: PackedColorArray, kinds: PackedVector2Array) -> MeshInstance3D:
	## One piece of the land, PIECE squares on a side.
	var nx := mini(PIECE, _n - 1 - from.x) + 1
	var nz := mini(PIECE, _n - 1 - from.y) + 1
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var k := PackedVector2Array()
	for iz in nz:
		var i := (from.y + iz) * _n + from.x
		v.append_array(verts.slice(i, i + nx))
		n.append_array(normals.slice(i, i + nx))
		c.append_array(colors.slice(i, i + nx))
		k.append_array(kinds.slice(i, i + nx))
	var index := PackedInt32Array()
	for iz in nz - 1:
		for ix in nx - 1:
			var i := iz * nx + ix
			# Clockwise seen from above.
			index.append_array([i, i + 1, i + nx, i + 1, i + nx + 1, i + nx])
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_NORMAL] = n
	arrays[Mesh.ARRAY_COLOR] = c
	arrays[Mesh.ARRAY_TEX_UV2] = k
	arrays[Mesh.ARRAY_INDEX] = index
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _land
	return mi


func _row(h0: float, iz: int) -> Array:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var kinds := PackedVector2Array()
	for ix in _n:
		var p := Vector2(h0 + ix * CELL, h0 + iz * CELL)
		verts.append(Vector3(p.x, map.height(p), p.y))
		normals.append(_normal(p))
		colors.append(_color(p))
		kinds.append(Vector2(wood(p), map.sand(p)))
	return [verts, normals, colors, kinds]


func _normal(p: Vector2) -> Vector3:
	var gx := map.height(p + Vector2(1.5, 0)) - map.height(p - Vector2(1.5, 0))
	var gz := map.height(p + Vector2(0, 1.5)) - map.height(p - Vector2(0, 1.5))
	return Vector3(-gx, 3.0, -gz).normalized()


func wood(p: Vector2) -> float:
	## 0 open land .. 1 under the trees of a wood.
	var most := 0.0
	for f: Dictionary in map.forests:
		most = maxf(most, 1.0 - smoothstep(0.78, 1.1, p.distance_to(Vector2(float(f["x"]), float(f["z"]))) / float(f["r"])))
	return most


func meadow(p: Vector2) -> float:
	return clampf(1.0 - maxf(wood(p) * 0.8, map.sand(p) * 1.6), 0.0, 1.0)


func _color(p: Vector2) -> Color:
	var c := Color(0.355, 0.455, 0.20).lerp(Color(0.545, 0.545, 0.275), map.patch(p))
	c = c.lerp(Color(0.3, 0.42, 0.19), wood(p) * 0.7)
	var past := maxf(absf(p.x), absf(p.y)) - map.half()
	return c.lerp(MIST, smoothstep(-6.0, 60.0, past))


func height(p: Vector2) -> float:
	return map.height(p)


func _exit_tree() -> void:
	# A battle has no unknown land.
	RenderingServer.global_shader_parameter_set("seen_size", 0.0)


static func _known_image(fog: CityFog) -> Image:
	var picture := Image.create_from_data(fog.n, fog.n, false, Image.FORMAT_R8, fog.picture())
	# Made smaller, so the edge runs softly over some fifteen metres instead of along the cells.
	picture.resize(int(fog.n / 3.0), int(fog.n / 3.0), Image.INTERPOLATE_TRILINEAR)
	return picture


func refresh_trees() -> void:
	flora.refresh_trees()


# --- Roads and yards ----------------------------------------------------------

static func stand(m: CityMap, b: CityBuilding) -> float:
	## How high a building stands: on the highest ground under it, so no wall is buried.
	var h := m.height(b.at)
	for ix in 5:
		for iz in 5:
			h = maxf(h, m.height(b.at + (Vector2(ix / 4.0 - 0.5, iz / 4.0 - 0.5) * b.size()).rotated(b.angle)))
	return h


func refresh_roads(sim: CitySim) -> void:
	## Painted again when a road or a building came or went.
	var roads := sim.roads
	var now := str(roads.points, roads.links, sim.buildings.map(func(b: CityBuilding) -> int: return b.id), sim.fog.version)
	if now == _laid:
		return
	_laid = now
	_known = ImageTexture.create_from_image(_known_image(sim.fog))
	RenderingServer.global_shader_parameter_set("seen_map", _known)
	RenderingServer.global_shader_parameter_set("seen_size", map.size)
	flora.show_known(sim.fog)
	_worn.clear()
	var hw := float(sim.rules["road_width"]) * 0.5
	for l in roads.links:
		_worn.road(roads.points[l.x], roads.points[l.y], hw)
	for b in sim.buildings:
		_worn.yard(b.at, b.size(), b.angle)
	_worn.show_changes()
	_raise_mounds(sim)


func _raise_mounds(sim: CitySim) -> void:
	## Where the ground slopes, each yard is levelled with earth that runs out into the grass.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for b in sim.buildings:
		var top := stand(map, b) + 0.03
		var half := b.size() * 0.5
		var rings: Array = []
		for r: Array in [[0.0, 0.0], [half.x * 0.96, half.y * 0.96], [half.x + 0.9, half.y + 0.9], [half.x + 2.4, half.y + 2.4]]:
			var ring: Array = []
			for k in 32:
				var d := Vector2.from_angle(k * TAU / 32.0)
				# A square with round corners.
				var p := b.at + (d / pow(pow(absf(d.x), 5.0) + pow(absf(d.y), 5.0), 0.2) * Vector2(r[0], r[1])).rotated(b.angle)
				var g := map.height(p)
				var y: float = [top, top, lerpf(top, g, 0.35), g - 0.06][rings.size()]
				ring.append(Vector3(p.x, y, p.y))
			rings.append(ring)
		for i in 3:
			for k in 32:
				var e := (k + 1) % 32
				for v: Array in [[i, k], [i + 1, k], [i + 1, e], [i, k], [i + 1, e], [i, e]]:
					var q: Vector3 = rings[v[0]][v[1]]
					var p := Vector2(q.x, q.z)
					st.set_color(_color(p))
					st.set_uv2(Vector2(wood(p), map.sand(p)))
					st.set_normal(Vector3.UP if v[0] < 2 else (_normal(p) + Vector3.UP).normalized())
					st.add_vertex(q)
	_mounds.mesh = st.commit()


# --- Marks on the ground (what the player is about to build) ------------------

static func strip(st: SurfaceTool, m: CityMap, a: Vector2, b: Vector2, width: float, color: Color, lift := 0.09, least := -INF) -> void:
	## A ribbon along the ground, darker in the two ruts; never lower than least.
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
				_vertex(st, m, v[0], Color(color * float(shade[v[1]]), color.a), lift, least)


static func disc(st: SurfaceTool, m: CityMap, c: Vector2, r: float, color: Color, lift := 0.08) -> void:
	for k in 12:
		for p: Vector2 in [c, c + Vector2.from_angle(k * TAU / 12.0) * r, c + Vector2.from_angle((k + 1) * TAU / 12.0) * r]:
			_vertex(st, m, p, color, lift)


static func _vertex(st: SurfaceTool, m: CityMap, p: Vector2, color: Color, lift: float, least := -INF) -> void:
	st.set_color(color)
	st.set_normal(Vector3.UP)
	st.add_vertex(Vector3(p.x, maxf(m.height(p), least) + lift, p.y))
