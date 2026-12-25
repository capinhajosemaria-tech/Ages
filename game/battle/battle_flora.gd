class_name BattleFlora
extends Node3D
## What grows on a battle map: the woods of the rules, and lone trees, grass, flowers and stones that are
## only to look at. Smaller and thinner than in the village, so the men stay easy to see.

const SQUARE := 24.0
## Beyond this the plain model of a tree is drawn.
const NEAR := 45.0
const GRASS_REACH := 75.0
## Trees past the edge of the map vanish this close in front of the camera, or they would stand in the way.
const CLEAR := 34.0

var terrain: BattleTerrain
## The trees that shed their leaves: [place, how many, radius].
var litter: Array = []
var _worn: WornMap
## [kind, square] -> places.
var _sets: Dictionary = {}
var _beyond: Array[MultiMeshInstance3D] = []
var _rng := RandomNumberGenerator.new()
## [the full model, the plain one] of every piece of wood; plants that vanish far away; pieces of grass.
var _trees: Array = []
var _small: Array[MultiMeshInstance3D] = []
var _grown: Array[MultiMeshInstance3D] = []
var _grass_made := 1.0
var _falling: MultiMeshInstance3D


func build(t: BattleTerrain, grass: Array, worn: WornMap) -> void:
	terrain = t
	_worn = worn
	_rng.seed = 11
	_plant_woods()
	_plant_open()
	_plant_banks()
	_plant_beyond()
	_stand()
	_falling = Plants.falling(litter, func(p: Vector2) -> float: return BattleScenery.land_height(terrain, p))
	add_child(_falling)
	for k in 2:
		for spots: PackedFloat32Array in grass[k]:
			_grass(["grass", "grass_tall"][k], spots)
	_grass_made = grass[2]
	Graphics.follow(self)


func apply_quality() -> void:
	_falling.visible = Graphics.of("falling_leaves")
	var near := NEAR * float(Graphics.of("trees_near"))
	for pair: Array in _trees:
		(pair[0] as GeometryInstance3D).visibility_range_end = near
		(pair[1] as GeometryInstance3D).visibility_range_begin = near
	for mi in _small:
		mi.visibility_range_end = 90.0 * float(Graphics.of("small_far"))
	for mi in _beyond:
		mi.multimesh.visible_instance_count = ceili(mi.multimesh.instance_count * float(Graphics.of("woods_beyond")))
	var reach := GRASS_REACH * float(Graphics.of("grass_far"))
	Painted.set_for_all("reach", reach)
	for mi in _grown:
		mi.visibility_range_end = reach + SQUARE
		Graphics.thin(mi.multimesh, _grass_made)


func _put(kind: String, p: Vector2, lo: float, hi: float, sink := 0.0) -> void:
	var big := _rng.randf_range(lo, hi)
	var at := Vector3(p.x, BattleScenery.land_height(terrain, p) - sink, p.y)
	var wide := SQUARE if Plants.is_tree(kind) else SQUARE * 2.0
	var key := [kind, Vector2i((p / wide).floor())]
	(_sets.get_or_add(key, []) as Array).append(Transform3D(
		Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(big, big * _rng.randf_range(0.88, 1.12), big)), at))


func _tree(p: Vector2, leafy: bool) -> void:
	var kind := Plants.tree(leafy, _autumn(p), _rng.randf())
	_put(kind, p, 0.55, 0.82, 0.12)
	if Plants.sheds(kind) > 0.0:
		litter.append([p, Plants.sheds(kind), 3.9])


func _autumn(p: Vector2) -> float:
	## How far the season is on in this part of the map, 0..1.
	return terrain._value_noise(p / 27.0 + Vector2(12, 90))


func _free(p: Vector2) -> bool:
	return terrain.walkable(p) and not terrain.in_river(p) and _worn.at(p).g < 0.1 and _worn.at(p).r < 0.1


func _plant_woods() -> void:
	for f in terrain.forests:
		var r: float = f["r"]
		var c := Vector2(f["x"], f["z"])
		var x := -r
		while x <= r:
			var z := -r
			while z <= r:
				var p := c + Vector2(x + _rng.randf_range(-1.1, 1.1), z + _rng.randf_range(-1.1, 1.1))
				z += 3.2
				if p.distance_to(c) > r - 0.4 or not _free(p):
					continue
				# One kind of tree leads in each part of a wood.
				_tree(p, terrain._value_noise(p / 11.0 + Vector2(3, 8)) + _rng.randf_range(-0.2, 0.2) > 0.55)
				if _rng.randf() < 0.7:
					_put("fern", p + Vector2.from_angle(_rng.randf() * TAU) * 1.5, 0.7, 1.2)
				if _rng.randf() < 0.08:
					_put(Plants.bush(_autumn(p), _rng.randf()), p + Vector2.from_angle(_rng.randf() * TAU) * 1.6, 0.5, 0.9)
			x += 3.2


