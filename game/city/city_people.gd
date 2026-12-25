class_name CityPeople
extends Node3D
## The people of the village going about their day: along the roads from their huts to the camps, into
## the trees and home again when it gets dark; and the warriors by the war camp. Only to look at: the
## rules (CitySim) count people, they do not know where each one stands.

const PACE := 1.45
## More than this many are not drawn, however big the village grows.
const MOST := 70
const SCOUT := Color(0.85, 0.6, 0.2)
const ARMY := Color(0.22, 0.4, 0.85)
const LOOKS := ["villager_man", "villager_woman"]
## How dark (0..1, Hearth.lamp) it is when people go home.
const BEDTIME := 0.6

var sim: CitySim
var folk: Array[Dictionary] = []
var _ground: CityGround
var _men: Men
var _ways := AStar2D.new()
var _ways_key := ""
var _stands: Dictionary = {}
var _doors: Dictionary = {}
var _last := 0.0
var _scouting := {"turn": 0.0, "walk": 0.0, "step": 0.0}
var _rng := RandomNumberGenerator.new()


func setup(city: CitySim, ground: CityGround) -> void:
	name = "People"
	sim = city
	_ground = ground
	_last = sim.time
	_rng.seed = 23
	_men = Men.new()
	add_child(_men)


func refresh() -> void:
	## Once a frame, after the rules have moved on.
	var dt := clampf(sim.time - _last, 0.0, 1.0)
	_last = sim.time
	_lay_ways()
	var n := clampi(sim.people - sim.warriors(), 0, MOST)
	while folk.size() > n:
		folk.pop_back()
	while folk.size() < n:
		folk.append(_born(folk.size()))
	_men.begin()
	for v in folk:
		_live(v, dt)
		if not v["inside"]:
			_men.place(v["look"], ARMY, _on_ground(v["at"]), v["turn"], v["big"], Men.doing(v["step"], v["walk"], 0.0, v["bend"], 0.0, 0.0, false))
	_warriors(dt)
	_scout(dt)
	_men.show_all()


# --- Ways -----------------------------------------------------------------------

func _lay_ways() -> void:
	## Roads and doors as one net to walk on, made again when either changed.
	var key := str(sim.roads.points, sim.roads.links, sim.buildings.map(func(b: CityBuilding) -> int: return b.id if b.done() else -b.id))
	if key == _ways_key:
		return
	_ways_key = key
	_ways.clear()
	_stands.clear()
	_doors.clear()
	for i in sim.roads.points.size():
		_ways.add_point(i, sim.roads.points[i])
	for l in sim.roads.links:
		_ways.connect_points(l.x, l.y)
	var next := sim.roads.points.size()
	var on_link := {}
	for b in sim.buildings:
		_stands[b.id] = CityGround.stand(sim.map, b) + 0.03
		var near := sim.roads.nearest(b.door())
		if near.is_empty():
			continue
		var l: Vector2i = near["link"]
		_ways.add_point(next, near["at"])
		_ways.add_point(next + 1, b.door() + b.front() * 0.4)
		_ways.connect_points(next, next + 1)
		for other: int in [l.x, l.y] + (on_link.get(l, []) as Array):
			_ways.connect_points(next, other)
		(on_link.get_or_add(l, []) as Array).append(next)
		_doors[b.id] = next + 1
		next += 2


func way_between(a: Vector2, b: Vector2) -> PackedVector2Array:
	## Along the roads where that is not a great detour, else straight over the grass.
	if _ways.get_point_count() == 0:
		return PackedVector2Array([b])
	var out := _ways.get_point_path(_ways.get_closest_point(a), _ways.get_closest_point(b))
	var long := 0.0
	for i in range(1, out.size()):
		long += out[i].distance_to(out[i - 1])
	if out.is_empty() or long > a.distance_to(b) * 2.5 + 20.0:
		return PackedVector2Array([b])
	out.append(b)
	return out


# --- One of them -----------------------------------------------------------------

func _born(i: int) -> Dictionary:
	var b := sim.buildings[_rng.randi() % sim.buildings.size()]
	return {"look": LOOKS[i % 2], "big": _rng.randf_range(0.90, 1.03) * (0.95 if i % 2 == 1 else 1.0), "at": b.door() + b.front() * _rng.randf_range(0.5, 2.0),
		"turn": _rng.randf() * TAU, "step": _rng.randf(), "walk": 0.0, "bend": 0.0, "side": _rng.randf_range(-0.7, 0.7),
		"path": PackedVector2Array(), "wait": _rng.randf_range(0.0, 7.0), "inside": false, "goal": "", "work": false}


func _live(v: Dictionary, dt: float) -> void:
	var path: PackedVector2Array = v["path"]
	if path.is_empty():
		v["walk"] = move_toward(v["walk"], 0.0, dt * 4.0)
		v["step"] = fposmod(float(v["step"]) + dt * 0.12, 1.0)
		v["wait"] = float(v["wait"]) - dt
		v["bend"] = maxf(0.0, sin(float(v["wait"]) * 1.7)) * 0.7 if v["work"] else move_toward(v["bend"], 0.0, dt * 2.0)
		if float(v["wait"]) <= 0.0:
			_choose(v)
		return
	v["inside"] = false
	v["bend"] = 0.0
	var at: Vector2 = v["at"]
	var to: Vector2 = path[0]
	# Everybody keeps to his own side of the road.
	if path.size() > 1:
		to += (path[1] - path[0]).normalized().orthogonal() * float(v["side"])
	var left := at.distance_to(to)
	var go := PACE * dt
	if left <= go + 0.05:
		at = to
		path.remove_at(0)
		v["path"] = path
		if path.is_empty():
			_arrive(v)
	else:
		var d := (to - at) / left
		at += d * go
		v["turn"] = lerp_angle(v["turn"], atan2(-d.x, -d.y), clampf(dt * 7.0, 0.0, 1.0))
	v["at"] = at
	v["walk"] = move_toward(v["walk"], 1.0, dt * 4.0)
	v["step"] = fposmod(float(v["step"]) + dt * PACE / 1.5, 1.0)


