class_name BattleRelief
extends RefCounted
## The lie of the land of a battle map: height, slopes, cliffs, the river with its fords and bridges,
## and forest. BattleTerrain adds what can be walked on and the ways through.

const DEEP_BED := -1.6
const FORD_BED := -0.35
const BANK := 2.5
const WATER_LEVEL := -0.15

var size := 80.0
var hills: Array[Dictionary] = []
var forests: Array[Dictionary] = []
var has_river := false
var river_z := 0.0
var river_hw := 3.5
## A bending river (0.1.24): its centre line [[x, z], ...] from west to east; empty = straight at river_z.
var river_pts: Array[Vector2] = []
## River crossings: fords (shallow, wade slowly) and bridges ("bridge": true; a narrow deck over
## deep water, walked at full speed). Both are listed here so routes and the AI treat them alike.
var fords: Array[Dictionary] = []
## Obstacles nobody walks through: rocks {x, z, r}, walls {points [[x, z], ...], thick}, huts {x, z, w, d, angle}.
var rocks: Array[Dictionary] = []
var walls: Array[Dictionary] = []
var huts: Array[Dictionary] = []
var _blocked := PackedByteArray()
var _open := PackedByteArray()
## Cells by the water (1): only there can a man be wading.
var _by_river := PackedByteArray()
## Cells to the nearest one that is not plain (open and gentle): 0 = not plain itself (see _build_room).
var _room := PackedByteArray()
## Cells a wood may reach into; elsewhere in_forest() needs no measuring.
var _wooded := PackedByteArray()
const DECK := 0.45
var forest_speed := 0.7
var ford_speed := 0.5
## Rolling ground: value noise, amplitude in m, feature size in m.
var noise_amp := 0.0
var noise_scale := 20.0
var noise_seed := 1
var noise_octaves := 3
## Domain warp in m (bends the noise so it looks less like blobs) and share of ridged noise (sharper crests).
var noise_warp := 0.0
var noise_ridged := 0.0
var plateaus: Array[Dictionary] = []
## Polylines [[x, z, half_width, height], ...] raised with a flat top (ramps, causeways, ridges).
var ridges: Array[Dictionary] = []
## Valleys: polylines [[x, z, floor_half_width], ...]; ground outside the floor rises by depth over "wall" m.
var valleys: Array[Dictionary] = []
## The sea lies south of this z, past the edge of the map (only to look at); the last metres before it are beach.
var sea := INF
const BEACH := 12.0
var max_slope := 1.1
## Routes take a straight shortcut only over ground gentler than this.
var route_steep := 0.5
## Nobody is given a place to stand on ground steeper than this (0.1.28, zé: men on the valley walls).
var stand_slope := 0.7
## Nav cost of steep ground: (1 / climb_mult) to this power (2 until 0.1.23; 3 keeps the AI off valley walls).
var climb_power := 3.0
## Cliffs (too steep) on the cache grid, and the nav grid for routing.
var _steep := PackedByteArray()
## Slope on the cache grid (river banks left at 0: the river rules handle them).
var _slopes := PackedFloat32Array()
## Climbing: speed falls from 1 at climb_from to climb_min at climb_to (rise over run).
var climb_from := 0.3
var climb_to := 2.2
var climb_min := 0.15
const NAV_STEP := 2.0
const FINE_NAV_STEP := 1.0
var nav_step := NAV_STEP
## Extra cost of a nav cell next to water, a cliff, a wall or the map edge.
const EDGE_WEIGHT := 1.6
var _nav: AStarGrid2D
var _nav_n := 0
var _route_cache: Dictionary = {}
## Height cache on a grid (built once), sampled bilinearly: height() is called very often.
const CACHE_STEP := 0.5
var _cache := PackedFloat32Array()
var _cache_n := 0


func read_land(map: Dictionary) -> void:
	## Rolling ground and everything raised over it, from a map's JSON.
	var noise: Dictionary = map.get("noise", {})
	noise_amp = float(noise.get("amp", 0.0))
	noise_scale = float(noise.get("scale", 20.0))
	noise_seed = int(noise.get("seed", 1))
	noise_octaves = int(noise.get("octaves", 3))
	noise_warp = float(noise.get("warp", 0.0))
	noise_ridged = float(noise.get("ridged", 0.0))
	for x: Dictionary in map.get("plateaus", []):
		plateaus.append(x)
	for x: Dictionary in map.get("ridges", []):
		ridges.append(x)
		_ridge_box(x)
	for x: Dictionary in map.get("valleys", []):
		valleys.append(x)
	sea = float(map.get("sea", INF))


