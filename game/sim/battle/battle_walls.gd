class_name BattleWalls
extends BattleRelief
## Walls men can stand on (0.2.4, zé). A rampart is a thick wall drawn along its outer edge, walked so
## that the fort lies on the left of the map's right-hand turn: inward is the direction turned by
## Vector2.orthogonal(). Behind its parapet runs a walk, a ledge keeps men from stepping off it, and
## stairs lead down inside. The whole fort stays one flat map: the walk is ground that lies higher.
## Gates are pieces of wall that can be opened, shut and broken. BattleTerrain does the ways through.

const PARAPET := 0.8
const LEDGE := 0.6
## What a spot is: ordinary ground, the walk on a wall, or stairs (STAIRS + index in stairs).
const GROUND := 0
const WALK := 1
const STAIRS := 2

## {points: [Vector2], width, height, length}
var ramparts: Array[Dictionary] = []
## {top: Vector2, down: Vector2 (the way down), length, half, height}
var stairs: Array[Dictionary] = []
## {a, b, mid: Vector2, out: Vector2 (away from the fort), hp, open}
var gates: Array[Dictionary] = []
## Ground made level for a fort: [{x, z, r, edge, h}].
var flats: Array[Dictionary] = []
var _zone := PackedByteArray()


func read_walls(map: Dictionary) -> void:
	for r: Dictionary in map.get("ramparts", []):
		var pts: Array[Vector2] = []
		for q: Array in r["points"]:
			pts.append(Vector2(q[0], q[1]))
		var length := 0.0
		for i in pts.size() - 1:
			length += pts[i].distance_to(pts[i + 1])
		var ramp := {"points": pts, "width": float(r.get("width", 3.6)), "height": float(r.get("height", 3.4)), "length": length}
		ramparts.append(ramp)
		walls.append({"type": "rampart", "points": r["points"], "thick": PARAPET * 2.0})
		for s: Dictionary in r.get("stairs", []):
			var at := along_wall(ramp, float(s["at"]))
			stairs.append({"top": (at[0] as Vector2) + (at[1] as Vector2) * _depth(ramp), "down": at[1],
				"length": float(s.get("length", 7)), "half": float(s.get("width", 2.8)) * 0.5, "height": ramp["height"]})
	for w in walls:
		if String(w.get("type", "")) != "gate":
			continue
		var a := Vector2(w["points"][0][0], w["points"][0][1])
		var b := Vector2(w["points"][1][0], w["points"][1][1])
		var out := (b - a).normalized().orthogonal()
		var middle := Vector2.ZERO
		var n := 0
		for r in ramparts:
			for q: Vector2 in r["points"]:
				middle += q
				n += 1
		if n > 0 and out.dot((a + b) * 0.5 - middle / n) < 0.0:
			out = -out
		gates.append({"a": a, "b": b, "mid": (a + b) * 0.5, "out": out, "hp": float(w.get("hp", 0)), "open": false})


static func _depth(r: Dictionary) -> float:
	## From the outer edge to the end of the walk.
	return PARAPET + 0.2 + float(r["width"])


static func along_wall(r: Dictionary, s: float) -> Array:
	## [the point s metres along the outer edge, the way inward there].
	var pts: Array[Vector2] = r["points"]
	for i in pts.size() - 1:
		var d := pts[i].distance_to(pts[i + 1])
		if s <= d or i == pts.size() - 2:
			var dir := (pts[i + 1] - pts[i]) / d
			return [pts[i] + dir * clampf(s, 0.0, d), dir.orthogonal()]
		s -= d
	return [pts[0], Vector2.ZERO]


static func on_wall(r: Dictionary, p: Vector2) -> Array:
	## [distance from the outer edge (negative outside), metres along it, past an end of the wall].
	var pts: Array[Vector2] = r["points"]
	var best := INF
	var out := [INF, 0.0, false]
	var run := 0.0
	for i in pts.size() - 1:
		var ab := pts[i + 1] - pts[i]
		var l := ab.length()
		var t := (p - pts[i]).dot(ab) / (l * l)
		var k := clampf(t, 0.0, 1.0)
		var d := p.distance_to(pts[i] + ab * k)
		if d < best - 0.0001:
			best = d
			var inside := (p - pts[i]).dot((ab / l).orthogonal()) >= 0.0
			out = [d if inside else -d, run + l * k, (i == 0 and t < 0.0) or (i == pts.size() - 2 and t > 1.0)]
		run += l
	return out


