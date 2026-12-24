class_name BattleTerrain
extends BattleWalls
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
			"wall", "palisade", "gate":
				t.walls.append(o)
			"hut":
				t.huts.append(o)
			_:
				t.rocks.append(o)
	for x: Dictionary in map.get("flats", []):
		t.flats.append(x)
	t.read_walls(map)
	# A wall-walk is narrow: its map is routed on a finer grid.
	t.nav_step = NAV_STEP if t.ramparts.is_empty() else FINE_NAV_STEP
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
	t._build_walks()
	t._build_open()
	t._build_room()
	t._build_wooded()
	t._build_nav()
	t._build_regions()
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
	_nav_n = int(size / nav_step)
	_nav = AStarGrid2D.new()
	_nav.region = Rect2i(0, 0, _nav_n, _nav_n)
	_nav.cell_size = Vector2(nav_step, nav_step)
	_nav.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_nav.update()
	for iz in _nav_n:
		for ix in _nav_n:
			_open_nav_cell(Vector2i(ix, iz))
	# Cells along an edge (water, cliff, wall) cost more, so routes keep to the middle of a pass or a
	# bridge approach instead of scraping along its side, where a formation's outer men snag (0.1.22).
	var edge := PackedByteArray()
	edge.resize(_nav_n * _nav_n)
	for iz in _nav_n:
		for ix in _nav_n:
			if ix == 0 or iz == 0 or ix == _nav_n - 1 or iz == _nav_n - 1:
				edge[iz * _nav_n + ix] = 1
			if _nav.is_point_solid(Vector2i(ix, iz)):
				for z in range(maxi(iz - 1, 0), mini(iz + 2, _nav_n)):
					for x in range(maxi(ix - 1, 0), mini(ix + 2, _nav_n)):
						edge[z * _nav_n + x] = 1
	for iz in _nav_n:
		for ix in _nav_n:
			var c2 := Vector2i(ix, iz)
			if edge[iz * _nav_n + ix] == 1 and not _nav.is_point_solid(c2):
				_nav.set_point_weight_scale(c2, _nav.get_point_weight_scale(c2) * EDGE_WEIGHT)


func _open_nav_cell(cell: Vector2i) -> void:
	## Works out whether men can cross a cell, and how dear that is.
	var c := _nav_center(cell)
	var ok := walkable(c)
	if ok:
		# A cell is open only if all of it is: a route between open cells never crosses a cliff
		# the men can't walk (they used to get stuck at cliff rims, zé 2026-12-08). Deep water
		# keeps the old, looser test so fords stay open.
		var bad := 0
		var cliff := false
		var e := 0.85 * nav_step / NAV_STEP
		for o: Vector2 in [Vector2(-e, -e), Vector2(e, -e), Vector2(-e, e), Vector2(e, e), Vector2(0, -e), Vector2(0, e), Vector2(-e, 0), Vector2(e, 0)]:
			if _open_at(c + o) in [1, 2]:
				continue
			if is_cliff(c + o) or is_blocked(c + o):
				cliff = true
			elif not walkable(c + o):
				bad += 1
		ok = bad <= 1 and not cliff
	_nav.set_point_solid(cell, not ok)
	if ok:
		# Routes prefer level ground and climb only when it saves a lot of walking.
		# Squared, so a long walk on the flat beats a short climb (zé, 2026-12-08).
		_nav.set_point_weight_scale(cell, pow(1.0 / climb_mult(c), climb_power))


func _nav_cell(p: Vector2) -> Vector2i:
	return Vector2i(clampi(int((p.x + half()) / nav_step), 0, _nav_n - 1), clampi(int((p.y + half()) / nav_step), 0, _nav_n - 1))


func _nav_center(c: Vector2i) -> Vector2:
	return Vector2(-half() + (c.x + 0.5) * nav_step, -half() + (c.y + 0.5) * nav_step)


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


func _open_cell_of(p: Vector2) -> Vector2i:
	## The open nav cell to start or end a route in. By a wall it must be one on the point's own side
	## (men by a field wall were sent to a cell behind it and walked into the wall for ever).
	var c := _nav_cell(p)
	if not _nav.is_point_solid(c):
		return _open_cell(c)
	var best := Vector2i(-1, -1)
	var best_d := INF
	for dz in range(-3, 4):
		for dx in range(-3, 4):
			var n := c + Vector2i(dx, dz)
			if _nav.is_in_boundsv(n) and not _nav.is_point_solid(n):
				var d := _nav_center(n).distance_squared_to(p)
				if d < best_d and clear_line(p, _nav_center(n)):
					best_d = d
					best = n
	return best if best.x >= 0 else _open_cell(c)


# --- Gates (0.2.4) -----------------------------------------------------------------