func _build_cache() -> void:
	_cache_n = int(size / CACHE_STEP) + 1
	_cache.resize(_cache_n * _cache_n)
	var h0 := -half()
	var n := _cache_n
	_cache = _by_rows(n, func(iz: int) -> PackedFloat32Array:
		var row := PackedFloat32Array()
		row.resize(n)
		for ix in n:
			row[ix] = raw_height(Vector2(h0 + ix * CACHE_STEP, h0 + iz * CACHE_STEP))
		return row)


static func _by_rows(n: int, row_of: Callable) -> PackedFloat32Array:
	## A grid worked out row by row on every processor core (0.1.28: a big map took 7 s to make).
	var rows: Array = []
	rows.resize(n)
	var task := WorkerThreadPool.add_group_task(func(iz: int) -> void: rows[iz] = row_of.call(iz), n, -1, true)
	WorkerThreadPool.wait_for_group_task_completion(task)
	var out := PackedFloat32Array()
	for r: PackedFloat32Array in rows:
		out.append_array(r)
	return out


func _smooth_cache(passes: int) -> void:
	## Blur the height grid (1 m box, separable) so slopes have no little steps or creases
	## where men get caught (zé, 2026-12-08).
	var n := _cache_n
	for _p in passes:
		for axis in 2:
			var src := _cache
			_cache = _by_rows(n, func(iz: int) -> PackedFloat32Array:
				var row := PackedFloat32Array()
				row.resize(n)
				var stride := 1 if axis == 0 else n
				for ix in n:
					var at := ix if axis == 0 else iz
					var from := maxi(at - 2, 0)
					var to := mini(at + 2, n - 1)
					var i := iz * n + ix + (from - at) * stride
					var sum := 0.0
					for k in to - from + 1:
						sum += src[i]
						i += stride
					row[ix] = sum / (to - from + 1)
				return row)


func _components(value: int) -> Array:
	## Connected groups (4-neighbour) of cells whose _steep equals value: [[cell indices], ...].
	var n := _cache_n
	var seen := PackedByteArray()
	seen.resize(n * n)
	var out: Array = []
	for start in n * n:
		if seen[start] == 1 or _steep[start] != value:
			continue
		var comp := PackedInt32Array()
		var stack := PackedInt32Array([start])
		seen[start] = 1
		while not stack.is_empty():
			var i: int = stack[stack.size() - 1]
			stack.resize(stack.size() - 1)
			comp.append(i)
			var x := i % n
			for j in [i - 1 if x > 0 else -1, i + 1 if x < n - 1 else -1, i - n, i + n]:
				if j >= 0 and j < n * n and seen[j] == 0 and _steep[j] == value:
					seen[j] = 1
					stack.append(j)
		out.append(comp)
	return out


func height(p: Vector2) -> float:
	## Where men stand: the ground, or the deck of a bridge over the water.
	var h := ground_height(p)
	if has_river:
		var b := bridge_at(p)
		if b >= 0:
			var reach := river_hw + BANK
			var k := clampf(absf(p.y - river_center(p.x)) / reach, 0.0, 1.0)
			h = maxf(h, DECK + 0.35 * (1.0 - k * k))
	return h


func bridge_at(p: Vector2) -> int:
	## Index (in fords) of the bridge whose deck covers this point, or -1.
	if absf(p.y - river_center(p.x)) > river_hw + BANK:
		return -1
	for i in fords.size():
		var f: Dictionary = fords[i]
		if f.get("bridge", false) and absf(p.x - float(f["x"])) <= float(f["half_width"]) + 0.5:
			return i
	return -1


func ground_height(p: Vector2) -> float:
	## Ground height in m (cached grid, bilinear).
	if _cache_n == 0:
		return raw_height(p)
	var fx := clampf((p.x + half()) / CACHE_STEP, 0.0, _cache_n - 1.001)
	var fz := clampf((p.y + half()) / CACHE_STEP, 0.0, _cache_n - 1.001)
	var ix := int(fx)
	var iz := int(fz)
	var tx := fx - ix
	var tz := fz - iz
	var i := iz * _cache_n + ix
	var a := lerpf(_cache[i], _cache[i + 1], tx)
	var b := lerpf(_cache[i + _cache_n], _cache[i + _cache_n + 1], tx)
	return lerpf(a, b, tz)


