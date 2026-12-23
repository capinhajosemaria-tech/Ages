class_name BattleScenery
extends Node3D
## The ground of a battle map and what stands on it, drawn from a BattleTerrain: relief with contour
## lines, water, woods, rocks, bridges, walls and huts (blockout art). The slow part (prepare) is
## plain arithmetic and may run in a thread while a loading screen shows; build makes the nodes.

## Size (m) of a square of the drawn ground, and of the grid the contour lines are traced on.
const CELL := 0.75
const LINE_CELL := 0.5
const LINE_COLOR := Color(0.12, 0.18, 0.08, 0.32)

var terrain: BattleTerrain
var _mats: Dictionary = {}


static func prepare(t: BattleTerrain) -> Dictionary:
	## The triangles of the ground and of the contour lines, worked out on every processor core.
	var n := int(t.size / CELL)
	var rows: Array = []
	rows.resize(n)
	var task := WorkerThreadPool.add_group_task(func(iz: int) -> void: rows[iz] = _ground_row(t, iz, n), n, -1, true)
	WorkerThreadPool.wait_for_group_task_completion(task)
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	for r: Array in rows:
		verts.append_array(r[0])
		normals.append_array(r[1])
		colors.append_array(r[2])
	var m := int(t.size / LINE_CELL)
	var lines: Array = []
	lines.resize(m)
	task = WorkerThreadPool.add_group_task(func(iz: int) -> void: lines[iz] = _contour_row(t, iz, m), m, -1, true)
	WorkerThreadPool.wait_for_group_task_completion(task)
	var contour := PackedVector3Array()
	for r: PackedVector3Array in lines:
		contour.append_array(r)
	return {"verts": verts, "normals": normals, "colors": colors, "lines": contour}


static func _ground_row(t: BattleTerrain, iz: int, n: int) -> Array:
	var h0 := -t.half()
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	# Heights and smooth normals of the two edges of this row.
	var pts: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array()]
	var nrm: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array()]
	for k in 2:
		var z := h0 + (iz + k) * CELL
		for ix in n + 1:
			var x := h0 + ix * CELL
			var gx := t.ground_height(Vector2(x + CELL, z)) - t.ground_height(Vector2(x - CELL, z))
			var gz := t.ground_height(Vector2(x, z + CELL)) - t.ground_height(Vector2(x, z - CELL))
			pts[k].append(Vector3(x, t.ground_height(Vector2(x, z)), z))
			nrm[k].append(Vector3(-gx, 2.0 * CELL, -gz).normalized())
	for ix in n:
		# Front faces are clockwise seen from above: a, b, c then b, d, c.
		for tri: Array in [[0, ix, 0, ix + 1, 1, ix], [0, ix + 1, 1, ix + 1, 1, ix]]:
			var a := pts[tri[0]][tri[1]]
			var b := pts[tri[2]][tri[3]]
			var c := pts[tri[4]][tri[5]]
			var steep := 1.0 - absf((b - a).cross(c - a).normalized().y)
			var mid := Vector2(a.x + b.x + c.x, a.z + b.z + c.z) / 3.0
			var col := _ground_color(t, mid, t.ground_height(mid), steep)
			col = col.darkened(clampf(steep * 1.2, 0.0, 0.25))
			verts.append(a)
			verts.append(b)
			verts.append(c)
			for k in 3:
				normals.append(nrm[tri[k * 2]][tri[k * 2 + 1]])
				colors.append(col)
	return [verts, normals, colors]


