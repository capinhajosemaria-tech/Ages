class_name BattleAIMoves
extends RefCounted
## What any group of the AI's can do whatever the plan: pick a foe, attack, shoot and keep away from
## melee, find ground to stand on. The plans are in BattleAIDefence and BattleAIAttack; BattleAI picks
## between them.

var team := 1
## Groups before this one are not its own: they ran from an earlier wave (BattleWaves).
var first_id := 0
## "attack": the AI comes at the player (defence maps). "defend": it holds its ground (attack maps).
var posture := "attack"
## balanced, aggressive (no probing, sallies early), cautious (long probing, never sallies),
## flanking (half the melee troops go round the sides).
var style := "balanced"
var plan := ""
var plan_since := 0.0
var fleeing := false
## Defence: the place we hold (centre of the first posts) and its radius; entrances re-read every few s.
var _core := Vector2.INF
var _core_r := 10.0
var _next_defence := 0.0
## How far the enemy was when we halted (if he comes closer, we go in).
var _halt_dist := 0.0
var _column := false
## The melee group held back as a reserve (group id, -1 for none yet).
var _reserve_id := -1
## The march's guide point, when it last moved, and the line's direction.
var _ref := Vector2.INF
var _ref_t := 0.0
var _ref_dir := Vector2.ZERO
## Entrances in use: [{"at": Vector2, "out": Vector2 (facing outwards), "men": int (foes coming)}].
var entrances: Array = []
var _next := 0.0


func _match_width(sim: BattleSim, melee: Array[BattleGroup], right: Vector2, gap: float) -> void:
	## zé 0.1.23: the AI's melee line is as wide as the enemy's front (its melee men, measured across
	## our line of march), split between our groups by size; the column logic still narrows it.
	var lo := INF
	var hi := -INF
	for f in sim.groups:
		if f.team == team or not f.can_fight() or f.is_ranged() or sim.is_hidden(f):
			continue
		for s in f.soldiers:
			if s.on_field():
				var x := s.pos.dot(right)
				lo = minf(lo, x)
				hi = maxf(hi, x)
	if hi <= lo or melee.is_empty():
		return
	var spacing := float(sim.rules.get("spacing", 1.4))
	var total := 0
	for g in melee:
		total += g.alive_count()
	var width := maxf(hi - lo - gap * (melee.size() - 1), spacing * 3.0)
	for g in melee:
		var n := g.alive_count()
		g.files = clampi(int(round(width * n / float(total) / spacing)) + 1, mini(3, n), n)


func _walkable_near(t: BattleTerrain, p: Vector2, from: Vector2) -> Vector2:
	## The place itself if men can get there by any route (they walk round a wall or a hut), else
	## the nearest such spot around it. Clipping the straight line instead (reachable_toward) kept a
	## group behind a field wall forever and the army piled up there (zé, 2026-12-09).
	# Firm ground only (0.1.28, zé: groups glitched on the valley walls), unless we already stand on a slope.
	var steep_ok := not t.footing(from)
	if (t.footing(p) or steep_ok and t.walkable(p)) and t.reachable(from, p):
		return p
	for r in [2.0, 4.0, 6.0, 9.0, 12.0]:
		for k in 8:
			var q: Vector2 = p + Vector2.RIGHT.rotated(TAU * k / 8.0) * r
			if (t.footing(q) or steep_ok and t.walkable(q)) and t.reachable(from, q):
				return q
	return t.firm_toward(t.reachable_toward(p, from), from)


func _line_w(sim: BattleSim, g: BattleGroup) -> float:
	## Frontage of the group in line, whatever formation it is in now.
	var n := mini(maxi(g.alive_count(), 1), g.files if g.files > 0 else int(sim.rules.get("line_width", 8)))
	return maxf(n - 1, 0) * float(sim.rules.get("spacing", 1.4))


func _along(from: Vector2, path: Array[Vector2], dist: float) -> Vector2:
	## The point dist m along from -> path.
	var prev := from
	var left := dist
	for q in path:
		var seg := prev.distance_to(q)
		if seg >= left:
			return prev.lerp(q, left / maxf(seg, 0.001))
		left -= seg
		prev = q
	return prev