func _hash(ix: int, iz: int) -> float:
	return fposmod(sin(ix * 127.1 + iz * 311.7 + noise_seed * 74.7) * 43758.5453, 1.0)


func _value_noise(p: Vector2) -> float:
	## Smooth noise in 0..1.
	var i := Vector2(floorf(p.x), floorf(p.y))
	var f := p - i
	var u := f * f * (Vector2(3, 3) - 2.0 * f)
	var ix := int(i.x)
	var iz := int(i.y)
	var a := lerpf(_hash(ix, iz), _hash(ix + 1, iz), u.x)
	var b := lerpf(_hash(ix, iz + 1), _hash(ix + 1, iz + 1), u.x)
	return lerpf(a, b, u.y)


func half() -> float:
	return size * 0.5


func _level_ground() -> Array[Dictionary]:
	## Places where the rolling ground is made even (BattleWalls: under a fort).
	return []


func raw_height(p: Vector2) -> float:
	var h := 0.0
	if noise_amp > 0.0:
		var q := p / noise_scale
		if noise_warp > 0.0:
			var w := noise_warp / noise_scale
			q += Vector2(_value_noise(q * 0.7 + Vector2(31.7, 9.2)) - 0.5, _value_noise(q * 0.7 + Vector2(-4.1, 57.3)) - 0.5) * 2.0 * w
		var amp := 1.0
		var freq := 1.0
		var sum := 0.0
		for o in noise_octaves:
			var n := _value_noise(q * freq + Vector2(17.3 * o, 5.1 * o))
			if noise_ridged > 0.0:
				n = lerpf(n, 1.0 - absf(2.0 * n - 1.0), noise_ridged)
			sum += amp * n
			amp *= 0.5
			freq *= 2.07
		h += noise_amp * sum
	for f in _level_ground():
		h = lerpf(float(f.get("h", 1.0)), h, smoothstep(float(f["r"]), float(f["r"]) + float(f.get("edge", 10)), p.distance_to(Vector2(f["x"], f["z"]))))
	for hill in hills:
		var r: float = hill["r"]
		var d := p.distance_to(Vector2(hill["x"], hill["z"]))
		if d < r:
			h += float(hill["h"]) * (0.5 + 0.5 * cos(PI * d / r))
	var raised := 0.0
	for pl in plateaus:
		var d := p.distance_to(Vector2(pl["x"], pl["z"]))
		var edge := float(pl.get("edge", 6))
		raised = maxf(raised, float(pl["h"]) * (1.0 - smoothstep(float(pl["r"]), float(pl["r"]) + edge, d)))
	for rd in ridges:
		if not _ridge_box(rd).has_point(p):
			continue
		var near := _polyline_near(p, rd["points"])
		var hw: float = near[2]
		var soft := float(rd.get("soft", 0.5))
		raised = maxf(raised, float(near[3]) * (1.0 - smoothstep(hw * (1.0 - soft), hw, float(near[0]))))
	h += raised
	for v in valleys:
		var near := _polyline_near(p, v["points"])
		var floor_hw: float = near[2]
		var up := smoothstep(floor_hw, floor_hw + float(v.get("wall", 8)), float(near[0]))
		h += float(v.get("depth", 10)) * up
		# Rough high ground above the walls: broken hills instead of a flat table.
		var rough := float(v.get("rough", 0.0))
		if rough > 0.0 and up > 0.0:
			var q := p / 14.0 + Vector2(91.0, 13.0)
			var n := 1.0 - absf(2.0 * _value_noise(q) - 1.0)
			n += 0.5 * _value_noise(q * 2.3)
			h += rough * up * smoothstep(0.0, 1.0, (float(near[0]) - floor_hw) / 30.0) * n
	if p.y > sea - BEACH:
		h = lerpf(h, 0.05, smoothstep(sea - BEACH, sea, p.y))
	if has_river:
		var dz := absf(p.y - river_center(p.x))
		if dz < river_hw + BANK:
			var t := 1.0 - smoothstep(river_hw, river_hw + BANK, dz)
			var bed := lerpf(DEEP_BED, FORD_BED, ford_factor(p.x))
			h = lerpf(h, bed, t)
	return h


