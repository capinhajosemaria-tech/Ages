class_name BattleFormation
extends BattleSiege
## Formations: every man's place in a line, column or ring, turning, squeezing through narrow ways, and
## groups keeping clear of each other. See BattleState for the layers.


func _form_near(g: BattleGroup) -> bool:
	## A drawn formation whose place is near: time for each man to walk straight to his own spot.
	var left := 0.0
	var prev := g.anchor
	for p in g.waypoints:
		left += prev.distance_to(p)
		prev = p
	return left <= _r("form_direct", 30.0)


func _start_forming(g: BattleGroup) -> void:
	## The formation is set down where it was drawn and the men walk to it, each to the place nearest
	## him, instead of the block marching there, wheeling round and the men crossing over (zé, 0.1.28).
	if not g.waypoints.is_empty():
		g.anchor = g.waypoints[g.waypoints.size() - 1]
	if g.end_facing != Vector2.ZERO:
		g.facing = g.end_facing
		g.desired_facing = g.end_facing
	g.waypoints.clear()
	g.slot_order.clear()
	g.form_up = false
	g.form_since = time
	g.order = "form"


func _formed(g: BattleGroup) -> bool:
	if time - g.form_since > _r("form_timeout", 12.0):
		return true
	for s in g.soldiers:
		if s.on_field() and g.slots.has(s) and s.pos.distance_to(g.slots[s]) > _r("form_done", 1.0):
			return false
	return true


func _advance_anchor(g: BattleGroup, dt: float) -> void:
	if g.waypoints.is_empty():
		return
	var lag := 0.0
	var n := 0
	for s in g.soldiers:
		if s.on_field() and g.slots.has(s):
			lag += s.pos.distance_to(g.slots[s])
			n += 1
	# The formation waits for its men: the further they trail their places, the slower it goes, so
	# ranks stay closed instead of the front walking off and stopping in jerks (0.1.22).
	var slow := 1.0
	if n > 0:
		slow = clampf(1.0 - (lag / n - _r("lag_free", 1.2)) / _r("lag_span", 3.0), _r("lag_min_pace", 0.35), 1.0)
	var speed := pace(g) * _formation_speed(g) * _terrain_speed(g, g.anchor) * slow
	var to := g.waypoints[0]
	var d := g.anchor.distance_to(to)
	if d > 0.01 and g.order != "attack":
		# A line faces where it is finally going, not every bend of the route (turning at each bend
		# swung the whole line round); a column follows the road.
		var aim := to if g.formation == "column" else g.waypoints[g.waypoints.size() - 1]
		if aim.distance_to(g.anchor) > 0.5:
			g.desired_facing = (aim - g.anchor).normalized()
	if d <= speed * dt:
		g.anchor = to
		g.waypoints.pop_front()
	else:
		var dir := _avoid((to - g.anchor) / d, g)
		g.anchor += dir * speed * dt
		if not terrain.walkable(g.anchor):
			g.anchor -= dir * speed * dt
			g.anchor += (to - g.anchor).normalized() * speed * dt


func _avoid(dir: Vector2, g: BattleGroup) -> Vector2:
	## Steer round friendly groups in the way instead of walking through them (which made soldiers shake).
	var steer := Vector2.ZERO
	var spacing := _r("spacing", 1.4)
	var own := _half_width(g, spacing)
	for o in groups:
		if o == g or o.team != g.team or not o.on_field():
			continue
		var oc := o.center
		var to_o := oc - g.anchor
		var reach := own + _half_width(o, spacing) + _r("avoid_radius", 2.5)
		var dist := to_o.length()
		if dist > reach or dist < 0.01 or to_o.dot(dir) <= 0.0:
			continue
		if g.waypoints.size() == 1 and g.waypoints[0].distance_to(oc) < reach * 0.5:
			continue
		var side := Vector2(-dir.y, dir.x)
		if side.dot(to_o) > 0.0:
			side = -side
		steer += side * (1.0 - dist / reach) * 1.5
	return (dir + steer).normalized() if steer != Vector2.ZERO else dir


