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
	return t


func half() -> float:
	return size * 0.5


func height(p: Vector2) -> float:
	var h := 0.0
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
