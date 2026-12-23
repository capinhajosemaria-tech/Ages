class_name BattleBuilt
extends Node3D
## What men have built on a battle map, and its great boulders: bridges, huts, walls, palisades and the
## fort. Each blocks exactly the ground it blocks in the rules. Models come from blender/battle_pieces.py.

const DIR := "battle/"
## Length (m) of a model that is set side by side along a line, and how thick it was made.
const PIECES := {"wall": ["field_wall", 2.0, 0.9], "palisade": ["palisade", 2.0, 0.0], "stone_wall": ["fort_wall", 3.0, 1.2], "gate": ["gate", 5.0, 1.2]}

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
		_wall(w)
	for h: Dictionary in t.huts:
		_hut(h, worn)
	for path: String in _sets:
		add_child(Painted.many(path, _sets[path]))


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
	var level := kind in ["stone_wall", "gate"]
	var thick: float = float(w.get("thick", 0.9)) / piece[2] if piece[2] > 0.0 else 1.0
	var pts: Array = w["points"]
	for i in pts.size() - 1:
		var a := Vector2(pts[i][0], pts[i][1])
		var b := Vector2(pts[i + 1][0], pts[i + 1][1])
		var ground := minf(terrain.ground_height(a), terrain.ground_height(b))
		var n := 1 if kind == "gate" else maxi(1, roundi(a.distance_to(b) / float(piece[1])))
		var side := (b - a).normalized().orthogonal() * thick
		for k in n:
			var p := a.lerp(b, float(k) / n)
			var q := a.lerp(b, float(k + 1) / n)
			var hp := ground if level else terrain.ground_height(p)
			var hq := ground if level else terrain.ground_height(q)
			var along := Vector3(q.x - p.x, hq - hp, q.y - p.y) / float(piece[1])
			_put(DIR + String(piece[0]), Transform3D(_slanted(Vector3(side.x, 0, side.y), along), Vector3((p.x + q.x) * 0.5, (hp + hq) * 0.5, (p.y + q.y) * 0.5)))


func _hut(h: Dictionary, worn: WornMap) -> void:
	var c := Vector2(h["x"], h["z"])
	var size := Vector2(float(h.get("w", 4)), float(h.get("d", 3)))
	var angle := deg_to_rad(float(h.get("angle", 0)))
	var hall: bool = h.get("stone", false)
	var made := Vector2(9, 6) if hall else Vector2(4.5, 3.2)
	_put(DIR + ("hall" if hall else "hut"), Transform3D(Basis(Vector3.UP, -angle) * Basis.from_scale(Vector3(size.x / made.x, 1, size.y / made.y)),
		Vector3(c.x, terrain.ground_height(c), c.y)))
	worn.yard(c, size + Vector2(3.0, 3.6), angle)