func _lower_wall(g: BattleGroup) -> void:
	g.shield_wall = false
	g.ready_at["shield_wall"] = time + float(_ability("shield_wall").get("cooldown", 4))


func _turn(g: BattleGroup, dt: float) -> void:
	if g.desired_facing == Vector2.ZERO:
		return
	var a := g.facing.angle_to(g.desired_facing)
	if absf(a) > deg_to_rad(_r("about_face_angle", 110)) and g.waypoints.is_empty() and not g.charging \
			and time - g.last_contact > 1.0:
		# About face: a standing formation told to face round doesn't wheel the whole block about its
		# middle; every man turns where he stands and the rear rank becomes the front (0.1.22).
		g.anchor = _about_face_anchor(g)
		g.facing = g.desired_facing.normalized()
		g.slot_order.clear()
		return
	var max_turn := deg_to_rad(_r("turn_rate", 60)) * dt
	g.facing = g.facing.rotated(clampf(a, -max_turn, max_turn)).normalized()


func _about_face_anchor(g: BattleGroup) -> Vector2:
	## Turning about, the front rank is the old rear rank: the anchor moves back by the depth.
	if terrain.on_walk(g.anchor):
		return g.anchor
	var depth := _half_depth(g, _r("spacing", 1.4)) * 2.0
	var p := g.anchor - g.facing * depth
	# (not over a wall: a long column turning about at the gate got its places up on the walk)
	return p if terrain.walkable(p) and terrain.clear_line(g.anchor, p) else g.anchor


func _reform(g: BattleGroup) -> void:
	## After a fight the group closes its ranks where its men now stand (they drift in melee, chase,
	## get shoved), facing the nearest enemy if one is close, instead of every man walking back to a
	## place left behind (Total War style, 0.1.22). Once per fight.
	if g.state != "ready" or not g.waypoints.is_empty() or g.charging or not g.order in ["guard", "hold"]:
		return
	if g.last_contact < 0.0 or g.reformed_at > g.last_contact:
		return
	var quiet := _r("reform_quiet", 2.5)
	if time - g.last_contact < quiet or time - g.last_hit < 1.0:
		return
	g.reformed_at = time
	var c := g.centroid()
	var foe := _nearest_group(g, _r("reform_face_range", 25))
	var face := g.facing
	if foe != null and foe.centroid().distance_to(c) > 1.0:
		face = (foe.centroid() - c).normalized()
	# The anchor is the front rank's middle: put it a half depth ahead of the men's centre.
	if terrain.on_walk(c):
		g.anchor = terrain.walk_spot(c)
		g.desired_facing = terrain.outward(g.anchor)
		return
	var front := c + face * _half_depth(g, _r("spacing", 1.4))
	front = terrain.out_of_deep(terrain.clamp_to_map(front, 1.0), c)
	if not terrain.walkable(front) or not terrain.clear_line(c, front):
		front = c
	front = terrain.firm_toward(front, c)
	if front.distance_to(g.anchor) < _r("reform_min_shift", 1.0) and absf(face.angle_to(g.facing)) < 0.3:
		return
	g.anchor = front
	g.facing = face
	g.desired_facing = face
	g.slot_order.clear()
	events.append({"type": "reform", "group": g})