static func _contour_row(t: BattleTerrain, iz: int, n: int) -> PackedVector3Array:
	## Smooth contour lines every metre of height (marching squares), so the relief reads at a glance.
	var out := PackedVector3Array()
	var h0 := -t.half()
	var z := h0 + iz * LINE_CELL
	var near := t.ground_height(Vector2(h0, z))
	var far := t.ground_height(Vector2(h0, z + LINE_CELL))
	for ix in n:
		var x := h0 + ix * LINE_CELL
		var near2 := t.ground_height(Vector2(x + LINE_CELL, z))
		var far2 := t.ground_height(Vector2(x + LINE_CELL, z + LINE_CELL))
		var lo := minf(minf(near, near2), minf(far, far2))
		var hi := maxf(maxf(near, near2), maxf(far, far2))
		var level := floorf(hi)
		# Cliffs get no lines (they would be a solid smear); every 2 m where the ground is steep.
		if level >= 1.0 and level > lo and hi - lo <= 0.55 and not (hi - lo > 0.3 and int(level) % 2 == 1):
			var v: Array[float] = [near, near2, far2, far]
			var corners: Array[Vector2] = [Vector2(x, z), Vector2(x + LINE_CELL, z), Vector2(x + LINE_CELL, z + LINE_CELL), Vector2(x, z + LINE_CELL)]
			var cut: Array[Vector2] = []
			for e in 4:
				var ha := v[e]
				var hb := v[(e + 1) % 4]
				if (ha < level) != (hb < level):
					cut.append(corners[e].lerp(corners[(e + 1) % 4], (level - ha) / (hb - ha)))
			for k in range(0, cut.size() - 1, 2):
				var a := cut[k]
				var b := cut[k + 1]
				if a.distance_to(b) < 0.001:
					continue
				var side := (b - a).orthogonal().normalized() * 0.06
				for p: Vector2 in [a - side, a + side, b + side, a - side, b + side, b - side]:
					out.append(Vector3(p.x, level + 0.06, p.y))
		near = near2
		far = far2
	return out


func build(t: BattleTerrain, ground: Dictionary) -> void:
	## Everything on the map. ground comes from prepare().
	terrain = t
	_build_ground(ground)
	_build_water()
	_build_trees()
	_build_features()


func _build_ground(ground: Dictionary) -> void:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = ground["verts"]
	arrays[Mesh.ARRAY_NORMAL] = ground["normals"]
	arrays[Mesh.ARRAY_COLOR] = ground["colors"]
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	# The colours are written as they should look: without this, Forward+ (José's PC) drew them washed
	# out, a mint green instead of grass.
	mat.vertex_color_is_srgb = true
	mat.roughness = 0.95
	var mi := MeshInstance3D.new()
	mi.name = "Terrain"
	mi.mesh = mesh
	mi.material_override = mat
	add_child(mi)
	var lines: PackedVector3Array = ground["lines"]
	if lines.is_empty():
		return
	arrays = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = lines
	mesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mat = mat_of("contour", LINE_COLOR, true, LINE_COLOR.a)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi = MeshInstance3D.new()
	mi.name = "Contours"
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func mat_of(key: String, color: Color, unshaded := false, alpha := 1.0) -> StandardMaterial3D:
	## One material per kind of thing, made the first time it is asked for.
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


func _build_water() -> void:
	var t := terrain
	var skirt := MeshInstance3D.new()
	var skirt_mesh := PlaneMesh.new()
	skirt_mesh.size = Vector2(t.size * 6.0, t.size * 6.0)
	skirt.mesh = skirt_mesh
	skirt.material_override = mat_of("skirt", Color(0.3, 0.38, 0.22))
	skirt.position.y = -0.4
	add_child(skirt)
	if t.has_river:
		var water := MeshInstance3D.new()
		water.name = "Water"
		var pm := PlaneMesh.new()
		# A bending river: one plane over the whole band it swings through (dry ground stands above it).
		var lo := t.river_z
		var hi := t.river_z
		var x := -t.half()
		while x <= t.half():
			lo = minf(lo, t.river_center(x))
			hi = maxf(hi, t.river_center(x))
			x += 2.0
		pm.size = Vector2(t.size, hi - lo + (t.river_hw + BattleTerrain.BANK) * 2.0)
		water.mesh = pm
		var wm := mat_of("water", Color(0.16, 0.32, 0.42), false, 0.8)
		wm.roughness = 0.1
		water.material_override = wm
		water.position = Vector3(0, BattleTerrain.WATER_LEVEL, (lo + hi) * 0.5)
		add_child(water)


