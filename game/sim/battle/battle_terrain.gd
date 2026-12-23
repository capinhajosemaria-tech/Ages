class_name BattleTerrain
extends BattleRelief
## Battle map as pure rules: height, forest, river with fords, cliffs, speed and routing.
## Height = rolling noise + hills + raised features (plateaus, ridges and ramps) + valley walls,
## then the river carve. Slopes steeper than max_slope are cliffs: nobody walks there.
## Routes go straight when they can, otherwise along an A* path on a nav grid (AStarGrid2D).
## Points are Vector2(x, z) on the ground; +z is south (the player's side in the test map).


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
		for q: Array in river.get("points", []):
			t.river_pts.append(Vector2(float(q[0]), float(q[1])))
		t.river_pts.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x < b.x)
		if not t.river_pts.is_empty():
			t.river_z = t.river_center(0.0)
		for f: Dictionary in river.get("fords", []):
			t.fords.append(f)
		for b: Dictionary in river.get("bridges", []):
			var bb := b.duplicate()
			bb["bridge"] = true
			t.fords.append(bb)
	for o: Dictionary in map.get("obstacles", []):
		match String(o.get("type", "rock")):
			"wall", "palisade", "stone_wall", "gate":
				t.walls.append(o)
			"hut":
				t.huts.append(o)
			_:
				t.rocks.append(o)
	t.forest_speed = float(rules.get("forest_speed", 0.7))
	t.ford_speed = float(rules.get("ford_speed", 0.5))
	var noise: Dictionary = map.get("noise", {})
	t.noise_amp = float(noise.get("amp", 0.0))
	t.noise_scale = float(noise.get("scale", 20.0))
	t.noise_seed = int(noise.get("seed", 1))
	t.noise_octaves = int(noise.get("octaves", 3))
	t.noise_warp = float(noise.get("warp", 0.0))
	t.noise_ridged = float(noise.get("ridged", 0.0))
	for x: Dictionary in map.get("plateaus", []):
		t.plateaus.append(x)
	for x: Dictionary in map.get("ridges", []):
		t.ridges.append(x)
		_ridge_box(x)
	for x: Dictionary in map.get("valleys", []):
		t.valleys.append(x)
	t.max_slope = float(map.get("max_slope", rules.get("max_slope", 1.1)))
	t.climb_from = float(rules.get("climb_from", 0.3))
	t.climb_to = float(rules.get("climb_to", 2.2))
	t.climb_min = float(rules.get("climb_min", 0.15))
	t.route_steep = float(rules.get("route_steep", 0.5))
	t.stand_slope = float(rules.get("stand_slope", 0.7))
	t.climb_power = float(rules.get("route_climb_power", 3.0))
	t._build_cache()
	t._smooth_cache(int(rules.get("terrain_smooth_passes", 2)))
	t._build_steep()
	t._clean_steep(int(rules.get("cliff_min_cells", 80)), int(rules.get("pocket_min_cells", 400)))
	t._build_blocked()
	t._build_open()
	t._build_nav()
	return t


func _clean_steep(cliff_min: int, pocket_min: int) -> void:
	## No stray cliff specks on a slope (men snag on them) and no small walkable ledges
	## shut in by cliffs (men get stuck there): specks become slope, ledges become cliff.
	for comp: PackedInt32Array in _components(1):
		if comp.size() < cliff_min:
			for i in comp:
				_steep[i] = 0
	var open := _components(0)
	var biggest := 0
	for comp: PackedInt32Array in open:
		biggest = maxi(biggest, comp.size())
	for comp: PackedInt32Array in open:
		if comp.size() < pocket_min and comp.size() < biggest:
			for i in comp:
				_steep[i] = 1


