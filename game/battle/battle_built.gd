class_name BattleBuilt
extends Node3D
## What men have built on a battle map, and its great boulders: bridges, huts, walls, palisades and the
## fort. Each blocks exactly the ground it blocks in the rules. Models come from blender/battle_pieces.py.

const DIR := "battle/"
## Length (m) of a model that is set side by side along a line, and how thick it was made.
const PIECES := {"wall": ["field_wall", 2.0, 0.9], "palisade": ["palisade", 2.0, 0.0]}

var terrain: BattleTerrain
## model -> places.
var _sets: Dictionary = {}


func build(t: BattleTerrain, worn: WornMap) -> void:
	terrain = t
	for f: Dictionary in t.fords:
		if f.get("bridge", false):
			_bridge(f, worn)
	for r: Dictionary in t.rocks:
		if String(r.get("type", "rock")) == "tower":
			_tower(r, worn)
		else:
			_boulder(r)
	for w: Dictionary in t.walls:
		if PIECES.has(String(w.get("type", "wall"))):
			_wall(w)  # (gates move: BattleEngines)
	for r in t.ramparts:
		_rampart(r)
	for s in t.stairs:
		_stairs(s, worn)
	for g in t.gates:
		worn.road((g["mid"] as Vector2) - (g["out"] as Vector2) * 14.0, (g["mid"] as Vector2) + (g["out"] as Vector2) * 16.0, 2.4)
	for h: Dictionary in t.huts:
		_hut(h, worn)
	for path: String in _sets:
		add_child(Painted.many(path, _sets[path]))
		for at: Transform3D in _sets[path]:
			Hearth.light_up(self, path, at)


func _put(path: String, at: Transform3D) -> void:
	(_sets.get_or_add(path, []) as Array).append(at)


func _bridge(f: Dictionary, worn: WornMap) -> void:
	var x := float(f["x"])
	var hw := float(f["half_width"]) + 0.3
	var reach := terrain.river_hw + BattleTerrain.BANK
	var middle := terrain.river_center(x)
	var deck := func(z: float) -> float: return terrain.height(Vector2(x, z))
	var z := middle - reach + 0.25
	while z < middle + reach:
		_put(DIR + "bridge_deck", Transform3D(_slanted(Vector3(hw, 0, 0), Vector3(0, float(deck.call(z + 0.25)) - float(deck.call(z - 0.25)), 0.5) * 2.0), Vector3(x, deck.call(z), z)))
		z += 0.5
	for side: float in [-1.0, 1.0]:
		var n := int(terrain.river_hw * 2.0 + 2.0)
		for i in n:
			var a := middle + (i - n * 0.5) * 1.0
			_put(DIR + "bridge_rail", Transform3D(_slanted(Vector3(1, 0, 0), Vector3(0, float(deck.call(a + 1.0)) - float(deck.call(a)), 1.0)),
				Vector3(x + side * hw, (float(deck.call(a)) + float(deck.call(a + 1.0))) * 0.5, a + 0.5)))
			if i % 2 == 0:
				_put(DIR + "bridge_post", Transform3D(Basis(Vector3.UP, a * 5.0), Vector3(x + side * hw, deck.call(a), a)))
		_put(DIR + "bridge_post", Transform3D(Basis(), Vector3(x + side * hw, deck.call(middle + n * 0.5), middle + n * 0.5)))
		# The road that leads to it, trodden into the grass.
		worn.road(Vector2(x, middle + side * (reach - 1.0)), Vector2(x, middle + side * (reach + 9.0)), minf(hw, 2.2))


static func _slanted(across: Vector3, along: Vector3) -> Basis:
	## Leans a piece so its two ends meet its neighbours', and keeps it upright.
	return Basis(across, Vector3.UP, along)


func _boulder(r: Dictionary) -> void:
	var c := Vector2(r["x"], r["z"])
	var big := float(r.get("r", 2.0))
	var turn := fposmod(c.x * 13.0 + c.y * 7.0, TAU)
	_put("nature/rock_2", Transform3D(Basis(Vector3.UP, turn).scaled(Vector3(big, big * 1.15, big) / 2.0), Vector3(c.x, terrain.ground_height(c) - 0.15, c.y)))
	var beside := c + Vector2.from_angle(turn * 2.0) * big * 0.5
	_put("nature/rock_0", Transform3D(Basis(Vector3.UP, turn * 3.0).scaled(Vector3(0.45, 0.8, 0.45) * big), Vector3(beside.x, terrain.ground_height(beside) - 0.1, beside.y)))


func _tower(r: Dictionary, worn: WornMap) -> void:
	var c := Vector2(r["x"], r["z"])
	var big := float(r.get("r", 3.2)) / 3.2
	_put(DIR + "tower", Transform3D(Basis().scaled(Vector3(big, 1, big)), Vector3(c.x, terrain.ground_height(c), c.y)))
	worn.yard(c, Vector2.ONE * float(r.get("r", 3.2)) * 2.4, 0.0)