## Which part of the map each nav cell is in, cut off from the others by cliffs, water, walls and shut
## gates (0: nobody stands there).
var _region := PackedInt32Array()
## Nearest place inside our own part to a goal outside it: (our part, goal cell) -> point.
var _nearest_in: Dictionary = {}


func _build_regions() -> void:
	_region.resize(_nav_n * _nav_n)
	var k := 0
	for start in _region.size():
		if _region[start] != 0 or _nav.is_point_solid(Vector2i(start % _nav_n, start / _nav_n)):
			continue
		k += 1
		_region[start] = k
		var stack := PackedInt32Array([start])
		while not stack.is_empty():
			var i := stack[stack.size() - 1]
			stack.resize(stack.size() - 1)
			var x := i % _nav_n
			for j: int in [i - 1 if x > 0 else -1, i + 1 if x < _nav_n - 1 else -1, i - _nav_n, i + _nav_n]:
				if j >= 0 and j < _region.size() and _region[j] == 0 and not _nav.is_point_solid(Vector2i(j % _nav_n, j / _nav_n)):
					_region[j] = k
					stack.append(j)
	for g in gates:
		g["inside"] = _region_of((g["mid"] as Vector2) - (g["out"] as Vector2) * 3.0)
		g["outside"] = _region_of((g["mid"] as Vector2) + (g["out"] as Vector2) * 3.0)


func _region_of(p: Vector2) -> int:
	var c := _open_cell_of(p)
	var r := _region[c.y * _nav_n + c.x]
	if r == 0:
		# In a gateway: he belongs with the nearer side.
		var g := gate_at(p, 5.0)
		if g >= 0:
			return int(gates[g]["outside" if (p - (gates[g]["mid"] as Vector2)).dot(gates[g]["out"]) > 0.0 else "inside"])
	return r


func is_inside(p: Vector2) -> bool:
	## Within the walls (the courtyard, the stairs or the walks).
	return not gates.is_empty() and _region_of(p) == int(gates[0]["inside"])


func joined(a: Vector2, b: Vector2) -> bool:
	## No shut gate between two points (always true on a map without gates).
	if gates.is_empty():
		return true
	var ra := _region_of(a)
	var rb := _region_of(b)
	if ra == rb:
		return true
	for g in gates:
		if g["open"] and ra in [g["inside"], g["outside"]] and rb in [g["inside"], g["outside"]]:
			return true
	return false


func set_gate(i: int, open: bool) -> void:
	## Lets men through a gate, or no longer.
	var g := gates[i]
	if g["open"] == open:
		return
	g["open"] = open
	var a: Vector2 = g["a"]
	var b: Vector2 = g["b"]
	var box := Rect2(a, Vector2.ZERO).expand(b).grow(1.0)
	for iz in range(floori((box.position.y + half()) / CACHE_STEP), ceili((box.end.y + half()) / CACHE_STEP) + 1):
		for ix in range(floori((box.position.x + half()) / CACHE_STEP), ceili((box.end.x + half()) / CACHE_STEP) + 1):
			var p := Vector2(ix, iz) * CACHE_STEP - Vector2.ONE * half()
			if zone(p) == GROUND and gate_distance(i, p) <= PARAPET:
				_blocked[iz * _cache_n + ix] = 0 if open else 1
				_open[iz * _cache_n + ix] = 0  # (looked at in full, see _build_open)
	var from := _nav_cell(box.position) - Vector2i.ONE
	var to := _nav_cell(box.end) + Vector2i.ONE
	for z in range(from.y, to.y + 1):
		for x in range(from.x, to.x + 1):
			_open_nav_cell(Vector2i(x, z))
	_route_cache.clear()
	_nearest_in.clear()


func as_near_as(from: Vector2, to: Vector2) -> Vector2:
	## to, or when a shut gate bars the way or it lies up a cliff the nearest place to it that can be
	## walked to.
	var mine := _region_of(from)
	if mine == _region_of(to) or (not gates.is_empty() and joined(from, to)):
		return to
	var goal := _nav_cell(to)
	var key := Vector3i(mine, goal.x, goal.y)
	if not _nearest_in.has(key):
		var best := from
		var best_d := INF
		for r in range(1, _nav_n):
			if r * nav_step > best_d + nav_step:
				break
			for k in range(-r, r + 1):
				for c: Vector2i in [goal + Vector2i(k, -r), goal + Vector2i(k, r), goal + Vector2i(-r, k), goal + Vector2i(r, k)]:
					if _nav.is_in_boundsv(c) and _region[c.y * _nav_n + c.x] == mine:
						var d := _nav_center(c).distance_to(to)
						if d < best_d:
							best_d = d
							best = _nav_center(c)
		_nearest_in[key] = best
	return _nearest_in[key]