func _keep_apart() -> void:
	## Two friendly formations standing on top of each other (sent to the same place, or shoved
	## together in a fight) slide apart until their ranks no longer mix (0.1.22).
	var spacing := _r("spacing", 1.4)
	var gap := _r("group_gap", 1.2)
	var rate := _r("apart_speed", 0.8) * tick
	for i in groups.size():
		var a := groups[i]
		if terrain.on_walk(a.anchor):
			continue  # (their places on the wall keep them apart, see _wall_places)
		if not a.can_fight() or not a.waypoints.is_empty() or a.charging or a.order in ["attack", "flank", "advance", "retreat", "encircle", "breach"]:
			continue
		for j in range(i + 1, groups.size()):
			var b := groups[j]
			if b.team != a.team or not b.can_fight() or not b.waypoints.is_empty() or b.charging \
					or b.order in ["attack", "flank", "advance", "retreat", "encircle", "breach"]:
				continue
			# Each formation is a box from its front rank (the anchor) back through its ranks.
			var hda := _half_depth(a, spacing)
			var hdb := _half_depth(b, spacing)
			var d := (b.anchor - b.facing * hdb) - (a.anchor - a.facing * hda)
			var reach := _half_width(a, spacing) + _half_width(b, spacing) + hda + hdb + 2.0 * spacing + gap
			if d.length() > reach:
				continue
			var fa := a.desired_facing if a.desired_facing != Vector2.ZERO else a.facing
			var ra := Vector2(-fa.y, fa.x)
			var side := absf(d.dot(ra)) - (_half_width(a, spacing) + _half_width(b, spacing) + spacing * 0.5 + gap)
			var depth := absf(d.dot(fa)) - (hda + hdb + spacing * 0.5 + gap)
			if side >= 0.0 or depth >= 0.0:
				continue
			# Lines facing the same way end up side by side (one stacked close behind another is no
			# use to anybody); otherwise slide along the axis that needs the shorter move.
			var fb := b.desired_facing if b.desired_facing != Vector2.ZERO else b.facing
			var push := ra * signf(d.dot(ra)) if side > depth or fa.dot(fb) > 0.7 else fa * signf(d.dot(fa))
			if push == Vector2.ZERO:
				push = ra
			var a_busy := time - a.last_contact < 2.0
			var b_busy := time - b.last_contact < 2.0
			var wa := 0.0 if a_busy and not b_busy else (1.0 if b_busy and not a_busy else 0.5)
			var na := a.anchor - push * rate * wa * 2.0
			var nb := b.anchor + push * rate * (1.0 - wa) * 2.0
			if terrain.footing(na) or (terrain.walkable(na) and not terrain.footing(a.anchor)):
				a.anchor = na
			if terrain.footing(nb) or (terrain.walkable(nb) and not terrain.footing(b.anchor)):
				b.anchor = nb


