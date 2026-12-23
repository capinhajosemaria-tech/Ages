class_name CityMap
extends RefCounted
## The land of the village as pure rules: sea, river, height, sand and every tree, from a JSON map
## (data/common/city/). Points are Vector2(x, z); +x east, +z south. Nothing here changes but the trees.

const WATER_LEVEL := 0.0
## How far apart (m) the distance to the water is worked out; between them it is read off smoothly.
const STEP := 4.0
## Squares of the ground, which goes on BEYOND the known land into the mist.
const CELL := 2.5
const BEYOND := 90.0
const TREE_STEP := 4.2
## Land this close to the water is beach: nothing is built there.
const SHORE := 5.0

var name := ""
var size := 360.0
var hills: Array = []
var sands: Array = []
var forests: Array = []
var centre := Vector2.ZERO
var centre_angle := 0.0
var first_roads: Array = []
## Every tree: where, "pine" or "leafy", and when a felled one is grown again (0 = standing).
var trees: PackedVector2Array = []
var tree_kinds: PackedByteArray = []
var tree_back: PackedFloat32Array = []
var _sea := PackedVector2Array()
var _islands: Array = []
var _river: PackedVector2Array = []
var _river_hw := 5.0
var _n := 0
## Metres to the nearest water, less than 0 in it, on a grid.
var _shore := PackedFloat32Array()
var _noise := FastNoiseLite.new()
var _heights := PackedFloat32Array()
var _hn := 0


static func from_dict(d: Dictionary) -> CityMap:
	var m := CityMap.new()
	m.name = String(d.get("name", ""))
	m.size = float(d.get("size", 360))
	m.hills = d.get("hills", [])
	m.sands = d.get("sands", [])
	m.forests = d.get("forests", [])
	m._islands = d.get("islands", [])
	m._sea = _curved(_points(d.get("sea", [])), true)
	var river: Dictionary = d.get("river", {})
	m._river = _curved(_points(river.get("points", [])), false)
	m._river_hw = float(river.get("half_width", 5))
	var c: Dictionary = d.get("centre", {})
	m.centre = Vector2(float(c.get("x", 0)), float(c.get("z", 0)))
	m.centre_angle = deg_to_rad(float(c.get("angle", 0)))
	m.first_roads = d.get("roads", [])
	m._noise.seed = int(d.get("seed", 1))
	m._noise.frequency = 0.018
	m._measure_shore()
	m._measure_heights()
	m._plant(int(d.get("seed", 1)))
	return m