func _choose(v: Dictionary) -> void:
	## Where to next: home at night, by day to work, to the trees round it, to the chief or home.
	var huts := sim.buildings.filter(func(b: CityBuilding) -> bool: return b.done() and int(b.kind.get("houses", 0)) > 0)
	var work := sim.buildings.filter(func(b: CityBuilding) -> bool: return b.done() and int(b.kind.get("houses", 0)) == 0)
	var night := Hearth.lamp > BEDTIME
	if night and v["inside"]:
		v["wait"] = _rng.randf_range(5.0, 25.0)
		return
	var to: CityBuilding = sim.buildings[0]
	var luck := _rng.randf()
	v["goal"] = "yard"
	if not huts.is_empty() and (luck < 0.35 or night):
		to = huts[_rng.randi() % huts.size()]
		v["goal"] = "home"
	elif not work.is_empty() and luck < 0.9:
		to = work[_rng.randi() % work.size()]
		if float(to.kind.get("reach", 0)) > 0.0 and luck > 0.55:
			v["goal"] = "trees"
	if v["look"] == "villager_load":
		v["look"] = "villager_man"
	elif v["look"] == "villager_man" and v["work"] and v["goal"] != "trees" and _rng.randf() < 0.7:
		# Back from the woods with something to burn.
		v["look"] = "villager_load"
	v["work"] = false
	var spot := to.door() + to.front() * 0.3
	if v["goal"] == "yard":
		spot = to.door() + to.front() * _rng.randf_range(0.6, 1.8) + to.front().orthogonal() * _rng.randf_range(-2.0, 2.0)
	var path := way_between(v["at"], spot)
	if v["goal"] == "trees":
		path.append(_tree_near(to))
	v["path"] = path


func _tree_near(b: CityBuilding) -> Vector2:
	var best := b.door() + b.front() * 3.0
	for k in 40:
		var i := _rng.randi() % maxi(1, sim.map.trees.size())
		if i < sim.map.trees.size() and sim.map.tree_back[i] == 0.0 and sim.map.trees[i].distance_to(b.at) < float(b.kind["reach"]):
			return sim.map.trees[i] + (b.at - sim.map.trees[i]).normalized() * 1.1
	return best


func _arrive(v: Dictionary) -> void:
	v["wait"] = _rng.randf_range(4.0, 14.0)
	v["work"] = v["goal"] == "trees" or (v["goal"] == "yard" and _rng.randf() < 0.4)
	v["inside"] = v["goal"] == "home"


func _on_ground(p: Vector2) -> Vector3:
	var y := _ground.height(p)
	for b in sim.buildings:
		if b.at.distance_squared_to(p) < 150.0:
			var q := (p - b.at).rotated(-b.angle).abs() - b.size() * 0.5
			# Up the little slope of the yard (CityGround._raise_mounds).
			y = maxf(y, lerpf(float(_stands.get(b.id, y)), y, clampf(maxf(q.x, q.y) / 1.8, 0.0, 1.0)))
	return Vector3(p.x, y, p.y)


func _warriors(_dt: float) -> void:
	## Each group stands by the war camp's yard (or the chief's hut without one).
	var camp := sim.buildings[0]
	for b in sim.buildings:
		if b.kind.has("trains") and b.done():
			camp = b
			break
	for i in sim.groups.size():
		var look := String(sim.groups[i]["unit"])
		for k in int(sim.groups[i]["size"]):
			var spot := camp.at + Vector2((i - 1) * 3.0 + (k % 2) * 1.0 - 0.5, -camp.size().y * 0.5 + 2.2 + int(k / 2.0) * 1.1).rotated(camp.angle)
			_men.place(look if Men.has(look) else "spear_warrior", ARMY, _on_ground(spot), -camp.angle + 0.25 * sin(i * 3.1 + k * 1.7), 0.96 + 0.017 * ((i * 5 + k * 3) % 7),
				Men.doing(sim.time * 0.12 + k * 0.23, 0.0, 0.0, 0.0, 0.0, 0.0, false))


func _scout(dt: float) -> void:
	## The player's scout, a hunter in a yellow cloak who runs where he is sent.
	var v := _scouting
	var on := sim.scout.moving and dt > 0.0
	if on:
		var d := sim.scout.to - sim.scout.at
		v["turn"] = lerp_angle(v["turn"], atan2(-d.x, -d.y), clampf(dt * 8.0, 0.0, 1.0))
	if dt > 0.0:
		v["walk"] = move_toward(v["walk"], 1.0 if on else 0.0, dt * 4.0)
	v["step"] = fposmod(float(v["step"]) + dt * (sim.scout.speed / 3.2 if on else 0.12), 1.0)
	_men.place("hunter", SCOUT, _on_ground(sim.scout.at), v["turn"], 1.031, Men.doing(v["step"], v["walk"], 0.0, 0.0, 0.0, 0.0, false))