func _free_width(t: BattleTerrain, p: Vector2, right: Vector2) -> float:
	## Walkable width across the march at p (up to 30 m each side).
	var w := 0.0
	for side in [-1.0, 1.0]:
		var k := 1.0
		while k <= 30.0:
			var q: Vector2 = p + right * side * k
			if not t.walkable(q):
				break
			k += 1.0 + floorf(t.room_at(q))
		w += minf(k, 31.0) - 1.0
	return w + 1.0


func _on_our_bank(sim: BattleSim, p: Vector2) -> bool:
	var t := sim.terrain
	if not t.has_river:
		return (p.y - sim.midline) * sim.edge_dir(team).y > float(sim.rules.get("ai_exposed_margin", 4))
	return t.bank_side(p) == sim.edge_dir(team).y and absf(p.y - t.river_center(p.x)) > t.river_hw + float(sim.rules.get("ai_exposed_margin", 4))


func _exposed(sim: BattleSim, foes: Array[BattleGroup]) -> Array[BattleGroup]:
	## Player groups that came over to our side: fair game for the melee troops.
	var out: Array[BattleGroup] = []
	for f in foes:
		if _on_our_bank(sim, f.anchor):
			out.append(f)
	return out


func _floor_height(sim: BattleSim, mine: Array[BattleGroup]) -> float:
	## Typical ground height of our own army (the valley floor, the plain).
	var hs: Array[float] = []
	for g in mine:
		hs.append(sim.terrain.height(g.centroid()))
	hs.sort()
	return hs[hs.size() / 2] if not hs.is_empty() else 0.0


func _main_target(sim: BattleSim, g: BattleGroup, foes: Array[BattleGroup]) -> BattleGroup:
	## The main body goes for the enemy's fighting line on level ground, not for troops up a slope.
	var best: BattleGroup = null
	var best_cost := INF
	var my_h := sim.terrain.height(g.centroid())
	for f in foes:
		var c := f.centroid()
		var cost := g.anchor.distance_to(c) + maxf(0.0, sim.terrain.height(c) - my_h) * 10.0
		if f.is_ranged():
			cost += 20.0
		if cost < best_cost:
			best_cost = cost
			best = f
	return best


func _think_group(sim: BattleSim, g: BattleGroup, foes: Array[BattleGroup], exposed: Array[BattleGroup]) -> void:
	if g.ai_role == "detach":
		var prey: BattleGroup = sim.groups[g.ai_target_id] if g.ai_target_id < sim.groups.size() else null
		if prey != null and prey.can_fight():
			if g.order != "attack" or g.target_group != prey:
				sim.order_attack(g, prey)
			g.ai_state = "detach"
			return
		g.ai_role = ""
	var target := _nearest(foes, g.anchor, false)
	var d := g.anchor.distance_to(target.anchor)
	if sim.time < g.hold_until and d > 25.0:
		if g.order != "hold":
			sim.order_hold(g)
		g.ai_state = "hold"
		return
	if g.is_ranged():
		_think_shooter(sim, g, foes)
		return
	# Melee: fall on whoever crossed over; otherwise follow the plan.
	if not exposed.is_empty():
		var bait := _nearest(exposed, g.anchor, false)
		if bait.centroid().distance_to(g.anchor) < float(sim.rules.get("ai_punish_range", 35)):
			_attack(sim, g, bait)
			g.ai_state = "punish"
			return
	if g.shield_wall:
		sim.use_ability(g, "shield_wall")
	var flanks: bool = g.unit.get("flanker", false) or (style == "flanking" and g.id % 2 == 1)
	if flanks and not g.ai_flanked and d > 12.0:
		sim.order_flank(g, target)
		g.ai_flanked = true
		g.ai_state = "flank"
		return
	if g.order == "flank":
		return
	_assault(sim, g, foes)


