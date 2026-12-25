class_name CityFlora
extends Node3D
## What grows on the land of the village: the trees of the rules, and grass, flowers, bushes, reeds and
## rocks that are only to look at. All in squares, so what is out of sight or far away costs little.

const SQUARE := 45.0
const GRASS_SQUARE := 24.0
## Metres from the village's centre within which grass grows.
const GRASS_FAR := 300.0
## Beyond this the plain model of a tree is drawn.
const NEAR := 120.0
const GRASS_REACH := 120.0

var map: CityMap
var _ground: CityGround
## Square -> the trees standing in it when it was last drawn, and its nodes.
var _woods: Dictionary = {}
var _squares: Dictionary = {}
## Square -> what grows in it besides trees.
var _small: Dictionary = {}
var _fog: CityFog
## Pieces of grass, and the share of all the tufts they were made with.
var _grass: Array[MultiMeshInstance3D] = []
var _grass_made := 1.0
var _falling: MultiMeshInstance3D


func build(m: CityMap, ground: CityGround) -> void:
	map = m
	_ground = ground
	for i in map.trees.size():
		var s := Vector2i((map.trees[i] / SQUARE).floor())
		var here: Array = _squares.get_or_add(s, [])
		here.append(i)
	refresh_trees()
	_plant_small()
	_plant_grass()
	_falling = Plants.falling(_shed(), map.height)
	add_child(_falling)
	Graphics.follow(self)


func apply_quality() -> void:
	_falling.visible = Graphics.of("falling_leaves")
	for s: Vector2i in _woods:
		_tree_reach(_woods[s]["nodes"])
	for s: Vector2i in _small:
		for mi: MultiMeshInstance3D in _small[s]:
			mi.visibility_range_end = float(mi.get_meta("far")) * float(Graphics.of("small_far"))
	var reach := GRASS_REACH * float(Graphics.of("grass_far"))
	Painted.set_for_all("reach", reach)
	for mi in _grass:
		mi.visibility_range_end = reach + GRASS_SQUARE
		Graphics.thin(mi.multimesh, _grass_made)


static func _tree_reach(nodes: Array) -> void:
	## nodes: the full model and the plain one, by turns.
	var reach := NEAR * float(Graphics.of("trees_near"))
	for i in nodes.size():
		if i % 2 == 0:
			(nodes[i] as GeometryInstance3D).visibility_range_end = reach
		else:
			(nodes[i] as GeometryInstance3D).visibility_range_begin = reach


static func chance(i: int, salt: float) -> float:
	return fposmod(sin(i * 12.9898 + salt) * 43758.5453, 1.0)


func autumn(p: Vector2) -> float:
	## How far the season is on in this part of the land, 0..1.
	return map.patch(p * 0.55 + Vector2(-140, 60))


func kind_of(i: int) -> String:
	## The model of a tree of the rules. Where the season is far on, leafy trees stand among the pines.
	var a := autumn(map.trees[i])
	return Plants.tree(map.tree_kinds[i] == 1 or chance(i, 5.3) < (a - 0.44) * 1.7, a, chance(i, 3.1))


func _shed() -> Array:
	## The trees that lose their leaves: [place, how many, radius].
	var out: Array = []
	for i in map.trees.size():
		var many := Plants.sheds(kind_of(i))
		if many > 0.0:
			out.append([map.trees[i], many, 5.2])
	return out


func litter() -> ImageTexture:
	return Plants.litter_map(_shed(), map.size)


func _spot(p: Vector2, turn: float, big: Vector3, sink := 0.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, turn).scaled(big), Vector3(p.x, map.height(p) - sink, p.y))