func _wall(w: Dictionary) -> void:
	var kind := String(w.get("type", "wall"))
	var piece: Array = PIECES[kind]
	var thick: float = float(w.get("thick", 0.9)) / piece[2] if piece[2] > 0.0 else 1.0
	var pts: Array = w["points"]
	for i in pts.size() - 1:
		var a := Vector2(pts[i][0], pts[i][1])
		var b := Vector2(pts[i + 1][0], pts[i + 1][1])
		var n := maxi(1, roundi(a.distance_to(b) / float(piece[1])))
		var side := (b - a).normalized().orthogonal() * thick
		for k in n:
			var p := a.lerp(b, float(k) / n)
			var q := a.lerp(b, float(k + 1) / n)
			var hp := terrain.ground_height(p)
			var hq := terrain.ground_height(q)
			var along := Vector3(q.x - p.x, hq - hp, q.y - p.y) / float(piece[1])
			_put(DIR + String(piece[0]), Transform3D(_slanted(Vector3(side.x, 0, side.y), along), Vector3((p.x + q.x) * 0.5, (hp + hq) * 0.5, (p.y + q.y) * 0.5)))


func _rampart(r: Dictionary) -> void:
	## The thick wall, a low edge along the walk except where stairs come up, and its two ends.
	var pts: Array[Vector2] = r["points"]
	for i in pts.size() - 1:
		var a := pts[i]
		var b := pts[i + 1]
		var dir := (b - a).normalized()
		var inward := dir.orthogonal()
		var n := maxi(1, roundi(a.distance_to(b) / 3.0))
		var long := a.distance_to(b) / n
		# Neighbouring stretches overlap in the corners: a hair's difference in height keeps them from flickering.
		var lift := 0.02 * (i % 2) + terrain.ground_height((a + b) * 0.5)
		for k in n:
			var p := a + dir * long * (k + 0.5)
			_put(DIR + "rampart", Transform3D(_slanted(Vector3(inward.x, 0, inward.y), Vector3(dir.x, 0, dir.y) * long / 3.0), Vector3(p.x, lift, p.y)))
		# A banner outside and a brand on the yard side, every four stretches.
		for k in range(1, n, 4):
			var p := a + dir * long * (k + 0.5)
			var turn := _slanted(Vector3(inward.x, 0, inward.y), Vector3(dir.x, 0, dir.y))
			_put(DIR + "wall_banner", Transform3D(turn, Vector3(p.x - inward.x * 0.66, lift + 3.75, p.y - inward.y * 0.66)))
			var q := p + inward * 5.05
			if not terrain.on_walk(q + inward * 0.4) and not terrain.is_blocked(q + inward * 0.8):
				_put(DIR + "wall_torch", Transform3D(turn, Vector3(q.x, lift + 2.3, q.y)))
		for k in int(a.distance_to(b)):
			var p := a + dir * (k + 0.5) + inward * 4.85
			var open := false
			for s in terrain.stairs:
				var q := p - (s["top"] as Vector2)
				open = open or (absf(q.dot((s["down"] as Vector2).orthogonal())) < float(s["half"]) + 0.5 and absf(q.dot(s["down"])) < 1.0)
			# In a corner the edge ends where the next stretch begins.
			if not open and absf(float(BattleWalls.on_wall(r, p)[0]) - 4.85) < 0.3:
				_put(DIR + "rampart_kerb", Transform3D(_slanted(Vector3(inward.x, 0, inward.y), Vector3(dir.x, 0, dir.y)), Vector3(p.x, lift + 3.4, p.y)))
	for last: bool in [false, true]:
		var at := BattleWalls.along_wall(r, float(r["length"]) - 0.25 if last else 0.25)
		var inward: Vector2 = at[1]
		var p: Vector2 = (at[0] as Vector2) + inward * 2.2
		_put(DIR + "rampart_end", Transform3D(_slanted(Vector3(inward.y, 0, -inward.x), Vector3(inward.x, 0, inward.y)), Vector3(p.x, terrain.ground_height(p), p.y)))


func _stairs(s: Dictionary, worn: WornMap) -> void:
	var top: Vector2 = s["top"]
	var down: Vector2 = s["down"]
	var side := Vector3(down.x, 0, down.y).cross(Vector3.UP)
	_put(DIR + "stairs", Transform3D(Basis(Vector3(down.x, 0, down.y) * float(s["length"]) / 7.0, Vector3.UP * float(s["height"]) / 3.4, side * float(s["half"]) / 1.4),
		Vector3(top.x, terrain.ground_height(top), top.y)))
	worn.yard(top + down * (float(s["length"]) + 1.0), Vector2.ONE * 3.0, 0.0)


func _hut(h: Dictionary, worn: WornMap) -> void:
	var c := Vector2(h["x"], h["z"])
	var size := Vector2(float(h.get("w", 4)), float(h.get("d", 3)))
	var angle := deg_to_rad(float(h.get("angle", 0)))
	var hall: bool = h.get("stone", false)
	var made := Vector2(9, 6) if hall else Vector2(4.5, 3.2)
	_put(DIR + ("hall" if hall else "hut"), Transform3D(Basis(Vector3.UP, -angle) * Basis.from_scale(Vector3(size.x / made.x, 1, size.y / made.y)),
		Vector3(c.x, terrain.ground_height(c), c.y)))
	worn.yard(c, size + Vector2(3.0, 3.6), angle)