func _build_walks() -> void:
	## Marks the walks and stairs on the cache grid, and the ledges and sides nobody steps over.
	if ramparts.is_empty():
		return
	var n := _cache_n
	_zone.resize(n * n)
	_zone.fill(GROUND)
	var h0 := -half()
	for r in ramparts:
		var deep := _depth(r)
		var pts: Array[Vector2] = r["points"]
		var box := Rect2(pts[0], Vector2.ZERO)
		for q in pts:
			box = box.expand(q)
		box = box.grow(1.0)
		for iz in range(maxi(0, floori((box.position.y - h0) / CACHE_STEP)), mini(n - 1, ceili((box.end.y - h0) / CACHE_STEP)) + 1):
			for ix in range(maxi(0, floori((box.position.x - h0) / CACHE_STEP)), mini(n - 1, ceili((box.end.x - h0) / CACHE_STEP)) + 1):
				var w := on_wall(r, Vector2(h0 + ix * CACHE_STEP, h0 + iz * CACHE_STEP))
				var d: float = w[0]
				if w[2] or d < -PARAPET or d > deep + LEDGE:
					continue
				_zone[iz * n + ix] = WALK if d <= deep else GROUND
				var from_end := minf(float(w[1]), float(r["length"]) - float(w[1]))
				if d > deep or (d >= 0.0 and from_end < LEDGE):
					_blocked[iz * n + ix] = 1
	for k in stairs.size():
		var s := stairs[k]
		var down: Vector2 = s["down"]
		var side := down.orthogonal()
		var reach := float(s["length"]) + 2.0
		var from: Vector2 = s["top"]
		for iz in range(maxi(0, floori((from.y - reach - h0) / CACHE_STEP)), mini(n - 1, ceili((from.y + reach - h0) / CACHE_STEP)) + 1):
			for ix in range(maxi(0, floori((from.x - reach - h0) / CACHE_STEP)), mini(n - 1, ceili((from.x + reach - h0) / CACHE_STEP)) + 1):
				var q := Vector2(h0 + ix * CACHE_STEP, h0 + iz * CACHE_STEP) - from
				var d := q.dot(down)
				var across := absf(q.dot(side))
				if d <= 0.0 or d > float(s["length"]) or across > float(s["half"]) + LEDGE:
					continue
				var i := iz * n + ix
				_zone[i] = STAIRS + k
				_blocked[i] = 1 if across > float(s["half"]) else 0


func zone(p: Vector2) -> int:
	if _zone.is_empty():
		return GROUND
	var ix := clampi(roundi((p.x + half()) / CACHE_STEP), 0, _cache_n - 1)
	var iz := clampi(roundi((p.y + half()) / CACHE_STEP), 0, _cache_n - 1)
	return _zone[iz * _cache_n + ix]


func _level_ground() -> Array[Dictionary]:
	return flats


func on_walk(p: Vector2) -> bool:
	return zone(p) == WALK


func height(p: Vector2) -> float:
	var h := super(p)
	if _zone.is_empty():
		return h
	var z := zone(p)
	if z == WALK:
		return h + float(ramparts[0]["height"])
	if z >= STAIRS:
		var s := stairs[z - STAIRS]
		return h + float(s["height"]) * (1.0 - clampf((p - (s["top"] as Vector2)).dot(s["down"]) / float(s["length"]), 0.0, 1.0))
	return h


func wall_under(p: Vector2) -> Dictionary:
	## The rampart nearest to a point: {} when there is none.
	var best := {}
	var best_d := INF
	for r in ramparts:
		var d := absf(float(on_wall(r, p)[0]))
		if d < best_d:
			best_d = d
			best = r
	return best


func walk_spot(p: Vector2, shift := 0.0) -> Vector2:
	## The nearest place behind the parapet, shift metres further along the wall.
	var r := wall_under(p)
	if r.is_empty():
		return p
	var at := along_wall(r, clampf(float(on_wall(r, p)[1]) + shift, 1.5, float(r["length"]) - 1.5))
	return (at[0] as Vector2) + (at[1] as Vector2) * (PARAPET + 0.8)


func outward(p: Vector2) -> Vector2:
	## The way out over the parapet from a place on the walk.
	var r := wall_under(p)
	return -(along_wall(r, float(on_wall(r, p)[1]))[1] as Vector2)


func gate_at(p: Vector2, reach: float) -> int:
	## The gate within reach of a point, or -1.
	for i in gates.size():
		if gate_distance(i, p) <= reach:
			return i
	return -1


func gate_distance(i: int, p: Vector2) -> float:
	return p.distance_to(Geometry2D.get_closest_point_to_segment(p, gates[i]["a"], gates[i]["b"]))