static func _ground_color(t: BattleTerrain, p: Vector2, h: float, steep: float) -> Color:
	## Grass in patches, drier and lighter higher up; bare earth then rock on steep slopes; dark rock on cliffs.
	var patch := t._value_noise(p / 9.0 + Vector2(40, 40))
	var fine := t._value_noise(p / 2.3 + Vector2(-13, 7))
	var grass := Color(0.34, 0.5, 0.22).lerp(Color(0.45, 0.56, 0.25), patch)
	grass = grass.lerp(Color(0.52, 0.55, 0.3), clampf((h - 2.0) / 12.0, 0.0, 0.5))
	var c := grass
	if t.in_forest(p):
		c = Color(0.23, 0.33, 0.15).lerp(Color(0.3, 0.32, 0.16), patch)
	# Slope: dirt from about 30 degrees, rock from about 45.
	var dirt := Color(0.5, 0.42, 0.3)
	var rock := Color(0.44, 0.42, 0.39).lerp(Color(0.36, 0.34, 0.32), fine)
	c = c.lerp(dirt, smoothstep(0.32, 0.5, steep) * 0.8)
	c = c.lerp(rock, smoothstep(0.45, 0.62, steep))
	if t.is_cliff(p):
		c = rock.darkened(0.12)
	if h < 0.05 and t.has_river and absf(p.y - t.river_center(p.x)) < t.river_hw + BattleTerrain.BANK:
		c = Color(0.55, 0.48, 0.34)
	return c.darkened(fine * 0.06)


func _build_trees() -> void:
	## Forests of pines and round leafy trees, a few lone trees, and rocks on steep ground.
	var t := terrain
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var pines: Array[Vector3] = []
	var leafy: Array[Vector3] = []
	for f in t.forests:
		var r: float = f["r"]
		var x := -r
		while x <= r:
			var z := -r
			while z <= r:
				var p := Vector2(float(f["x"]) + x + rng.randf_range(-0.9, 0.9), float(f["z"]) + z + rng.randf_range(-0.9, 0.9))
				if p.distance_to(Vector2(f["x"], f["z"])) < r - 0.5 and t.walkable(p):
					(leafy if rng.randf() < 0.3 else pines).append(Vector3(p.x, t.height(p), p.y))
				z += 2.4
			x += 2.4
	var rocks: Array[Vector3] = []
	var h := t.half()
	var x := -h + 1.0
	while x < h - 1.0:
		var z := -h + 1.0
		while z < h - 1.0:
			var p := Vector2(x + rng.randf_range(-1.2, 1.2), z + rng.randf_range(-1.2, 1.2))
			var sl := t.slope(p)
			if not t.in_river(p) and not t.is_blocked(p):
				if sl > 0.8 and rng.randf() < 0.3:
					rocks.append(Vector3(p.x, t.height(p) - 0.2, p.y))
				elif sl < 0.4 and not t.in_forest(p) and rng.randf() < 0.012:
					(leafy if rng.randf() < 0.6 else pines).append(Vector3(p.x, t.height(p), p.y))
				elif rng.randf() < 0.003:
					rocks.append(Vector3(p.x, t.height(p) - 0.15, p.y))
			z += 3.0
		x += 3.0
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.12
	trunk.bottom_radius = 0.18
	trunk.height = 1.6
	trunk.radial_segments = 5
	var crown := CylinderMesh.new()
	crown.top_radius = 0.0
	crown.bottom_radius = 1.2
	crown.height = 3.2
	crown.radial_segments = 6
	var ball := SphereMesh.new()
	ball.radius = 1.4
	ball.height = 2.4
	ball.radial_segments = 7
	ball.rings = 4
	var stone := SphereMesh.new()
	stone.radius = 0.7
	stone.height = 1.0
	stone.radial_segments = 5
	stone.rings = 3
	_multimesh(trunk, Color(0.35, 0.25, 0.15), pines + leafy, 0.8, false)
	_multimesh(crown, Color(0.16, 0.32, 0.16), pines, 3.0, false)
	_multimesh(ball, Color(0.28, 0.42, 0.18), leafy, 2.6, false)
	_multimesh(stone, Color(0.42, 0.4, 0.37), rocks, 0.2, true)