static func _points(list: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p: Array in list:
		out.append(Vector2(float(p[0]), float(p[1])))
	return out


static func _curved(points: PackedVector2Array, closed: bool) -> PackedVector2Array:
	## Cuts the corners off a drawn line twice, so shores and rivers bend.
	for turn in 2:
		var out := PackedVector2Array()
		var n := points.size()
		if not closed and n > 0:
			out.append(points[0])
		for i in (n if closed else n - 1):
			var a := points[i]
			var b := points[(i + 1) % n]
			out.append(a.lerp(b, 0.25))
			out.append(a.lerp(b, 0.75))
		if not closed and n > 0:
			out.append(points[n - 1])
		points = out
	return points


func half() -> float:
	return size * 0.5


func _measure_shore() -> void:
	_n = int(size / STEP) + 1
	_shore.resize(_n * _n)
	for iz in _n:
		for ix in _n:
			_shore[iz * _n + ix] = _to_water(Vector2(-half() + ix * STEP, -half() + iz * STEP))


func _to_water(p: Vector2) -> float:
	var d := 1e9
	for i in _sea.size():
		d = minf(d, p.distance_to(Geometry2D.get_closest_point_to_segment(p, _sea[i], _sea[(i + 1) % _sea.size()])))
	if Geometry2D.is_point_in_polygon(p, _sea):
		d = -d
	for i in range(1, _river.size()):
		d = minf(d, p.distance_to(Geometry2D.get_closest_point_to_segment(p, _river[i - 1], _river[i])) - _river_hw)
	for isle: Dictionary in _islands:
		d = maxf(d, float(isle["r"]) - p.distance_to(Vector2(float(isle["x"]), float(isle["z"]))))
	return d


func to_water(p: Vector2) -> float:
	## Metres to the nearest water; less than 0 in it.
	var x := clampf((p.x + half()) / STEP, 0.0, _n - 1.001)
	var z := clampf((p.y + half()) / STEP, 0.0, _n - 1.001)
	var i := int(z) * _n + int(x)
	var fx := x - int(x)
	return lerpf(lerpf(_shore[i], _shore[i + 1], fx), lerpf(_shore[i + _n], _shore[i + _n + 1], fx), z - int(z))


func height(p: Vector2) -> float:
	## Read off the grid the ground is drawn on, triangle by triangle, so roads and houses lie on it exactly.
	var x := clampf((p.x + half() + BEYOND) / CELL, 0.0, _hn - 1.001)
	var z := clampf((p.y + half() + BEYOND) / CELL, 0.0, _hn - 1.001)
	var i := int(z) * _hn + int(x)
	var fx := x - int(x)
	var fz := z - int(z)
	if fx + fz <= 1.0:
		return _heights[i] + (_heights[i + 1] - _heights[i]) * fx + (_heights[i + _hn] - _heights[i]) * fz
	return _heights[i + _hn + 1] + (_heights[i + _hn] - _heights[i + _hn + 1]) * (1.0 - fx) + (_heights[i + 1] - _heights[i + _hn + 1]) * (1.0 - fz)


func _measure_heights() -> void:
	_hn = int((size + BEYOND * 2.0) / CELL) + 1
	var rows: Array = []
	rows.resize(_hn)
	var from := -half() - BEYOND
	var task := WorkerThreadPool.add_group_task(func(iz: int) -> void:
		var row := PackedFloat32Array()
		for ix in _hn:
			row.append(_raw_height(Vector2(from + ix * CELL, from + iz * CELL)))
		rows[iz] = row, _hn, -1, true)
	WorkerThreadPool.wait_for_group_task_completion(task)
	for r: PackedFloat32Array in rows:
		_heights.append_array(r)


func _raw_height(p: Vector2) -> float:
	var d := to_water(p)
	if d <= 0.0:
		return maxf(-4.0, d * 0.22)
	# A flat beach, then gently rolling land.
	var inland := smoothstep(4.0, 45.0, d)
	var h := minf(d, 12.0) * 0.09 + inland * (1.6 + _noise.get_noise_2dv(p) * 2.4)
	for hill: Dictionary in hills:
		var k := p.distance_to(Vector2(float(hill["x"]), float(hill["z"]))) / float(hill["r"])
		if k < 1.0:
			h += float(hill["h"]) * (1.0 - k * k) ** 2 * inland
	return h


func patch(p: Vector2) -> float:
	## 0..1, for the patches of colour in the grass.
	return _noise.get_noise_2dv(p * 3.0) * 0.5 + 0.5


func sand(p: Vector2) -> float:
	## 0 grass .. 1 sand: a strip along all the water, wide on the beaches of the sketch.
	var d := to_water(p) + _noise.get_noise_2dv(p * 6.0) * 3.0
	var wide := SHORE
	for s: Dictionary in sands:
		var k := p.distance_to(Vector2(float(s["x"]), float(s["z"]))) / float(s["r"])
		wide = maxf(wide, 17.0 * (1.0 - smoothstep(0.5, 1.15, k)))
	return 1.0 - smoothstep(wide - 1.5, wide + 2.5, d)


func can_build(p: Vector2) -> bool:
	var h := half() - 6.0
	return absf(p.x) < h and absf(p.y) < h and to_water(p) > SHORE


# --- Trees --------------------------------------------------------------------

func _plant(from_seed: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = from_seed
	for f: Dictionary in forests:
		var c := Vector2(float(f["x"]), float(f["z"]))
		var r := float(f["r"])
		var n := int(r / TREE_STEP)
		for iz in range(-n, n + 1):
			for ix in range(-n, n + 1):
				var p := c + Vector2(ix + rng.randf_range(-0.35, 0.35), iz + rng.randf_range(-0.35, 0.35)) * TREE_STEP
				# The edge of a wood is ragged; woods that overlap don't grow twice as thick.
				if p.distance_to(c) > r * rng.randf_range(0.8, 1.0) or not can_build(p) or _in_an_earlier(f, p):
					continue
				trees.append(p)
				tree_kinds.append(1 if (String(f.get("kind", "pine")) == "leafy") != (rng.randf() < 0.12) else 0)
	# And lone trees here and there in the open.
	for i in 170:
		var p := Vector2(rng.randf_range(-half(), half()), rng.randf_range(-half(), half()))
		if can_build(p) and p.distance_to(centre) > 22.0 and sand(p) < 0.1:
			trees.append(p)
			tree_kinds.append(int(rng.randf() < 0.7))
	tree_back.resize(trees.size())


func _in_an_earlier(f: Dictionary, p: Vector2) -> bool:
	for g: Dictionary in forests:
		if g == f:
			return false
		if p.distance_to(Vector2(float(g["x"]), float(g["z"]))) < float(g["r"]) * 0.9:
			return true
	return false


func trees_near(p: Vector2, r: float) -> int:
	var n := 0
	for i in trees.size():
		if tree_back[i] == 0.0 and trees[i].distance_squared_to(p) <= r * r:
			n += 1
	return n


func nearest_tree(p: Vector2, r: float) -> int:
	var best := -1
	var best_d := r * r
	for i in trees.size():
		var d := trees[i].distance_squared_to(p)
		if tree_back[i] == 0.0 and d <= best_d:
			best_d = d
			best = i
	return best