func refresh_trees() -> void:
	## Redraws only the squares where a tree was felled or grew back.
	for s: Vector2i in _squares:
		var up := PackedInt32Array()
		for i: int in _squares[s]:
			if map.tree_back[i] == 0.0:
				up.append(i)
		if _woods.has(s) and _woods[s]["up"] == up:
			continue
		if _woods.has(s):
			for n: Node in _woods[s]["nodes"]:
				n.queue_free()
		var kinds := {}
		for i in up:
			var kind := kind_of(i)
			if not kinds.has(kind):
				kinds[kind] = []
			var big := 0.66 + 0.66 * chance(i, 0.0)
			(kinds[kind] as Array).append(_spot(map.trees[i], i * 2.4, Vector3(big, big * (0.92 + 0.2 * chance(i, 7.0)), big), 0.1))
		var nodes: Array = []
		for kind: String in kinds:
			nodes.append_array([_many("nature/" + kind, kinds[kind]), _many("nature/" + kind + "_far", kinds[kind])])
		_tree_reach(nodes)
		_woods[s] = {"up": up, "nodes": nodes}
		_show_square(s, nodes)


func show_known(fog: CityFog) -> void:
	## What stands wholly in the unknown is not drawn: the mist lies over it.
	_fog = fog
	for s: Vector2i in _woods:
		_show_square(s, _woods[s]["nodes"])
	for s: Vector2i in _small:
		_show_square(s, _small[s])


func _show_square(s: Vector2i, nodes: Array) -> void:
	if _fog == null:
		return
	var area := Rect2(Vector2(s) * SQUARE, Vector2.ONE * SQUARE)
	var some := _fog.any_seen(area.grow(CityFog.CELL * 2.0))
	for n: GeometryInstance3D in nodes:
		n.visible = some


func _many(path: String, spots: Array) -> MultiMeshInstance3D:
	var mi := Painted.many(path, spots, true)
	add_child(mi)
	return mi