func _build_nav() -> void:
	_nav_n = int(size / NAV_STEP)
	_nav = AStarGrid2D.new()
	_nav.region = Rect2i(0, 0, _nav_n, _nav_n)
	_nav.cell_size = Vector2(NAV_STEP, NAV_STEP)
	_nav.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_nav.update()
	for iz in _nav_n:
		for ix in _nav_n:
			var c := _nav_center(Vector2i(ix, iz))
			var ok := walkable(c)
			if ok:
				# A cell is open only if all of it is: a route between open cells never crosses a cliff
				# the men can't walk (they used to get stuck at cliff rims, zé 2026-12-08). Deep water
				# keeps the old, looser test so fords stay open.
				var bad := 0
				var cliff := false
				for o in [Vector2(-0.85, -0.85), Vector2(0.85, -0.85), Vector2(-0.85, 0.85), Vector2(0.85, 0.85),
						Vector2(0, -0.85), Vector2(0, 0.85), Vector2(-0.85, 0), Vector2(0.85, 0)]:
					if is_cliff(c + o) or is_blocked(c + o):
						cliff = true
					elif not walkable(c + o):
						bad += 1
				ok = bad <= 1 and not cliff
			_nav.set_point_solid(Vector2i(ix, iz), not ok)
			if ok:
				# Routes prefer level ground and climb only when it saves a lot of walking.
				# Squared, so a long walk on the flat beats a short climb (zé, 2026-12-08).
				_nav.set_point_weight_scale(Vector2i(ix, iz), pow(1.0 / climb_mult(c), climb_power))
	# Cells along an edge (water, cliff, wall) cost more, so routes keep to the middle of a pass or a
	# bridge approach instead of scraping along its side, where a formation's outer men snag (0.1.22).
	var edge := PackedByteArray()
	edge.resize(_nav_n * _nav_n)
	for iz in _nav_n:
		for ix in _nav_n:
			if _nav.is_point_solid(Vector2i(ix, iz)):
				continue
			for dz in range(-1, 2):
				for dx in range(-1, 2):
					var n := Vector2i(ix + dx, iz + dz)
					if (dx != 0 or dz != 0) and (not _nav.is_in_boundsv(n) or _nav.is_point_solid(n)):
						edge[iz * _nav_n + ix] = 1
	for iz in _nav_n:
		for ix in _nav_n:
			if edge[iz * _nav_n + ix] == 1:
				var c2 := Vector2i(ix, iz)
				_nav.set_point_weight_scale(c2, _nav.get_point_weight_scale(c2) * EDGE_WEIGHT)


func _nav_cell(p: Vector2) -> Vector2i:
	return Vector2i(clampi(int((p.x + half()) / NAV_STEP), 0, _nav_n - 1), clampi(int((p.y + half()) / NAV_STEP), 0, _nav_n - 1))


func _nav_center(c: Vector2i) -> Vector2:
	return Vector2(-half() + (c.x + 0.5) * NAV_STEP, -half() + (c.y + 0.5) * NAV_STEP)


func _open_cell(c: Vector2i) -> Vector2i:
	## The nearest open nav cell (for points on a cliff or in deep water).
	if not _nav.is_point_solid(c):
		return c
	for r in range(1, 12):
		for dz in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if absi(dx) != r and absi(dz) != r:
					continue
				var n := c + Vector2i(dx, dz)
				if _nav.is_in_boundsv(n) and not _nav.is_point_solid(n):
					return n
	return c


func clear_line(a: Vector2, b: Vector2) -> bool:
	## True if the straight line a-b stays on walkable ground.
	var d := a.distance_to(b)
	var steps := int(d / 0.45)
	var from := size * 0.5 / CACHE_STEP + 0.5
	for i in range(1, steps + 1):
		var p := a.lerp(b, float(i) / (steps + 1))
		var ix := int(p.x / CACHE_STEP + from)
		var iz := int(p.y / CACHE_STEP + from)
		if ix < 0 or iz < 0 or ix >= _cache_n or iz >= _cache_n or _open[iz * _cache_n + ix] == 0:
			if not walkable(p):
				return false
	return walkable(b) or not walkable(a)


func easy_line(a: Vector2, b: Vector2) -> bool:
	## A clear line that also stays off steep slopes (unless it starts or ends on one), so routes
	## don't cut straight over a valley wall when the flat way round is there.
	if not clear_line(a, b):
		return false
	var limit := route_steep
	var d := a.distance_to(b)
	var steps := int(d / 1.0)
	var worst := 0.0
	for i in range(1, steps + 1):
		worst = maxf(worst, slope_at(a.lerp(b, float(i) / (steps + 1))))
	return worst <= maxf(limit, maxf(slope_at(a), slope_at(b)) + 0.05)