func same_level(a: Vector2, b: Vector2) -> bool:
	## Whether a blow can pass between two men near each other: not through a wall or a shut gate, nor
	## between the foot of a wall and the men on it.
	if ramparts.is_empty():
		return true
	var za := zone(a)
	if za == zone(b) and za != GROUND:
		return true
	return clear_line(a, b)


func clear_line(a: Vector2, b: Vector2) -> bool:
	## True if the straight line a-b stays on walkable ground.
	var d := a.distance_to(b)
	var steps := int(d / 0.45)
	var from := size * 0.5 / CACHE_STEP + 0.5
	var each := d / (steps + 1)
	var i := 1
	while i <= steps:
		var p := a.lerp(b, float(i) / (steps + 1))
		i += 1
		var ix := int(p.x / CACHE_STEP + from)
		var iz := int(p.y / CACHE_STEP + from)
		if ix < 0 or iz < 0 or ix >= _cache_n or iz >= _cache_n or _open[iz * _cache_n + ix] == 0:
			if not walkable(p):
				return false
		elif _open[iz * _cache_n + ix] == SHUT:
			return false
		elif _room[iz * _cache_n + ix] > 2:
			# Plain ground all round: on to the first sample that may lie outside it.
			i += int((_room[iz * _cache_n + ix] - 2) * CACHE_STEP / each)
	return walkable(b) or not walkable(a)


func easy_line(a: Vector2, b: Vector2) -> bool:
	## A clear line that also stays off steep slopes (unless it starts or ends on one), so routes
	## don't cut straight over a valley wall when the flat way round is there.
	if not clear_line(a, b):
		return false
	var limit := route_steep
	var d := a.distance_to(b)
	var steps := int(d / 1.0)
	limit = maxf(limit, maxf(slope_at(a), slope_at(b)) + 0.05)
	var each := d / (steps + 1)
	var i := 1
	while i <= steps:
		var p := a.lerp(b, float(i) / (steps + 1))
		if slope_at(p) > limit:
			return false
		i += 1 + int(room_at(p) / each)
	return true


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


const SHUT := 3


func _build_open() -> void:
	## Marks the cells that are plain open ground all over (1; 2 when gentle enough to form up on), so
	## the questions asked thousands of times a step need one look, and SHUT those that are cliff or
	## obstacle and nothing else; only cells by a river, a gate or the map's edge are worked out in full.
	var n := _cache_n
	_open.resize(n * n)
	_open.fill(0)
	var safe := river_hw + BANK + 1.0
	if has_river:
		_by_river.resize(n * n)
		_by_river.fill(0)
	for ix in range(1, n - 1):
		var x := -half() + ix * CACHE_STEP
		var river := river_center(x) if has_river else INF
		var bend := 0.0
		var ford := 0
		if has_river:
			bend = maxf(absf(river_center(x - 0.25) - river), absf(river_center(x + 0.25) - river)) + 0.35
			ford = _ford_across(x)
		for iz in range(1, n - 1):
			var i := iz * n + ix
			var off := absf(-half() + iz * CACHE_STEP - river)
			if has_river and off <= safe:
				_by_river[i] = 1
				if ford < 0 and off + bend < river_hw:
					_open[i] = SHUT  # deep all over
					continue
				# Dry ground beside the water, or a crossing: as any other cell. The rest is looked at in full.
				if ford <= 0 and (off - bend <= river_hw or _lowest_round(i) < WATER_LEVEL):
					continue
			if _steep[i] == 1 or _blocked[i] == 1:
				_open[i] = SHUT
				continue
			_open[i] = 2 if _slopes[i] <= stand_slope else 1


func _build_room() -> void:
	## How much plain ground (open, gentle enough to stand on and to route over) lies round each cell, in
	## cells: a line or a formation that fits in it needs no look at every step of the way.
	var n := _cache_n
	var gentle := minf(stand_slope, route_steep)
	_room.resize(n * n)
	_room.fill(0)
	for i in n * n:
		if _open[i] == 2 and _slopes[i] <= gentle:
			_room[i] = 255
	for g in gates:
		# A gate opens and shuts: its ground is always looked at in full.
		var box := Rect2(g["a"], Vector2.ZERO).expand(g["b"]).grow(PARAPET + 1.0)
		for iz in range(maxi(0, floori((box.position.y + half()) / CACHE_STEP)), mini(n - 1, ceili((box.end.y + half()) / CACHE_STEP)) + 1):
			for ix in range(maxi(0, floori((box.position.x + half()) / CACHE_STEP)), mini(n - 1, ceili((box.end.x + half()) / CACHE_STEP)) + 1):
				_room[iz * n + ix] = 0
	# Two sweeps, each cell one more than the least of the neighbours already done (the rim is 0).
	for iz in range(1, n - 1):
		for ix in range(1, n - 1):
			var i := iz * n + ix
			if _room[i] > 0:
				_room[i] = mini(254, mini(mini(_room[i - 1], _room[i - n]), mini(_room[i - n - 1], _room[i - n + 1]))) + 1
	for iz in range(n - 2, 0, -1):
		for ix in range(n - 2, 0, -1):
			var i := iz * n + ix
			if _room[i] > 0:
				_room[i] = mini(_room[i], mini(254, mini(mini(_room[i + 1], _room[i + n]), mini(_room[i + n + 1], _room[i + n - 1]))) + 1)


