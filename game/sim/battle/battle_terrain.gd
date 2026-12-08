class_name BattleTerrain
extends RefCounted
## Battle map as pure rules: height, forest, river with fords, speed, simple routing.
## Points are Vector2(x, z) on the ground; +z is south (the player's side in the test map).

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
var fords: Array[Dictionary] = []
var forest_speed := 0.7
var ford_speed := 0.5
## Rolling ground: value noise, amplitude in m, feature size in m.
var noise_amp := 0.0
var noise_scale := 20.0
var noise_seed := 1
## Height cache on a grid (built once), sampled bilinearly: height() is called very often.
const CACHE_STEP := 0.5
var _cache := PackedFloat32Array()
var _cache_n := 0


static func from_dict(map: Dictionary, rules: Dictionary) -> BattleTerrain:
	var t := BattleTerrain.new()
	t.size = float(map.get("size", 80))
	for h: Dictionary in map.get("hills", []):
		t.hills.append(h)
	for f: Dictionary in map.get("forests", []):
		t.forests.append(f)
	var river: Dictionary = map.get("river", {})
	if not river.is_empty():
		t.has_river = true
		t.river_z = float(river.get("z", 0))
		t.river_hw = float(river.get("half_width", 3.5))
		for f: Dictionary in river.get("fords", []):
			t.fords.append(f)
	t.forest_speed = float(rules.get("forest_speed", 0.7))
	t.ford_speed = float(rules.get("ford_speed", 0.5))
	var noise: Dictionary = map.get("noise", {})
	t.noise_amp = float(noise.get("amp", 0.0))
	t.noise_scale = float(noise.get("scale", 20.0))
	t.noise_seed = int(noise.get("seed", 1))
	t._build_cache()
	return t


func _build_cache() -> void:
	_cache_n = int(size / CACHE_STEP) + 1
	_cache.resize(_cache_n * _cache_n)
	var h0 := -half()
	for iz in _cache_n:
		for ix in _cache_n:
			_cache[iz * _cache_n + ix] = raw_height(Vector2(h0 + ix * CACHE_STEP, h0 + iz * CACHE_STEP))


func height(p: Vector2) -> float:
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


func raw_height(p: Vector2) -> float:
	var h := 0.0
	if noise_amp > 0.0:
		var q := p / noise_scale
		h += noise_amp * (_value_noise(q) + 0.5 * _value_noise(q * 2.13 + Vector2(17.3, 5.1)) + 0.25 * _value_noise(q * 4.7 + Vector2(3.7, 41.0)))
	for hill in hills:
		var r: float = hill["r"]
		var d := p.distance_to(Vector2(hill["x"], hill["z"]))
		if d < r:
			h += float(hill["h"]) * (0.5 + 0.5 * cos(PI * d / r))
	if has_river:
		var dz := absf(p.y - river_z)
		if dz < river_hw + BANK:
			var t := 1.0 - smoothstep(river_hw, river_hw + BANK, dz)
			var bed := lerpf(DEEP_BED, FORD_BED, ford_factor(p.x))
			h = lerpf(h, bed, t)
	return h


func ford_factor(x: float) -> float:
	## 1 inside a ford, 0 away from every ford, smooth at the sides.
	var best := 0.0
	for f in fords:
		var hw: float = f["half_width"]
		best = maxf(best, 1.0 - smoothstep(hw, hw + 1.5, absf(x - float(f["x"]))))
	return best


func in_river(p: Vector2) -> bool:
	return has_river and absf(p.y - river_z) < river_hw


func ford_at(x: float, margin := 0.5) -> int:
	## Index of the ford that covers this x, or -1.
	for i in fords.size():
		if absf(x - float(fords[i]["x"])) <= float(fords[i]["half_width"]) + margin:
			return i
	return -1


func is_deep(p: Vector2) -> bool:
	return in_river(p) and ford_at(p.x) < 0


func is_ford(p: Vector2) -> bool:
	return in_river(p) and ford_at(p.x) >= 0


func in_bounds(p: Vector2) -> bool:
	return absf(p.x) <= half() and absf(p.y) <= half()


func walkable(p: Vector2) -> bool:
	return in_bounds(p) and not is_deep(p)


func in_forest(p: Vector2) -> bool:
	for f in forests:
		if p.distance_to(Vector2(f["x"], f["z"])) < float(f["r"]):
			return true
	return false


func speed_mult(p: Vector2, forest_expert := false) -> float:
	var m := 1.0
	if in_forest(p) and not forest_expert:
		m *= forest_speed
	if is_ford(p):
		m *= ford_speed
	return m


func clamp_to_map(p: Vector2, margin := 1.0) -> Vector2:
	var h := half() - margin
	return Vector2(clampf(p.x, -h, h), clampf(p.y, -h, h))


func bank_side(p: Vector2) -> float:
	return 1.0 if p.y >= river_z else -1.0


func out_of_deep(p: Vector2, ref: Vector2) -> Vector2:
	## A deep-water point moved to the bank on ref's side.
	if not is_deep(p):
		return p
	return Vector2(p.x, river_z + bank_side(ref) * (river_hw + 1.0))


func route(from: Vector2, to: Vector2) -> Array[Vector2]:
	## Waypoints from -> to that cross the river only at a ford. Last point is the goal.
	var out: Array[Vector2] = []
	if not has_river:
		out.append(to)
		return out
	to = out_of_deep(to, from)
	if in_river(from) or bank_side(from) == bank_side(to):
		out.append(to)
		return out
	var t := (river_z - from.y) / (to.y - from.y)
	var cx := lerpf(from.x, to.x, t)
	if ford_at(cx, -1.0) >= 0:
		out.append(to)
		return out
	var side := bank_side(from)
	var best_cost := INF
	var a := Vector2.ZERO
	var b := Vector2.ZERO
	for f in fords:
		var fx: float = f["x"]
		var pa := Vector2(fx, river_z + side * (river_hw + 1.5))
		var pb := Vector2(fx, river_z - side * (river_hw + 1.5))
		var cost := from.distance_to(pa) + pa.distance_to(pb) + pb.distance_to(to)
		if cost < best_cost:
			best_cost = cost
			a = pa
			b = pb
	if best_cost == INF:
		out.append(from)
		return out
	out.append(a)
	out.append(b)
	out.append(to)
	return out