func _compute_slots(g: BattleGroup) -> void:
	var alive: Array[BattleSoldier] = []
	for s in g.soldiers:
		if s.on_field():
			alive.append(s)
	var spacing := _r("spacing", 1.4)
	if g.shield_wall:
		spacing = float(_ability("shield_wall").get("spacing", 1.0))
	elif g.charging:
		spacing *= float(_ability(g.charge_as).get("spacing", 0.8))
	if g.order == "encircle" and g.target_group != null and g.target_group.on_field():
		g.slot_pose.clear()
		_ring_slots(g, alive)
		return
	# A formation that stands as it stood last step keeps its places (0.1.29: working them out for
	# every group every step was a third of the battle's cost).
	var ahead := g.waypoints[0] if not g.waypoints.is_empty() else Vector2.INF
	var pose: Array = [g.anchor, g.facing, alive.size(), spacing, g.formation, g.files, ahead, phase]
	if pose == g.slot_pose and g.slot_order.size() == alive.size() and g.slots.size() == alive.size():
		var same := true
		for x in g.slot_order:
			if not x.on_field() or x.group != g:
				same = false
				break
		if same:
			return
	g.slot_pose = pose
	var right := Vector2(-g.facing.y, g.facing.x)
	_update_squeeze(g, alive.size(), spacing, right)
	var offs := g.formation_offsets(alive.size(), spacing, int(_r("line_width", 8)), int(_r("column_width", 2)))
	var spots: Array[Vector2] = []
	var firm := terrain.footing(g.anchor)
	var on_wall := g.waypoints.is_empty() and terrain.on_walk(g.anchor)
	if on_wall:
		spots = _wall_places(g, alive.size(), spacing)
	# All of it on plain ground: every place is where the ranks put it.
	var plain := false
	if not on_wall:
		var reach := 0.0
		for o in offs:
			reach = maxf(reach, o.length_squared())
		plain = terrain.room_at(g.anchor) >= sqrt(reach) + 0.5
	if plain:
		for o in offs:
			spots.append(g.anchor + right * o.x - g.facing * o.y)
	for i in (0 if on_wall or plain else alive.size()):
		var p := terrain.reachable_toward(g.anchor + right * offs[i].x - g.facing * offs[i].y, g.anchor)
		p = terrain.firm_toward(terrain.clamp_to_map(p, 0.5), g.anchor)
		# Places pulled back from a cliff or wall can land on top of each other: then the man can't get
		# in. Shift such a place to the nearest free spot round it.
		if _crowded(p, spots, spacing * 0.6):
			var found := false
			for ring in range(1, 4):
				for k in 8:
					var q := p + Vector2.from_angle(k * TAU / 8.0) * spacing * 0.7 * ring
					if terrain.reachable_toward(q, g.anchor).distance_to(q) < 0.05 and (not firm or terrain.footing(q)) and not _crowded(q, spots, spacing * 0.6):
						p = terrain.clamp_to_map(q, 0.5)
						found = true
						break
				if found:
					break
		spots.append(p)
	# Who stands where is kept until the formation turns a lot, changes shape or loses men; then each
	# place goes to the nearest man. Fixed places made the whole block wheel round its middle when it
	# turned, every man running across to the far side (zé, 2026-12-09: "weird spins when moving").
	var form := "%s%d" % [g.formation, g.files_now(maxi(alive.size(), 1), int(_r("line_width", 8)), int(_r("column_width", 2)))]
	var stale := g.slot_order.size() != alive.size() or g.slot_form != form \
			or absf(g.slot_facing.angle_to(g.facing)) > _r("slot_reassign_angle", 0.45)
	if not stale:
		for x in g.slot_order:
			if not x.on_field():
				stale = true
				break
	if stale:
		g.slot_order = _match_slots(alive, spots)
		g.slot_facing = g.facing
		g.slot_form = form
	g.slots.clear()
	for i in spots.size():
		g.slots[g.slot_order[i]] = spots[i]


func _ring_slots(g: BattleGroup, alive: Array[BattleSoldier]) -> void:
	## Encircle: places on a ring round the enemy group, just beyond its outer men, spread over an
	## arc as long as our men side by side (a full ring if there are enough), centred on our side.
	var tg := g.target_group
	var tc := tg.centroid()
	var r := 0.0
	for e in tg.soldiers:
		if e.on_field():
			r = maxf(r, e.pos.distance_to(tc))
	r += _reach(g) + _r("ring_gap", 0.4)
	g.ring_radius = r
	var n := alive.size()
	var arc := minf(TAU, n * _r("ring_spacing", 2.4) / r)
	var mid := (g.centroid() - tc).angle() if g.slot_form != "ring" else g.ring_mid
	g.ring_mid = mid
	var spots: Array[Vector2] = []
	var angles: Array[float] = []
	for i in n:
		var a := mid + ((i + 0.5) / n - 0.5) * arc if arc < TAU - 0.01 else mid + i * TAU / n
		angles.append(a)
		var p := tc + Vector2.from_angle(a) * r
		if not terrain.walkable(p):
			p = terrain.reachable_toward(p, tc)
		p = terrain.firm_toward(p, tc)
		spots.append(terrain.clamp_to_map(p, 0.5))
	if g.slot_form != "ring" or g.slot_order.size() != n or g.slot_order.any(func(x: BattleSoldier) -> bool: return not x.on_field()):
		# Each man takes the place on his own side of the ring: men sorted by their angle round the
		# enemy, relative to the middle of the arc, fill the places in the same order.
		var men := alive.duplicate()
		men.sort_custom(func(a: BattleSoldier, b: BattleSoldier) -> bool:
			return wrapf((a.pos - tc).angle() - mid, -PI, PI) < wrapf((b.pos - tc).angle() - mid, -PI, PI))
		g.slot_order = men
		g.slot_form = "ring"
	g.slots.clear()
	for i in n:
		g.slots[g.slot_order[i]] = spots[i]