func room_at(p: Vector2) -> float:
	## Everything within this many metres is plain ground (0 or less: look closer).
	var ix := int((p.x + size * 0.5) / CACHE_STEP + 0.5)
	var iz := int((p.y + size * 0.5) / CACHE_STEP + 0.5)
	if ix < 0 or iz < 0 or ix >= _cache_n or iz >= _cache_n or _room.is_empty():
		return 0.0
	return maxf(0.0, (_room[iz * _cache_n + ix] - 2) * CACHE_STEP)


func _ford_across(x: float) -> int:
	## A column of cells: 1 if a ford or bridge covers all its width, -1 if none touches it, 0 in between.
	var out := -1
	for f in fords:
		var reach := float(f["half_width"]) + (0.0 if f.get("bridge", false) else 0.5) - absf(x - float(f["x"]))
		if reach >= 0.3:
			return 1
		if reach > -0.3:
			out = 0
	return out


func _lowest_round(i: int) -> float:
	var low := INF
	for row in [i - _cache_n, i, i + _cache_n]:
		low = minf(low, minf(_cache[row - 1], minf(_cache[row], _cache[row + 1])))
	return low


func _open_at(p: Vector2) -> int:
	## 0: look closer; 1: walkable; 2: walkable and gentle; SHUT: nobody can stand there.
	var ix := int((p.x + size * 0.5) / CACHE_STEP + 0.5)
	var iz := int((p.y + size * 0.5) / CACHE_STEP + 0.5)
	if ix < 0 or iz < 0 or ix >= _cache_n or iz >= _cache_n or _open.is_empty():
		return 0
	return _open[iz * _cache_n + ix]


func walkable(p: Vector2) -> bool:
	var known := _open_at(p)
	if known > 0:
		return known != SHUT
	return in_bounds(p) and not is_deep(p) and not is_cliff(p) and not is_blocked(p)


func footing(p: Vector2) -> bool:
	## Ground a formation can stand on: walkable and not steep.
	var known := _open_at(p)
	return known == 2 or (known != SHUT and walkable(p) and slope_at(p) <= stand_slope)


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
	if room_at(p) >= limit:
		return floorf(limit / step) * step * 2.0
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


func _beside_river(p: Vector2) -> bool:
	var ix := int((p.x + size * 0.5) / CACHE_STEP + 0.5)
	var iz := int((p.y + size * 0.5) / CACHE_STEP + 0.5)
	return _by_river.is_empty() or ix < 1 or iz < 1 or ix >= _cache_n - 1 or iz >= _cache_n - 1 or _by_river[iz * _cache_n + ix] == 1


func speed_mult(p: Vector2, forest_expert := false) -> float:
	var m := 1.0
	if in_forest(p) and not forest_expert:
		m *= forest_speed
	if has_river and _beside_river(p) and is_ford(p):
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
	if on_walk(p) and not walkable(p):
		return walk_spot(p)  # a click on the parapet means the walk behind it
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
	if not gates.is_empty():
		return joined(from, to)
	var fc := _open_cell(_nav_cell(from))
	var tc := _open_cell(_nav_cell(to))
	return fc == tc or (_region[fc.y * _nav_n + fc.x] == _region[tc.y * _nav_n + tc.x] and not _nav.is_point_solid(fc))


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
	var i := 0
	while i < steps - 1:
		i += 1
		var q := a.lerp(b, float(i) / steps)
		var room := room_at(q) - clearance
		if room >= 0.0:
			i += int(room * steps / d)
			continue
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
	if not gates.is_empty():
		to = as_near_as(from, to)
	if from.distance_squared_to(to) < 0.01 or wide_line(from, to, clearance):
		out.append(to)
		return out
	var fc := _open_cell_of(from)
	var tc := _open_cell_of(to)
	if gates.is_empty() and _region[fc.y * _nav_n + fc.x] != _region[tc.y * _nav_n + tc.x]:
		# Nobody can walk there: as near as they can get, not straight at the cliff.
		to = as_near_as(from, to)
		tc = _open_cell_of(to)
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