func _build_features() -> void:
	## Bridges (plank deck on posts with rails), rock outcrops, stone walls, palisades and huts.
	var t := terrain
	var wood := mat_of("wood", Color(0.45, 0.32, 0.2))
	var dark_wood := mat_of("wood_dark", Color(0.32, 0.22, 0.14))
	for f: Dictionary in t.fords:
		if not f.get("bridge", false):
			continue
		var bx := float(f["x"])
		var hw := float(f["half_width"]) + 0.3
		var reach := t.river_hw + BattleTerrain.BANK + 0.5
		var rz := t.river_center(bx)
		var plank := BoxMesh.new()
		plank.size = Vector3(hw * 2.0, 0.14, 0.5)
		var z := rz - reach
		while z <= rz + reach:
			var y := t.height(Vector2(bx, z))
			if y > t.ground_height(Vector2(bx, z)) + 0.05:
				var mi := MeshInstance3D.new()
				mi.mesh = plank
				mi.material_override = wood if int(z * 2.0) % 3 != 0 else dark_wood
				mi.position = Vector3(bx, y - 0.07, z)
				add_child(mi)
			z += 0.52
		var post := CylinderMesh.new()
		post.top_radius = 0.13
		post.bottom_radius = 0.15
		post.height = 3.0
		post.radial_segments = 6
		var rail := BoxMesh.new()
		var zz := rz - t.river_hw - 0.5
		while zz <= rz + t.river_hw + 0.6:
			for side in [-1.0, 1.0]:
				var top := t.height(Vector2(bx, zz))
				var pm := MeshInstance3D.new()
				pm.mesh = post
				pm.material_override = dark_wood
				pm.position = Vector3(bx + side * hw, top - 0.6, zz)
				add_child(pm)
			zz += 2.2
		for side in [-1.0, 1.0]:
			var za := rz - t.river_hw - 0.5
			var zb := rz + t.river_hw + 0.5
			var steps := 6
			for k in steps:
				var z0 := lerpf(za, zb, float(k) / steps)
				var z1 := lerpf(za, zb, float(k + 1) / steps)
				var y0 := t.height(Vector2(bx, z0)) + 0.85
				var y1 := t.height(Vector2(bx, z1)) + 0.85
				var rm := MeshInstance3D.new()
				var rb := BoxMesh.new()
				rb.size = Vector3(0.12, 0.12, Vector2(z1 - z0, y1 - y0).length() + 0.05)
				rm.mesh = rb
				rm.material_override = wood
				rm.position = Vector3(bx + side * hw, (y0 + y1) * 0.5, (z0 + z1) * 0.5)
				rm.rotation.x = -atan2(y1 - y0, z1 - z0)
				add_child(rm)
	var stone_mat := mat_of("outcrop", Color(0.42, 0.4, 0.37))
	var stone_dark := mat_of("outcrop_dark", Color(0.33, 0.31, 0.29))
	for r: Dictionary in t.rocks:
		var c := Vector2(r["x"], r["z"])
		var rad := float(r.get("r", 2.0))
		if String(r.get("type", "rock")) == "tower":
			_build_tower(c, rad)
			continue
		var rng := RandomNumberGenerator.new()
		rng.seed = int(c.x * 13.0 + c.y * 7.0)
		var pieces := 3 + int(rad)
		for k in pieces:
			var sm := SphereMesh.new()
			var pr := rad * (0.75 if k == 0 else rng.randf_range(0.35, 0.6))
			sm.radius = pr
			sm.height = pr * rng.randf_range(1.2, 1.9)
			sm.radial_segments = 6
			sm.rings = 3
			var off := Vector2.ZERO if k == 0 else Vector2.from_angle(rng.randf() * TAU) * rad * rng.randf_range(0.35, 0.7)
			var mi := MeshInstance3D.new()
			mi.mesh = sm
			mi.material_override = stone_mat if k % 2 == 0 else stone_dark
			var at := c + off
			mi.position = Vector3(at.x, t.ground_height(at) + pr * 0.25, at.y)
			mi.rotation = Vector3(rng.randf_range(-0.3, 0.3), rng.randf() * TAU, rng.randf_range(-0.3, 0.3))
			add_child(mi)
	var wall_mat := mat_of("drystone", Color(0.46, 0.43, 0.38))
	for w: Dictionary in t.walls:
		var pts: Array = w["points"]
		var palisade := String(w.get("type", "wall")) == "palisade"
		var kind := String(w.get("type", "wall"))
		var th := float(w.get("thick", 0.9))
		if kind in ["stone_wall", "gate"]:
			_build_fort_wall(pts, th, kind == "gate")
			continue
		for i in pts.size() - 1:
			var a := Vector2(pts[i][0], pts[i][1])
			var b := Vector2(pts[i + 1][0], pts[i + 1][1])
			var len := a.distance_to(b)
			var pieces := maxi(1, ceili(len / (0.4 if palisade else 2.0)))
			for k in pieces:
				var m := a.lerp(b, (k + 0.5) / pieces)
				var mi := MeshInstance3D.new()
				if palisade:
					var cy := CylinderMesh.new()
					cy.top_radius = 0.05
					cy.bottom_radius = 0.17
					cy.height = 2.4 + fposmod(m.x * 3.1 + m.y, 0.5)
					cy.radial_segments = 5
					mi.mesh = cy
					mi.material_override = wood if k % 2 == 0 else dark_wood
					mi.position = Vector3(m.x, t.ground_height(m) + cy.height * 0.5 - 0.2, m.y)
				else:
					var bm := BoxMesh.new()
					bm.size = Vector3(th, 1.1, len / pieces + 0.05)
					mi.mesh = bm
					mi.material_override = wall_mat
					mi.position = Vector3(m.x, t.ground_height(m) + 0.4, m.y)
					mi.rotation.y = atan2(b.x - a.x, b.y - a.y)
				add_child(mi)
	var daub := mat_of("daub", Color(0.62, 0.55, 0.42))
	var thatch := mat_of("thatch", Color(0.58, 0.46, 0.26))
	for hut: Dictionary in t.huts:
		var c := Vector2(hut["x"], hut["z"])
		var w := float(hut.get("w", 4))
		var d := float(hut.get("d", 3))
		var node := Node3D.new()
		node.position = Vector3(c.x, t.ground_height(c), c.y)
		node.rotation.y = -deg_to_rad(float(hut.get("angle", 0)))
		add_child(node)
		var body := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(w, 2.2, d)
		body.mesh = bm
		body.material_override = mat_of("fort_stone", Color(0.52, 0.49, 0.44)) if hut.get("stone", false) else daub
		body.position.y = 0.9
		node.add_child(body)
		var roof := MeshInstance3D.new()
		var pm := PrismMesh.new()
		pm.size = Vector3(w + 0.7, 1.7, d + 0.7)
		roof.mesh = pm
		roof.material_override = thatch
		roof.position.y = 2.0 + 0.85
		node.add_child(roof)