func _ring_waypoint(s: BattleSoldier, g: BattleGroup, slot: Vector2) -> Vector2:
	## Walk round the enemy, not through it: while far round the ring from his place, a man heads for
	## a point a little further round on a wider circle.
	var tc := g.target_group.centroid()
	var r := g.ring_radius + _r("ring_walk_out", 1.5)
	var a := (s.pos - tc).angle()
	var to := wrapf((slot - tc).angle() - a, -PI, PI)
	if absf(to) < 0.5 or s.pos.distance_to(tc) > r + 6.0:
		return slot
	# He keeps to the way round he set out on: a man opposite his place used to change his mind every
	# step (left is nearer, no, right is) and walk back and forth (zé, 0.1.27).
	if s.ring_way == 0.0:
		s.ring_way = signf(to)
	if signf(to) != s.ring_way and absf(to) > PI * 0.6:
		to += TAU * s.ring_way
	return tc + Vector2.from_angle(a + clampf(to, -0.6, 0.6)) * r


func _update_squeeze(g: BattleGroup, n: int, spacing: float, right: Vector2) -> void:
	## Where the way is narrower than the front (a bridge, a gap between walls or cliffs, a narrow
	## ford) the formation goes through narrower and deeper, then opens out again, the way units do in
	## Total War, instead of its outer men piling up against the edges (zé, 2026-12-09).
	if n <= 1 or phase == "deploy":
		g.squeeze = 0
		return
	var own := g._width(n, int(_r("line_width", 8)), int(_r("column_width", 2)))
	if own <= 1:
		g.squeeze = 0
		return
	var limit := own * spacing * 0.5 + 1.0
	var free := terrain.free_width(g.anchor, right, limit)
	var ranks := ceili(n / float(own))
	free = minf(free, terrain.free_width(g.anchor - g.facing * spacing * ranks * 0.5, right, limit))
	if not g.waypoints.is_empty():
		var ahead := g.anchor + (g.waypoints[0] - g.anchor).limit_length(2.5)
		free = minf(free, terrain.free_width(ahead, right, limit))
	if free <= 0.0:
		return
	var cur := g.files_now(n, int(_r("line_width", 8)), int(_r("column_width", 2)))
	# Narrow at once; widen only with room to spare, so the front doesn't flicker at an edge.
	var fit := clampi(int((free - _r("squeeze_margin", 0.4)) / spacing) + 1, 1, own)
	if fit > cur:
		fit = clampi(int((free - _r("widen_margin", 1.2)) / spacing) + 1, cur, own)
	g.squeeze = 0 if fit >= own else fit


func _crowded(p: Vector2, spots: Array[Vector2], d: float) -> bool:
	for q in spots:
		if q.distance_squared_to(p) < d * d:
			return true
	return false


func _match_slots(men: Array[BattleSoldier], spots: Array[Vector2]) -> Array[BattleSoldier]:
	## Each place, front rank first, takes the nearest man still free (greedy; groups are small).
	var out: Array[BattleSoldier] = []
	var free := men.duplicate()
	for p in spots:
		var best := 0
		var best_d := INF
		for k in free.size():
			var dd: float = (free[k] as BattleSoldier).pos.distance_squared_to(p)
			if dd < best_d:
				best_d = dd
				best = k
		out.append(free[best])
		free.remove_at(best)
	# The last places got whoever was left, often from the far side. Swap pairs while that shortens the
	# walks: nobody crosses the whole line to reach his place (zé, 0.1.28).
	for pass_n in 4:
		var swapped := false
		for i in out.size():
			for j in range(i + 1, out.size()):
				var a := out[i].pos
				var b := out[j].pos
				if a.distance_squared_to(spots[j]) + b.distance_squared_to(spots[i]) \
						< a.distance_squared_to(spots[i]) + b.distance_squared_to(spots[j]) - 0.01:
					var t := out[i]
					out[i] = out[j]
					out[j] = t
					swapped = true
		if not swapped:
			break
	return out