func _think_shooter(sim: BattleSim, g: BattleGroup, foes: Array[BattleGroup]) -> void:
	var melee := _nearest(foes, g.anchor, true)
	if melee != null and g.anchor.distance_to(melee.anchor) < float(sim.rules.get("ai_kite_distance", 7)):
		# Step back towards our own side: a chasing player leaves his position (and gets exposed).
		var away := ((g.anchor - melee.anchor).normalized() + sim.edge_dir(team) * 0.7).normalized()
		sim.order_move(g, _walkable_near(sim.terrain, sim.terrain.clamp_to_map(g.anchor + away * 10.0, 3.0), g.anchor), -away)
		g.ai_state = "kite"
		return
	if g.order == "move" and g.ai_state in ["kite", "step_up"]:
		return
	if g.order == "attack" and g.ai_state == "close_in" and g.target_group != null and g.target_group.on_field() \
			and g.anchor.distance_to(g.target_group.centroid()) > float(g.unit.get("range", 20)) * 0.9:
		return
	# Shoot at the player's melee line if there is one (that is the point of probing), else the nearest.
	var target := _nearest(foes, g.anchor, true) if plan in ["march", "halt"] else null
	if target == null:
		target = _nearest(foes, g.anchor, false)
	var reach := float(g.unit.get("range", 20))
	var d := g.anchor.distance_to(target.centroid())
	if d > reach * 0.95:
		var spot := _firing_spot(sim, g, target, reach * 0.85)
		if spot.distance_to(g.anchor) < 3.0:
			# Out of range from our side: walk over to shoot (and step back if chased).
			if g.order != "attack" or g.target_group != target:
				sim.order_attack(g, target)
			g.ai_state = "close_in"
			return
		sim.order_move(g, spot, (target.centroid() - spot).normalized())
		g.ai_state = "step_up"
		return
	g.ai_state = "shoot"
	if g.order != "guard" and g.order != "hold":
		sim.order_hold(g)
	for id in ["volley", "rapid_fire", "aimed_shot"]:
		if sim.can_use(g, id, target) == "":
			sim.use_ability(g, id, target)
			break


func _firing_spot(sim: BattleSim, g: BattleGroup, target: BattleGroup, dist: float) -> Vector2:
	## A point at the given distance from the target, on our side of the river when it can be.
	var t := sim.terrain
	var tc := target.centroid()
	var dir := (g.anchor - tc).normalized()
	if dir == Vector2.ZERO:
		dir = sim.edge_dir(team)
	# Read the ground: of the spots at this distance on our side, take the highest one we can walk to.
	if style == "aggressive":
		dir = dir.rotated(deg_to_rad(float((g.id % 3) - 1) * 35.0))  # scattered round the target
	var best := tc + dir * dist
	var best_score := -INF
	for deg in [0.0, -20.0, 20.0, -40.0, 40.0]:
		var p := tc + dir.rotated(deg_to_rad(deg)) * dist
		if t.has_river and t.bank_side(p) != t.bank_side(g.anchor):
			# Shoot across the water instead of wading over.
			p.y = t.river_center(p.x) + t.bank_side(g.anchor) * (t.river_hw + 1.5)
		p = t.out_of_deep(t.clamp_to_map(p, 3.0), g.anchor)
		if not t.reachable(g.anchor, p):
			continue
		var score := t.height(p) - absf(deg) * 0.05
		if score > best_score and not _too_steep(sim, g.anchor, p):
			best_score = score
			best = p
	return t.out_of_deep(t.clamp_to_map(best, 3.0), g.anchor)