func _build_fort_wall(pts: Array, th: float, gate: bool) -> void:
	## A fort's curtain wall (4.5 m of dressed stone with merlons) or its shut gate (two oak leaves
	## under a stone lintel). Siege map, 0.1.23.
	var t := terrain
	var stone := mat_of("fort_stone", Color(0.52, 0.49, 0.44))
	var stone_dark := mat_of("fort_stone_dark", Color(0.42, 0.39, 0.35))
	var oak := mat_of("gate_oak", Color(0.36, 0.24, 0.14))
	for i in pts.size() - 1:
		var a := Vector2(pts[i][0], pts[i][1])
		var b := Vector2(pts[i + 1][0], pts[i + 1][1])
		var len := a.distance_to(b)
		var m := (a + b) * 0.5
		var base := minf(t.ground_height(a), t.ground_height(b)) - 0.3
		var rot := atan2(b.x - a.x, b.y - a.y)
		var h := 4.5
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(th, h if not gate else 3.6, len + (0.1 if not gate else 0.0))
		mi.mesh = bm
		mi.material_override = oak if gate else stone
		mi.position = Vector3(m.x, base + bm.size.y * 0.5, m.y)
		mi.rotation.y = rot
		add_child(mi)
		if gate:
			var lintel := MeshInstance3D.new()
			var lm := BoxMesh.new()
			lm.size = Vector3(th + 0.6, 1.0, len + 1.0)
			lintel.mesh = lm
			lintel.material_override = stone_dark
			lintel.position = Vector3(m.x, base + 3.6 + 0.5, m.y)
			lintel.rotation.y = rot
			add_child(lintel)
			continue
		var merlons := maxi(1, int(len / 1.6))
		for k in merlons:
			var q := a.lerp(b, (k + 0.5) / merlons)
			var me := MeshInstance3D.new()
			var mb := BoxMesh.new()
			mb.size = Vector3(th * 0.9, 0.7, 0.8)
			me.mesh = mb
			me.material_override = stone_dark
			me.position = Vector3(q.x, base + h + 0.35, q.y)
			me.rotation.y = rot
			add_child(me)


