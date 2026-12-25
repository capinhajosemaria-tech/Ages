class_name CityBuild
extends CityState
## Roads and houses: where they may stand, what they cost, and pulling them down.


func road_problem(a: Vector2, b: Vector2) -> String:
	if a.distance_to(b) < _r("road_min"):
		return "Too short"
	var w := _r("road_width") * 0.5
	for i in int(a.distance_to(b) / 1.5) + 2:
		var p := a.move_toward(b, i * 1.5)
		if absf(p.x) > map.half() - 4.0 or absf(p.y) > map.half() - 4.0:
			return "Beyond the known land"
		if map.to_water(p) < w + 0.5:
			return "Roads can't cross water"
		for x in buildings:
			if x.holds(p):
				return "%s is in the way" % x.kind["name"]
	return ""


func build_road(a: Vector2, b: Vector2) -> String:
	var why := road_problem(a, b)
	if why != "":
		return why
	if not roads.add(a, b):
		return "There is a road already"
	_clear_trees_along(a, b)
	refresh()
	return ""


func remove_road(link: Vector2i) -> void:
	roads.remove(link)
	refresh()


func _clear_trees_along(a: Vector2, b: Vector2) -> void:
	for i in map.trees.size():
		if Geometry2D.get_closest_point_to_segment(map.trees[i], a, b).distance_to(map.trees[i]) < _r("road_width") * 0.5 + 1.0:
			map.tree_back[i] = INF
			trees_changed = true


func lot_at(id: String, p: Vector2) -> Dictionary:
	## Where a building would stand if placed at p: beside the nearest road, door to it.
	## {at, angle, why}; why is "" when it can be built there. No road near: it stays at p.
	var kind: Dictionary = kinds[id]
	var depth := float(kind["size"][1])
	var near := roads.nearest(p)
	if near.is_empty() or near["d"] > _r("lot_reach") + depth * 0.5:
		return {"at": p, "angle": 0.0, "why": "Build beside a road"}
	var side: Vector2 = (near["dir"] as Vector2).orthogonal()
	if side.dot(p - near["at"]) < 0.0:
		side = -side
	var at: Vector2 = near["at"] + side * (_r("road_width") * 0.5 + _r("lot_gap") + depth * 0.5)
	# The door looks back at the road: front() is (0, -1) turned by the angle.
	var out := {"at": at, "angle": Vector2(0, -1).angle_to(-side)}
	out["why"] = place_problem(id, at, out["angle"])
	return out


func place_problem(id: String, at: Vector2, angle: float) -> String:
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
		if not Geometry2D.intersect_polygons(area, x.corners(_r("lot_gap") * 0.5)).is_empty():
			return "%s is in the way" % x.kind["name"]
	var w := _r("road_width") * 0.5
	for l in roads.links:
		var a := roads.points[l.x]
		var side := (roads.points[l.y] - a).normalized()
		var n := side.orthogonal() * w
		var e := roads.points[l.y]
		if not Geometry2D.intersect_polygons(area, PackedVector2Array([a - n, a + n, e + n, e - n])).is_empty():
			return "A road is in the way"
	return missing(kinds[id]["cost"])


func place(id: String, p: Vector2) -> String:
	var lot := lot_at(id, p)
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
	refresh()
	return ""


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