func _plant_open() -> void:
	## Lone trees, flowers and stones on open ground; boulders at the foot of steep slopes.
	var h := terrain.half() - 1.0
	for i in int(terrain.size * terrain.size / 9.0):
		var p := Vector2(_rng.randf_range(-h, h), _rng.randf_range(-h, h))
		var r := _rng.randf()
		if terrain.in_river(p) or terrain.is_blocked(p) or terrain.on_walk(p) or _worn.at(p).g > 0.1 or _worn.at(p).r > 0.1 or BattleScenery.sand(terrain, p) > 0.3:
			continue
		var steep := terrain.slope(p)
		if steep > 0.8:
			if steep > 1.0 or terrain.is_cliff(p):
				continue
			if r < 0.12:
				_put(["rock_0", "rock_1", "rock_1"][_rng.randi() % 3], p, 0.5, 1.1, 0.25)
			elif r < 0.2:
				_put(Plants.bush(_autumn(p), _rng.randf()), p, 0.5, 0.9)
		elif terrain.in_forest(p):
			continue
		elif r < 0.010 and steep < 0.4:
			_tree(p, _rng.randf() < 0.6)
		elif r < 0.018:
			_put("rock_1", p, 0.5, 1.0, 0.1)
		elif r < 0.03:
			_put(Plants.bush(_autumn(p), _rng.randf()), p, 0.5, 0.85)
		elif r < 0.05:
			_put("fern", p, 0.5, 0.8)
		elif r < 0.45 and terrain._value_noise(p / 8.0 + Vector2(200, 60)) > 0.66:
			_put(["flower_white", "flower_yellow", "flower_violet"][int(terrain._value_noise(p / 25.0) * 9.0) % 3], p, 0.7, 1.1)


func _plant_banks() -> void:
	if not terrain.has_river:
		return
	var x := -terrain.half()
	while x < terrain.half():
		for side: float in [-1.0, 1.0]:
			var p := Vector2(x, terrain.river_center(x) + side * (terrain.river_hw + _rng.randf_range(0.9, 2.6)))
			if terrain.ford_factor(x) > 0.05 or _worn.at(p).r > 0.05:
				if _rng.randf() < 0.5:
					_put("pebbles", p, 0.6, 1.3)
			elif terrain._value_noise(Vector2(x / 7.0, side * 9.0)) > 0.5:
				for k in 2:
					_put("reeds", p + Vector2(_rng.randf_range(-0.6, 0.6), _rng.randf_range(-0.5, 0.3)), 0.6, 1.0)
			elif _rng.randf() < 0.3:
				_put(["rock_1", "pebbles"][_rng.randi() % 2], p, 0.5, 1.2, 0.08)
		x += 0.9


func _plant_beyond() -> void:
	## Woods on the land past the edge, the plain models only.
	var sets := {}
	var h := terrain.half()
	var ring := h + BattleScenery.BEYOND * 0.85
	for i in int((ring * ring - h * h) * 4.0 / 95.0):
		var p := Vector2(_rng.randf_range(-ring, ring), _rng.randf_range(-ring, ring))
		if maxf(absf(p.x), absf(p.y)) < h + 5.0 or BattleScenery.sand(terrain, p) > 0.1 or terrain._value_noise(p / 21.0 + Vector2(77, 5)) < 0.42:
			continue
		var big := _rng.randf_range(0.7, 1.1)
		var key := [Plants.tree(terrain._value_noise(p / 17.0) > 0.55, _autumn(p), _rng.randf()), Vector2i((p / (SQUARE * 1.5)).floor())]
		(sets.get_or_add(key, []) as Array).append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * big),
			Vector3(p.x, BattleScenery.land_height(terrain, p) - 0.15, p.y)))
	for key: Array in sets:
		var mi := Painted.many("nature/%s_far" % key[0], sets[key], true)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		_beyond.append(mi)


func _process(_delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var ahead := -cam.global_basis.z
	for mi in _beyond:
		mi.visible = ahead.dot(mi.get_aabb().get_center() - cam.global_position) > CLEAR


func _stand() -> void:
	for key: Array in _sets:
		var kind: String = key[0]
		var mi := Painted.many("nature/" + kind, _sets[key], true)
		add_child(mi)
		if Plants.is_tree(kind):
			var far := Painted.many("nature/" + kind + "_far", _sets[key], true)
			add_child(far)
			_trees.append([mi, far])
		elif not (kind.begins_with("rock") or kind.begins_with("bush")):
			_small.append(mi)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _grass(kind: String, spots: PackedFloat32Array) -> void:
	if spots.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = Painted.mesh("nature/" + kind, true)
	mm.instance_count = int(spots.size() / 12.0)
	mm.buffer = spots
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	_grown.append(mi)


# --- Grass, worked out beforehand on every core -----------------------------------

static func prepare_grass(t: BattleTerrain) -> Array:
	## [low tufts, high tufts, share made]; tufts are one buffer of transforms per square of the map.
	var n := ceili(t.size / SQUARE)
	var per := float(Graphics.of("grass"))
	var made := BattleScenery._on_all_cores(n * n, func(q: int) -> Array: return _tufts(t, q, n, int(SQUARE * SQUARE * per)))
	return [made.map(func(m: Array) -> PackedFloat32Array: return m[0]), made.map(func(m: Array) -> PackedFloat32Array: return m[1]), per]


static func _tufts(t: BattleTerrain, q: int, n: int, each: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = 900 + q
	var from := Vector2(q % n, int(q / float(n))) * SQUARE - Vector2.ONE * t.half()
	var low := PackedFloat32Array()
	var high := PackedFloat32Array()
	for i in each:
		var p := from + Vector2(rng.randf(), rng.randf()) * SQUARE
		var turn := rng.randf() * TAU
		var lush := t._value_noise(p / 9.0 + Vector2(50, 0))
		var big := (0.45 + 0.45 * lush) * rng.randf_range(0.8, 1.2)
		if maxf(p.x, p.y) > t.half() or t.is_blocked(p) or BattleScenery.meadow(t, p) < 0.4:
			continue
		var c := cos(turn) * big
		var s := sin(turn) * big
		var tuft := PackedFloat32Array([c, 0, s, p.x, 0, big, 0, t.ground_height(p) - 0.03, -s, 0, c, p.y])
		if lush > 0.72 and rng.randf() < 0.18:
			high.append_array(tuft)
		else:
			low.append_array(tuft)
	return [low, high]
