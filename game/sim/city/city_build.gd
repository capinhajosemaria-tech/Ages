class_name CityBuild
extends CityState
## Roads and houses: where they may stand, what they cost, and pulling them down.


func road_problem(a: Vector2, b: Vector2) -> String:
	if a.distance_to(b) < _r("road_min"):
		return "Too short"
	return _stretch_problem(a, b)


func _stretch_problem(a: Vector2, b: Vector2) -> String:
	var w := _r("road_width") * 0.5
	for i in int(a.distance_to(b) / 1.5) + 2:
		var p := a.move_toward(b, i * 1.5)
		if absf(p.x) > map.half() - 4.0 or absf(p.y) > map.half() - 4.0 or not fog.seen(p):
			return "Beyond the known land"
		if map.to_water(p) < w + 0.5:
			return "Roads can't cross water"
		for x in buildings:
			if x.holds(p):
				return "%s is in the way" % x.kind["name"]
	return ""


func build_road(a: Vector2, b: Vector2) -> String:
	var why := road_problem(a, b)
	return why if why != "" else _lay(PackedVector2Array([a, b]))


static func eased(drawn: PackedVector2Array) -> PackedVector2Array:
	## A way drawn by hand without its trembling: as few points as follow it within half a metre.
	if drawn.size() < 3:
		return drawn
	var far := 0
	var most := 0.5
	for i in range(1, drawn.size() - 1):
		var d := drawn[i].distance_to(Geometry2D.get_closest_point_to_segment(drawn[i], drawn[0], drawn[-1]))
		if d > most:
			most = d
			far = i
	if far == 0:
		return PackedVector2Array([drawn[0], drawn[-1]])
	var out := eased(drawn.slice(0, far + 1))
	out.resize(out.size() - 1)
	out.append_array(eased(drawn.slice(far)))
	return out


func path_problem(way: PackedVector2Array) -> String:
	## Why a road can't follow these points, "" when it can.
	var long := 0.0
	for i in range(1, way.size()):
		long += way[i].distance_to(way[i - 1])
	if long < _r("road_min"):
		return "Too short"
	for i in range(1, way.size()):
		var why := _stretch_problem(way[i - 1], way[i])
		if why != "":
			return why
	return ""


func build_path(way: PackedVector2Array) -> String:
	## A road along all these points, or none of it.
	var why := path_problem(way)
	return why if why != "" else _lay(way)


func _lay(way: PackedVector2Array) -> String:
	var laid := false
	for i in range(1, way.size()):
		if roads.add(way[i - 1], way[i]):
			laid = true
			_clear_trees_along(way[i - 1], way[i])
	if not laid:
		return "There is a road already"
	layout += 1
	refresh()
	return ""


func remove_road(link: Vector2i) -> void:
	roads.remove(link)
	layout += 1
	refresh()


func _clear_trees_along(a: Vector2, b: Vector2) -> void:
	for i in map.trees.size():
		if Geometry2D.get_closest_point_to_segment(map.trees[i], a, b).distance_to(map.trees[i]) < _r("road_width") * 0.5 + 1.0:
			map.tree_back[i] = INF
			trees_changed = true


func lot_at(id: String, p: Vector2, turn := 0) -> Dictionary:
	## Where a building would stand if placed at p: beside the nearest road, door to it; away from every
	## road just there, where it works at half. turn: eighths of a turn the player gave it.
	## {at, angle, road, why}; why is "" when it can be built there.
	var kind: Dictionary = kinds[id]
	var size := Vector2(float(kind["size"][0]), float(kind["size"][1]))
	var near := roads.nearest(p)
	var out := {"at": p, "angle": turn * TAU / 8.0, "road": false}
	if not near.is_empty() and near["d"] <= _r("lot_reach") + size.y * 0.5:
		var side: Vector2 = (near["dir"] as Vector2).orthogonal()
		if side.dot(p - near["at"]) < 0.0:
			side = -side
		# The door looks back at the road: front() is (0, -1) turned by the angle.
		out["angle"] = Vector2(0, -1).angle_to(-side) + turn * TAU / 8.0
		# How far it reaches towards the road, turned as it is.
		var deep := (absf(sin(turn * TAU / 8.0)) * size.x + absf(cos(turn * TAU / 8.0)) * size.y) * 0.5
		out["at"] = near["at"] + side * (_r("road_width") * 0.5 + _r("lot_gap") + deep)
		out["road"] = true
	elif kind.has("digs"):
		# Its cut face to the rock, its yard to the open.
		var rock := deposit_at(p, String(kind["digs"]))
		if not rock.is_empty():
			out["angle"] = Vector2(0, -1).angle_to(p - (rock["at"] as Vector2)) + turn * TAU / 8.0
	out["why"] = place_problem(id, out["at"], out["angle"])
	return out