func _build_blocked() -> void:
	## Rocks, walls and huts on the cache grid: cells nobody can stand in.
	var n := _cache_n
	_blocked.resize(n * n)
	_blocked.fill(0)
	if rocks.is_empty() and walls.is_empty() and huts.is_empty():
		return
	# Each obstacle marks the cells inside its own box only (0.1.28: trying every cell against every
	# wall took 5 s on Siege).
	for r in rocks:
		var c := Vector2(r["x"], r["z"])
		var rad := float(r.get("r", 2.0))
		_block_where(Rect2(c, Vector2.ZERO).grow(rad), func(p: Vector2) -> bool: return p.distance_to(c) <= rad)
	for w in walls:
		var pts: Array = w["points"]
		var th := float(w.get("thick", 0.9)) * 0.5 + 0.2
		for i in pts.size() - 1:
			var a := Vector2(pts[i][0], pts[i][1])
			var b := Vector2(pts[i + 1][0], pts[i + 1][1])
			var ab := b - a
			_block_where(Rect2(a, Vector2.ZERO).expand(b).grow(th), func(p: Vector2) -> bool:
				var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
				return p.distance_to(a + ab * t) <= th)
	for hut in huts:
		var c := Vector2(hut["x"], hut["z"])
		var hw := float(hut.get("w", 4)) * 0.5 + 0.2
		var hd := float(hut.get("d", 3)) * 0.5 + 0.2
		var turn := -deg_to_rad(float(hut.get("angle", 0)))
		_block_where(Rect2(c, Vector2.ZERO).grow(hw + hd), func(p: Vector2) -> bool:
			var q := (p - c).rotated(turn)
			return absf(q.x) <= hw and absf(q.y) <= hd)


func _block_where(box: Rect2, inside: Callable) -> void:
	var n := _cache_n
	var h0 := -half()
	var x0 := clampi(floori((box.position.x - h0) / CACHE_STEP), 0, n - 1)
	var x1 := clampi(ceili((box.end.x - h0) / CACHE_STEP), 0, n - 1)
	var z0 := clampi(floori((box.position.y - h0) / CACHE_STEP), 0, n - 1)
	var z1 := clampi(ceili((box.end.y - h0) / CACHE_STEP), 0, n - 1)
	for iz in range(z0, z1 + 1):
		for ix in range(x0, x1 + 1):
			if _blocked[iz * n + ix] == 0 and inside.call(Vector2(h0 + ix * CACHE_STEP, h0 + iz * CACHE_STEP)):
				_blocked[iz * n + ix] = 1


func is_blocked(p: Vector2) -> bool:
	if _blocked.is_empty():
		return false
	var ix := clampi(roundi((p.x + half()) / CACHE_STEP), 0, _cache_n - 1)
	var iz := clampi(roundi((p.y + half()) / CACHE_STEP), 0, _cache_n - 1)
	return _blocked[iz * _cache_n + ix] == 1


func _build_open() -> void:
	## Marks the cells that are plain open ground all over (1; 2 when gentle enough to form up on), so
	## the questions asked thousands of times a step need one look; only cells by a river, a cliff, an
	## obstacle or the map's edge are worked out in full.
	var n := _cache_n
	_open.resize(n * n)
	_open.fill(0)
	var safe := river_hw + BANK + 1.0
	for ix in range(1, n - 1):
		var river := river_center(-half() + ix * CACHE_STEP) if has_river else INF
		for iz in range(1, n - 1):
			var i := iz * n + ix
			if _steep[i] == 1 or _blocked[i] == 1 or (has_river and absf(-half() + iz * CACHE_STEP - river) <= safe):
				continue
			_open[i] = 2 if _slopes[i] <= stand_slope else 1


func _open_at(p: Vector2) -> int:
	## 0: look closer; 1: walkable; 2: walkable and gentle.
	var ix := int((p.x + size * 0.5) / CACHE_STEP + 0.5)
	var iz := int((p.y + size * 0.5) / CACHE_STEP + 0.5)
	if ix < 0 or iz < 0 or ix >= _cache_n or iz >= _cache_n or _open.is_empty():
		return 0
	return _open[iz * _cache_n + ix]


func walkable(p: Vector2) -> bool:
	return _open_at(p) > 0 or (in_bounds(p) and not is_deep(p) and not is_cliff(p) and not is_blocked(p))


func footing(p: Vector2) -> bool:
	## Ground a formation can stand on: walkable and not steep.
	return _open_at(p) == 2 or (walkable(p) and slope_at(p) <= stand_slope)


func firm_toward(p: Vector2, ref: Vector2) -> Vector2:
	## p if it is firm ground, else the nearest firm ground on the way from p to ref (ref itself at worst).
	if footing(p) or not footing(ref):
		return p
	var steps := maxi(1, int(ref.distance_to(p) / 0.5))
	for i in range(1, steps):
		var q := p.lerp(ref, float(i) / steps)
		if footing(q):
			return q
	return ref


func free_width(p: Vector2, right: Vector2, limit: float, step := 0.5) -> float:
	## Walkable width across "right" at p, counting at most "limit" metres to each side (0.1.22: a
	## formation narrows where the way is narrower than its front).
	if not walkable(p):
		return 0.0
	var firm := footing(p)
	var w := 0.0
	for side in [-1.0, 1.0]:
		var k := step
		while k <= limit and (footing(p + right * side * k) if firm else walkable(p + right * side * k)):
			k += step
		w += k - step
	return w