func _plant_small() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 71
	var sets := {}
	var put := func(kind: String, p: Vector2, lo: float, hi: float, sink := 0.0) -> void:
		var key := [kind, Vector2i((p / SQUARE).floor())]
		if not sets.has(key):
			sets[key] = []
		var big := rng.randf_range(lo, hi)
		(sets[key] as Array).append(_spot(p, rng.randf() * TAU, Vector3(big, big * rng.randf_range(0.85, 1.15), big), sink))
	var h := map.half()
	for i in 15000:
		var p := Vector2(rng.randf_range(-h, h), rng.randf_range(-h, h))
		var d := map.to_water(p)
		if d < -1.6:
			continue
		var sand := map.sand(p)
		var wood := _ground.wood(p)
		var patch := map.patch(p * 2.3 + Vector2(300, 90))
		var r := rng.randf()
		if d < 0.6:
			if map.patch(p * 1.7) > 0.52 and r < 0.75:
				for k in 3:
					put.call("reeds", p + Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1)), 0.7, 1.15)
			elif r > 0.9:
				put.call("rock_1", p, 0.6, 1.6, 0.1)
		elif sand > 0.5:
			if sand < 0.85 and r > 0.45:
				for k in 2:
					put.call("grass_dry", p + Vector2(rng.randf_range(-1.1, 1.1), rng.randf_range(-1.1, 1.1)), 0.7, 1.25)
			elif r < 0.17:
				put.call("pebbles", p, 0.7, 1.6)
			elif r > 0.93 and d < 9.0:
				put.call("shells", p, 0.8, 1.3)
			elif r > 0.912 and d < 11.0:
				put.call("driftwood", p, 0.8, 1.5, 0.05)
			elif r < 0.225:
				put.call("rock_%d" % rng.randi_range(0, 1), p, 0.5, 1.0, 0.1)
		elif wood > 0.5:
			if r < 0.4:
				put.call("fern", p, 0.8, 1.5)
			elif r < 0.5:
				put.call(Plants.bush(autumn(p), rng.randf()), p, 0.7, 1.3)
			elif r < 0.52:
				put.call("rock_%d" % rng.randi_range(0, 2), p, 0.5, 0.9, 0.15)
			elif r < 0.528:
				put.call("boulder_%d" % rng.randi_range(0, 1), p, 0.6, 1.1, 0.3)
			elif r < 0.543:
				put.call("fallen_log", p, 0.9, 1.4)
		elif patch > 0.55 and r < 0.75:
			for k in 2:
				put.call(["flower_white", "flower_yellow", "flower_violet"][int(map.patch(p * 0.7) * 11.0 + rng.randf() * 0.4) % 3], p + Vector2(rng.randf_range(-1.3, 1.3), rng.randf_range(-1.3, 1.3)), 0.8, 1.4)
		elif r > 0.94:
			var a := autumn(p)
			put.call(Plants.bush(a, rng.randf()), p, 0.7, 1.35)
			if rng.randf() < 0.6:
				put.call(Plants.bush(a, rng.randf()), p + Vector2(rng.randf_range(-1.2, 1.2), rng.randf_range(-1.2, 1.2)), 0.6, 1.0)
		elif r > 0.918:
			put.call("fern", p, 0.6, 1.0)
		elif r > 0.905:
			put.call("rock_%d" % [0, 0, 1, 1, 1, 2][rng.randi_range(0, 5)], p, 0.5, 1.2, 0.15)
		elif r > 0.8985:
			put.call("boulder_%d" % rng.randi_range(0, 1), p, 0.55, 1.05, 0.3)
			for k in 2:
				put.call(Plants.bush(autumn(p), rng.randf()), p + Vector2.from_angle(rng.randf() * TAU) * 2.3, 0.6, 1.1)
	for key: Array in sets:
		var kind: String = key[0]
		var mi := _many("nature/" + kind, sets[key])
		var large: bool = kind.begins_with("bush") or kind.begins_with("rock") or kind.begins_with("boulder") or kind == "fallen_log"
		(_small.get_or_add(key[1], []) as Array).append(mi)
		mi.set_meta("far", 260.0 if large else 130.0)
		if not large:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _plant_grass() -> void:
	## Thousands of tufts; where they may not grow (sand, woods, roads, yards) the shader hides them.
	_grass_made = Graphics.of("grass")
	var per := 1.15 * _grass_made
	var n := int(map.size / GRASS_SQUARE)
	var each := int(GRASS_SQUARE * GRASS_SQUARE * per)
	var made: Array = []
	made.resize(n * n)
	var task := WorkerThreadPool.add_group_task(func(q: int) -> void: made[q] = _tufts(q, n, each), n * n, -1, true)
	WorkerThreadPool.wait_for_group_task_completion(task)
	for q in n * n:
		for k in 2:
			var spots: PackedFloat32Array = made[q][k]
			if spots.is_empty():
				continue
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = Painted.mesh("nature/" + ["grass", "grass_tall"][k], true)
			mm.instance_count = int(spots.size() / 12.0)
			mm.buffer = spots
			var mi := MultiMeshInstance3D.new()
			mi.multimesh = mm
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mi)
			_grass.append(mi)


func _tufts(q: int, n: int, each: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = 900 + q
	var from := Vector2(q % n, int(q / float(n))) * GRASS_SQUARE - Vector2.ONE * map.half()
	# Grass is only grown near the village; the far land is bare and in the mist.
	if from.distance_to(map.centre) > GRASS_FAR:
		return [PackedFloat32Array(), PackedFloat32Array()]
	var low := PackedFloat32Array()
	var high := PackedFloat32Array()
	for i in each:
		var p := from + Vector2(rng.randf(), rng.randf()) * GRASS_SQUARE
		var turn := rng.randf() * TAU
		var lush := map.patch(p * 1.9 + Vector2(50, 0))
		var big := (0.7 + 0.75 * lush) * rng.randf_range(0.8, 1.2)
		if _ground.meadow(p) < 0.4:
			continue
		var c := cos(turn) * big
		var s := sin(turn) * big
		var tuft := PackedFloat32Array([c, 0, s, p.x, 0, big, 0, map.height(p) - 0.03, -s, 0, c, p.y])
		if lush > 0.6 and rng.randf() < 0.3:
			high.append_array(tuft)
		else:
			low.append_array(tuft)
	return [low, high]