func place_problem(id: String, at: Vector2, angle: float) -> String:
	var why := _room_problem(id, at, angle)
	return why if why != "" else missing(kinds[id]["cost"])


func _room_problem(id: String, at: Vector2, angle: float, but: CityBuilding = null) -> String:
	## Whether there is room for it there; but: a building that does not count.
	if but == null:
		if not opened(id):
			return "The elders must learn %s first" % techs[_keys[id]]["name"]
		var most := int(kinds[id].get("most", 99))
		if buildings.filter(func(x: CityBuilding) -> bool: return x.kind["id"] == id).size() >= most:
			return "One is enough" if most == 1 else "%d are enough" % most
	var b := CityBuilding.new()
	b.kind = kinds[id]
	b.at = at
	b.angle = angle
	var area := b.corners()
	for q in area:
		if not fog.seen(q):
			return "Beyond the known land"
		if not map.can_build(q):
			return "Too close to the water"
	for x in buildings:
		if x != but and not Geometry2D.intersect_polygons(area, x.corners(_r("lot_gap") * 0.5)).is_empty():
			return "%s is in the way" % x.kind["name"]
	for s in sites.list:
		if s["found"] and Geometry2D.is_point_in_polygon(s["at"], _grown(area, s["at"], 5.0)):
			return "%s is in the way" % s["name"]
	if kinds[id].has("digs"):
		var place_of := deposit_at(at, String(kinds[id]["digs"]))
		if place_of.is_empty():
			return "Build it beside a %s deposit" % kinds[id]["digs"]
		if buildings.filter(func(x: CityBuilding) -> bool: return x != but and x.kind.has("digs") and x.at.distance_to(place_of["at"]) <= _r("dig_reach")).size() >= int(_r("dig_most")):
			return "No more room at this deposit"
	var w := _r("road_width") * 0.5
	for l in roads.links:
		var a := roads.points[l.x]
		var side := (roads.points[l.y] - a).normalized()
		var n := side.orthogonal() * w
		var e := roads.points[l.y]
		if not Geometry2D.intersect_polygons(area, PackedVector2Array([a - n, a + n, e + n, e - n])).is_empty():
			return "A road is in the way"
	return ""


static func _grown(area: PackedVector2Array, near: Vector2, by: float) -> PackedVector2Array:
	## The lot with a margin on every side; only when near is close, as the many lots looked at mostly aren't.
	if area[0].distance_squared_to(near) > 900.0:
		return area
	return Geometry2D.offset_polygon(area, by)[0]


func deposit_at(p: Vector2, what: String) -> Dictionary:
	for s in sites.deposits(what):
		if p.distance_to(s["at"]) <= _r("dig_reach"):
			return s
	return {}


func place(id: String, p: Vector2, turn := 0) -> String:
	var lot := lot_at(id, p, turn)
	if lot["why"] != "":
		return lot["why"]
	_pay(kinds[id]["cost"])
	_raise(id, lot["at"], lot["angle"])
	refresh()
	return ""


func _raise(id: String, at: Vector2, angle: float) -> CityBuilding:
	var b := CityBuilding.new()
	b.id = _next_id
	_next_id += 1
	b.kind = kinds[id]
	b.at = at
	b.angle = angle
	buildings.append(b)
	layout += 1
	fog.reveal(at, BUILDING_KNOWN)
	var r := b.size().length() * 0.5 + 1.0
	for i in map.trees.size():
		if map.trees[i].distance_to(at) < r:
			map.tree_back[i] = INF
			trees_changed = true
	return b


func demolish(b: CityBuilding) -> String:
	if b.kind["id"] == "chief_hut":
		return "The Chieftain's Hut stays"
	if b.training > 0.0:
		return "Warriors are training here"
	_pay(b.kind["cost"], -_r("refund"))
	buildings.erase(b)
	layout += 1
	refresh()
	return ""


func turn(b: CityBuilding, by := 1) -> String:
	## Turns a house that stands, to the next eighth of a turn where there is room for it.
	for k in range(1, 8):
		var angle := b.angle + by * k * TAU / 8.0
		if _room_problem(b.kind["id"], b.at, angle, b) == "":
			b.angle = wrapf(angle, -PI, PI)
			layout += 1
			refresh()
			return ""
	return "No room to turn it"


func toggle_first(b: CityBuilding) -> void:
	b.first = not b.first
	refresh()


func toggle_work(b: CityBuilding) -> void:
	b.open = not b.open
	refresh()


func at_point(p: Vector2) -> CityBuilding:
	for b in buildings:
		if b.holds(p):
			return b
	return null


func refresh() -> void:
	## Works out again who is joined by road and who works where. The next layer knows how.
	pass