func _build_tower(c: Vector2, rad: float) -> void:
	## A round stone tower with a ring of merlons (Siege map, 0.1.23).
	var t := terrain
	var base := t.ground_height(c) - 0.3
	var body := MeshInstance3D.new()
	var cy := CylinderMesh.new()
	cy.top_radius = rad * 0.92
	cy.bottom_radius = rad
	cy.height = 7.0
	cy.radial_segments = 10
	body.mesh = cy
	body.material_override = mat_of("fort_stone", Color(0.52, 0.49, 0.44))
	body.position = Vector3(c.x, base + 3.5, c.y)
	add_child(body)
	for k in 10:
		var a := k * TAU / 10.0
		var q := c + Vector2.from_angle(a) * rad * 0.85
		var me := MeshInstance3D.new()
		var mb := BoxMesh.new()
		mb.size = Vector3(0.9, 0.8, 0.9)
		me.mesh = mb
		me.material_override = mat_of("fort_stone_dark", Color(0.42, 0.39, 0.35))
		me.position = Vector3(q.x, base + 7.4, q.y)
		me.rotation.y = -a
		add_child(me)


func _multimesh(mesh: Mesh, color: Color, spots: Array[Vector3], lift: float, rough: bool) -> void:
	if spots.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = spots.size()
	for i in spots.size():
		var v := spots[i]
		var s := 0.85 + fposmod(v.x * 3.7 + v.z, 0.4)
		var basis := Basis().scaled(Vector3(s, s, s))
		if rough:
			basis = Basis(Vector3.UP, fposmod(v.x * 1.7 + v.z * 0.3, TAU)).scaled(
				Vector3(0.7 + fposmod(v.z * 2.1, 1.4), 0.5 + fposmod(v.x * 1.3, 0.9), 0.7 + fposmod(v.x * 0.7 + v.z, 1.2)))
		mm.set_instance_transform(i, Transform3D(basis, v + Vector3(0, lift * s, 0)))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = mat_of("mm%s" % str(color), color)
	add_child(mmi)