func speed_mult(p: Vector2, forest_expert := false) -> float:
	var m := 1.0
	if in_forest(p) and not forest_expert:
		m *= forest_speed
	if has_river and _open_at(p) == 0 and is_ford(p):
		m *= ford_speed
	return m * climb_mult(p)


func reachable_toward(p: Vector2, ref: Vector2) -> Vector2:
	## p if it can be walked to in a straight line from ref; otherwise the farthest point toward p
	## that can. A formation slot past a cliff edge (or at its foot) is pulled back onto ref's side,
	## so men don't walk into the edge trying to reach it (zé, 2026-12-08).
	if not walkable(ref) or clear_line(ref, p):
		return p
	var d := ref.distance_to(p)
	var steps := int(d / 0.5)
	var best := ref
	for i in range(1, steps + 1):
		var q := ref.lerp(p, float(i) / (steps + 1))
		if not walkable(q):
			break
		best = q
	# Keep a little off the edge.
	return best.move_toward(ref, 0.4)


func out_of_deep(p: Vector2, ref: Vector2) -> Vector2:
	## A point in deep water or on a cliff moved to walkable ground (the bank on ref's side for water).
	if is_deep(p):
		p = Vector2(p.x, river_center(p.x) + bank_side(ref) * (river_hw + 1.0))
	if walkable(p) or _nav == null:
		return p
	# A point on a cliff: the edge on ref's side if it is close, not ground below or above the cliff.
	if walkable(ref):
		var q := reachable_toward(p, ref)
		if q.distance_to(p) < 4.0:
			return q
	return _nav_center(_open_cell(_nav_cell(p)))


func reachable(from: Vector2, to: Vector2) -> bool:
	## True if men can walk from one point to the other (round cliffs and deep water).
	if clear_line(from, to):
		return true
	var fc := _open_cell(_nav_cell(from))
	var tc := _open_cell(_nav_cell(to))
	return fc == tc or not _nav.get_id_path(fc, tc).is_empty()


func wide_line(a: Vector2, b: Vector2, clearance: float) -> bool:
	## easy_line, and also clear "clearance" metres to each side along the way (not at its two ends,
	## which may be against an edge on purpose): a formation, not one man, walks it (0.1.22).
	if not easy_line(a, b):
		return false
	if clearance <= 0.0:
		return true
	var d := a.distance_to(b)
	if d < 2.5:
		return true
	var n := (b - a).orthogonal() / d
	var steps := int(d / 0.7)
	for i in range(1, steps):
		var q := a.lerp(b, float(i) / steps)
		if q.distance_to(a) < 1.2 or q.distance_to(b) < 1.2:
			continue
		if not walkable(q + n * clearance) or not walkable(q - n * clearance):
			return false
	return true


func route_steepness(from: Vector2, to: Vector2) -> float:
	## The steepest slope on the way from -> to (sampled every metre and a half along the route).
	var worst := slope_at(to)
	var cur := from
	for p in route(from, to, 1.0):
		var d := cur.distance_to(p)
		var n := maxi(1, int(d / 1.5))
		for i in range(1, n + 1):
			worst = maxf(worst, slope_at(cur.lerp(p, float(i) / n)))
		cur = p
	return worst


func route(from: Vector2, to: Vector2, clearance := 0.0) -> Array[Vector2]:
	## Waypoints from -> to round water and cliffs. Straight when the way is clear. Last point is the goal.
	## clearance: room kept to each side of a straight leg (groups pass 1 m; one man passes 0).
	var out: Array[Vector2] = []
	to = out_of_deep(to, from)
	if from.distance_squared_to(to) < 0.01 or wide_line(from, to, clearance):
		out.append(to)
		return out
	var fc := _open_cell(_nav_cell(from))
	var tc := _open_cell(_nav_cell(to))
	var key := Vector4i(fc.x, fc.y, tc.x, tc.y)
	var path: PackedVector2Array
	if _route_cache.has(key):
		path = _route_cache[key]
	else:
		var cells := _nav.get_id_path(fc, tc)
		path = PackedVector2Array()
		for c in cells:
			path.append(_nav_center(c))
		if _route_cache.size() > 6000:
			_route_cache.clear()
		_route_cache[key] = path
	if path.is_empty():
		out.append(to)
		return out
	# Pull the string: from each point, jump to the farthest point still in a straight clear line.
	var cur := from
	var i := 0
	while i < path.size():
		var j := path.size() - 1
		while j > i and not wide_line(cur, path[j], clearance):
			j -= 1
		if wide_line(cur, to, clearance):
			break
		cur = path[j]
		out.append(cur)
		i = j + 1
	out.append(to)
	return out