func _assault(sim: BattleSim, g: BattleGroup, foes: Array[BattleGroup], given: BattleGroup = null) -> void:
	## Cross at the ford given to this group (spread over all fords), then attack the nearest enemy.
	var t := sim.terrain
	if t.has_river and t.fords.size() > 1 and _on_our_bank(sim, g.anchor) and g.ai_ford < 0:
		g.ai_ford = _pick_ford(sim, g)
	if t.has_river and g.ai_ford >= 0 and t.bank_side(g.anchor) == sim.edge_dir(team).y and not t.in_river(g.anchor):
		var fx := float(t.fords[g.ai_ford]["x"])
		var far_side := t.river_center(fx) - sim.edge_dir(team).y * (t.river_hw + 3.0)
		var target := given if given != null else _main_target(sim, g, foes)
		if given == null and target.centroid().distance_to(Vector2(fx, far_side)) > 40.0:
			target = _nearest_to(foes, Vector2(fx, far_side))
		var gate := Vector2(fx, t.river_center(fx) + sim.edge_dir(team).y * (t.river_hw + 2.0))
		if g.anchor.distance_to(gate) > 4.0:
			if g.order != "move" or g.waypoints.is_empty() or g.waypoints.back().distance_to(gate) > 1.0:
				sim.order_move(g, gate, -sim.edge_dir(team))
			g.ai_state = "to_ford"
			return
		_attack(sim, g, target)
		g.ai_state = "cross"
		return
	_attack(sim, g, given if given != null else _main_target(sim, g, foes))
	g.ai_state = "advance"


func _pick_ford(sim: BattleSim, g: BattleGroup) -> int:
	## The ford that is near and not already crowded with our groups.
	var t := sim.terrain
	var load: Array[int] = []
	load.resize(t.fords.size())
	for o in sim.groups:
		if o.team == team and o.can_fight() and o.ai_ford >= 0 and o != g:
			load[o.ai_ford] += o.alive_count()
	var best := 0
	var best_cost := INF
	for i in t.fords.size():
		var fx := float(t.fords[i]["x"])
		var cost := absf(g.anchor.x - fx) + float(load[i]) * (8.0 if style == "flanking" else 2.5)
		if cost < best_cost:
			best_cost = cost
			best = i
	return best


func _attack(sim: BattleSim, g: BattleGroup, target: BattleGroup) -> void:
	if sim.can_use(g, "fury") == "" and g.anchor.distance_to(target.centroid()) < 12.0:
		sim.use_ability(g, "fury")
	# No charging into a line standing braced to meet it (it costs every charger a blow for nothing);
	# charge what is walking, shooting or open from the side (0.1.22).
	if sim.can_use(g, "charge", target) == "" and (g.reckless or not sim.is_braced(target, g.anchor) and not _braced_front(sim, g, target)):
		sim.use_ability(g, "charge", target)
		return
	if g.order != "attack" or g.target_group != target:
		sim.order_attack(g, target)


func _braced_front(sim: BattleSim, g: BattleGroup, target: BattleGroup) -> bool:
	## A line on Hold or in a Shield Wall, seen from the front: a charge into it is suicide (audit).
	return (target.stance == "defensive" or target.shield_wall) and not target.is_ranged() \
		and sim.side_of_attack(target, g.anchor) == 0


func _too_steep(sim: BattleSim, from: Vector2, to: Vector2) -> bool:
	## A spot on a steep slope, or reached only over one (zé 0.1.23: the AI climbed the valley walls).
	var t := sim.terrain
	var lim := float(sim.rules.get("ai_max_climb", 0.7))
	return t.slope_at(to) > t.route_steep or t.route_steepness(from, to) > lim


func _missile_margin(sim: BattleSim, at: Vector2, foes: Array[BattleGroup]) -> float:
	## How far "at" is outside the range of the nearest enemy missile group (negative: inside it).
	var m := INF
	for f in foes:
		if f.is_ranged():
			m = minf(m, f.centroid().distance_to(at) - float(f.unit.get("range", 20)))
	return m


func _nearest(groups: Array[BattleGroup], at: Vector2, melee_only: bool) -> BattleGroup:
	var best: BattleGroup = null
	var best_d := INF
	for g in groups:
		if melee_only and g.is_ranged():
			continue
		var d := g.anchor.distance_to(at)
		if d < best_d:
			best_d = d
			best = g
	return best


func _nearest_to(groups: Array[BattleGroup], at: Vector2) -> BattleGroup:
	return _nearest(groups, at, false)
