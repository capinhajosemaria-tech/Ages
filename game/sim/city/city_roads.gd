class_name CityRoads
extends RefCounted
## The dirt roads: straight stretches between points. A new one joins the roads it touches or crosses,
## which are cut in two there, so the ways always meet at a point. Free to draw (decided 2026-12-08).

var points: Array[Vector2] = []
## Stretches: [index of a point, index of a point].
var links: Array[Vector2i] = []


func add(a: Vector2, b: Vector2) -> bool:
	## Lays a road from a to b. False when it is already there.
	var ends := [_point_at(a), _point_at(b)]
	if ends[0] == ends[1]:
		return false
	# Where it crosses other roads, and points it runs over, on the way from a to b.
	var on_way: Array[int] = [ends[0], ends[1]]
	for l in links.duplicate():
		var x: Variant = Geometry2D.segment_intersects_segment(a, b, points[l.x], points[l.y])
		if x != null:
			var i := _point_at(x)
			if not on_way.has(i):
				on_way.append(i)
	for i in points.size():
		if not on_way.has(i) and Geometry2D.get_closest_point_to_segment(points[i], a, b).distance_to(points[i]) < 0.3:
			on_way.append(i)
	on_way.sort_custom(func(i: int, j: int) -> bool: return points[i].distance_squared_to(a) < points[j].distance_squared_to(a))
	var laid := false
	for k in range(1, on_way.size()):
		laid = _link(on_way[k - 1], on_way[k]) or laid
	return laid


func _link(i: int, j: int) -> bool:
	if i == j or links.has(Vector2i(i, j)) or links.has(Vector2i(j, i)):
		return false
	links.append(Vector2i(i, j))
	return true


func _point_at(p: Vector2) -> int:
	## The point there: one that exists, a new one cut into a road, or a new loose one.
	for i in points.size():
		if points[i].distance_to(p) < 0.3:
			return i
	points.append(p)
	var i := points.size() - 1
	for l in links.duplicate():
		if Geometry2D.get_closest_point_to_segment(p, points[l.x], points[l.y]).distance_to(p) < 0.3:
			links.erase(l)
			_link(l.x, i)
			_link(i, l.y)
	return i


func remove(link: Vector2i) -> void:
	links.erase(link)
	# Points nobody uses go too, and the others keep their stretches.
	for i in range(points.size() - 1, -1, -1):
		if links.any(func(l: Vector2i) -> bool: return l.x == i or l.y == i):
			continue
		points.remove_at(i)
		for k in links.size():
			links[k] = Vector2i(links[k].x - int(links[k].x > i), links[k].y - int(links[k].y > i))


func snap(p: Vector2, reach: float) -> Vector2:
	## The road point nearest to p within reach (ends and crossings before the middle), else p.
	var best := p
	var best_d := reach
	for q in points:
		if q.distance_to(p) < best_d:
			best_d = q.distance_to(p)
			best = q
	if best != p:
		return best
	var near := nearest(p)
	return near["at"] if not near.is_empty() and near["d"] < reach else p


func nearest(p: Vector2) -> Dictionary:
	## {at, d, dir, link} of the nearest spot on any road, {} without roads.
	var out := {}
	for l in links:
		var at := Geometry2D.get_closest_point_to_segment(p, points[l.x], points[l.y])
		var d := at.distance_to(p)
		if out.is_empty() or d < out["d"]:
			out = {"at": at, "d": d, "dir": (points[l.y] - points[l.x]).normalized(), "link": l}
	return out


func reached_from(p: Vector2, reach: float) -> Dictionary:
	## Every stretch joined, one to the next, to a road within reach of p: link -> true.
	var out := {}
	var open: Array[int] = []
	var seen := {}
	for l in links:
		if Geometry2D.get_closest_point_to_segment(p, points[l.x], points[l.y]).distance_to(p) <= reach:
			out[l] = true
			open.append_array([l.x, l.y])
	while not open.is_empty():
		var i: int = open.pop_back()
		if seen.has(i):
			continue
		seen[i] = true
		for l in links:
			if l.x == i or l.y == i:
				out[l] = true
				open.append_array([l.x, l.y])
	return out