static func _ridge_box(rd: Dictionary) -> Rect2:
	## The ground a ridge can raise (worked out once): everywhere else it adds nothing.
	if not rd.has("_box"):
		var pts: Array = rd["points"]
		var box := Rect2(Vector2(pts[0][0], pts[0][1]), Vector2.ZERO)
		var hw := 0.0
		for q: Array in pts:
			box = box.expand(Vector2(q[0], q[1]))
			hw = maxf(hw, float(q[2]))
		rd["_box"] = box.grow(hw + 0.01)
	return rd["_box"]


static func _polyline_near(p: Vector2, pts: Array) -> Array:
	## [distance, t along the line, width there, height there] for a polyline of [x, z, width, (height)].
	var best := [INF, 0.0, 0.0, 0.0]
	for i in pts.size() - 1:
		var a: Array = pts[i]
		var b: Array = pts[i + 1]
		var pa := Vector2(a[0], a[1])
		var pb := Vector2(b[0], b[1])
		var ab := pb - pa
		var t := clampf((p - pa).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
		var d := p.distance_to(pa + ab * t)
		if d < float(best[0]):
			best = [d, t, lerpf(float(a[2]), float(b[2]), t),
				lerpf(float(a[3]) if a.size() > 3 else 0.0, float(b[3]) if b.size() > 3 else 0.0, t)]
	return best


func _build_steep() -> void:
	## Mark cache cells whose slope is above max_slope as cliffs.
	_steep.resize(_cache_n * _cache_n)
	_steep.fill(0)
	_slopes.resize(_cache_n * _cache_n)
	_slopes.fill(0.0)
	for iz in range(1, _cache_n - 1):
		for ix in range(1, _cache_n - 1):
			var i := iz * _cache_n + ix
			# River banks are steep but the river rules (deep water, fords) already decide where to cross.
			if has_river and absf(-half() + iz * CACHE_STEP - river_center(-half() + ix * CACHE_STEP)) < river_hw + BANK + CACHE_STEP:
				continue
			var gx := (_cache[i + 1] - _cache[i - 1]) / (2.0 * CACHE_STEP)
			var gz := (_cache[i + _cache_n] - _cache[i - _cache_n]) / (2.0 * CACHE_STEP)
			_slopes[i] = sqrt(gx * gx + gz * gz)
			if gx * gx + gz * gz > max_slope * max_slope:
				_steep[i] = 1


func slope(p: Vector2) -> float:
	## Steepness (rise over run) at a point.
	var e := CACHE_STEP
	var gx := (height(p + Vector2(e, 0)) - height(p - Vector2(e, 0))) / (2.0 * e)
	var gz := (height(p + Vector2(0, e)) - height(p - Vector2(0, e))) / (2.0 * e)
	return sqrt(gx * gx + gz * gz)


func slope_at(p: Vector2) -> float:
	## Fast slope from the grid (for movement every step).
	if _slopes.is_empty():
		return 0.0
	var ix := clampi(roundi((p.x + half()) / CACHE_STEP), 0, _cache_n - 1)
	var iz := clampi(roundi((p.y + half()) / CACHE_STEP), 0, _cache_n - 1)
	return _slopes[iz * _cache_n + ix]


func climb_mult(p: Vector2) -> float:
	## Steep ground is slow to go up or down.
	var steep := slope_at(p)
	return 1.0 if steep <= climb_from else lerpf(1.0, climb_min, smoothstep(climb_from, climb_to, steep))


func is_cliff(p: Vector2) -> bool:
	if _steep.is_empty():
		return false
	var ix := clampi(roundi((p.x + half()) / CACHE_STEP), 0, _cache_n - 1)
	var iz := clampi(roundi((p.y + half()) / CACHE_STEP), 0, _cache_n - 1)
	return _steep[iz * _cache_n + ix] == 1


func ford_factor(x: float) -> float:
	## 1 inside a ford, 0 away from every ford, smooth at the sides.
	var best := 0.0
	for f in fords:
		if f.get("bridge", false):
			continue
		var hw: float = f["half_width"]
		best = maxf(best, 1.0 - smoothstep(hw, hw + 1.5, absf(x - float(f["x"]))))
	return best


func _beside_river(p: Vector2) -> bool:
	## False only where the water is well away.
	var ix := int((p.x + size * 0.5) / CACHE_STEP + 0.5)
	var iz := int((p.y + size * 0.5) / CACHE_STEP + 0.5)
	return _by_river.is_empty() or ix < 1 or iz < 1 or ix >= _cache_n - 1 or iz >= _cache_n - 1 or _by_river[iz * _cache_n + ix] == 1


func in_river(p: Vector2) -> bool:
	## In the water: the channel, or the drowned foot of a bank where the water stands over the
	## ground (zé, 2026-12-09: men stood in the water beside the end of a bridge).
	if not has_river or not _beside_river(p):
		return false
	var dz := absf(p.y - river_center(p.x))
	if dz < river_hw:
		return true
	return dz < river_hw + BANK and ground_height(p) < WATER_LEVEL - 0.05


func ford_at(x: float, margin := 0.5) -> int:
	## Index of the ford that covers this x, or -1.
	for i in fords.size():
		# A bridge has railings: nobody stands past its deck.
		var m := 0.0 if fords[i].get("bridge", false) else margin
		if absf(x - float(fords[i]["x"])) <= float(fords[i]["half_width"]) + m:
			return i
	return -1


func is_deep(p: Vector2) -> bool:
	return in_river(p) and ford_at(p.x) < 0


func is_ford(p: Vector2) -> bool:
	## Wading: in the water at a ford (not on a bridge).
	if not in_river(p):
		return false
	var i := ford_at(p.x)
	return i >= 0 and not fords[i].get("bridge", false)


func is_bridge(p: Vector2) -> bool:
	return in_river(p) and bridge_at(p) >= 0


func in_bounds(p: Vector2) -> bool:
	return absf(p.x) <= half() and absf(p.y) <= half()


func _build_wooded() -> void:
	_wooded.resize(_cache_n * _cache_n)
	_wooded.fill(0)
	for f in forests:
		var c := (Vector2(f["x"], f["z"]) + Vector2.ONE * half()) / CACHE_STEP
		var r := float(f["r"]) / CACHE_STEP + 1.0
		for iz in range(maxi(0, floori(c.y - r)), mini(_cache_n - 1, ceili(c.y + r)) + 1):
			for ix in range(maxi(0, floori(c.x - r)), mini(_cache_n - 1, ceili(c.x + r)) + 1):
				if Vector2(ix, iz).distance_squared_to(c) <= r * r:
					_wooded[iz * _cache_n + ix] = 1


func in_forest(p: Vector2) -> bool:
	if not _wooded.is_empty() and in_bounds(p):
		var ix := int((p.x + size * 0.5) / CACHE_STEP + 0.5)
		var iz := int((p.y + size * 0.5) / CACHE_STEP + 0.5)
		if _wooded[iz * _cache_n + ix] == 0:
			return false
	for f in forests:
		if p.distance_to(Vector2(f["x"], f["z"])) < float(f["r"]):
			return true
	return false


func clamp_to_map(p: Vector2, margin := 1.0) -> Vector2:
	var h := half() - margin
	return Vector2(clampf(p.x, -h, h), clampf(p.y, -h, h))


func bank_side(p: Vector2) -> float:
	return 1.0 if p.y >= river_center(p.x) else -1.0


func river_center(x: float) -> float:
	## z of the river's middle at this x (a smooth curve through river_pts, Catmull-Rom).
	var n := river_pts.size()
	if n == 0:
		return river_z
	if n == 1 or x <= river_pts[0].x:
		return river_pts[0].y
	if x >= river_pts[n - 1].x:
		return river_pts[n - 1].y
	var i := 0
	while i < n - 2 and x > river_pts[i + 1].x:
		i += 1
	var p1 := river_pts[i]
	var p2 := river_pts[i + 1]
	var p0 := river_pts[i - 1] if i > 0 else p1 - (p2 - p1)
	var p3 := river_pts[i + 2] if i + 2 < n else p2 + (p2 - p1)
	var t := (x - p1.x) / maxf(p2.x - p1.x, 0.001)
	var t2 := t * t
	var t3 := t2 * t
	return 0.5 * (2.0 * p1.y + (-p0.y + p2.y) * t + (2.0 * p0.y - 5.0 * p1.y + 4.0 * p2.y - p3.y) * t2 + (-p0.y + 3.0 * p1.y - 3.0 * p2.y + p3.y) * t3)
