class_name BattleAIAttack
extends BattleAIDefence
## Attacking: the march as one body, the halt, the charge, targets, flanks and the reserve.
## See BattleAIMoves.

## Storming through a gateway (BattleAISiege): nobody is kept back, no second wave, nobody sent round.
var _storming := false


func _think_attack(sim: BattleSim, mine: Array[BattleGroup], foes: Array[BattleGroup], ratio: float) -> void:
	## A battle the way armies fought (zé, 2026-12-09: "it should attack realistically"):
	## march  - the army comes on as one line, melee abreast in front, missile troops behind, one melee
	##          group kept back as a reserve when there are four or more; nobody walks backwards to
	##          take a place, a group that is ahead waits for the line.
	## halt   - the skirmish: in missile range the line stops, the missile troops go out in front and
	##          shoot for a while (not when aggressive or overwhelming).
	## engage - the assault: each melee group goes for the enemy group facing it along the line, spare
	##          groups go round the open ends, and the reserve goes in after a while where it is needed.
	if not plan in ["march", "halt", "engage"]:
		plan = "march"
		plan_since = sim.time
	var melee: Array[BattleGroup] = []
	var shooters: Array[BattleGroup] = []
	for g in mine:
		if g.ai_role == "detach":
			_think_group(sim, g, foes, [])
		elif g.is_ranged():
			shooters.append(g)
		else:
			melee.append(g)
	var body: Array[BattleGroup] = melee if not melee.is_empty() else shooters
	var mid := Vector2.ZERO
	for g in body:
		mid += g.anchor
	mid /= body.size()
	var target := _nearest(foes, mid, true)
	if target == null:
		target = _nearest(foes, mid, false)
	# In a column the march is led from its head (the group nearest the enemy); in line, its middle.
	var front := mid
	if _column:
		var best_d := INF
		for g in body:
			var dd := g.anchor.distance_to(target.centroid())
			if dd < best_d:
				best_d = dd
				front = g.anchor
	var dist := INF
	for f in foes:
		dist = minf(dist, f.centroid().distance_to(front))
	var contact := false
	for g in melee:
		if sim.time - g.last_contact < 2.0 or sim.time - g.last_hit < 2.0:
			contact = true
	# The reserve: one melee group held back, chosen once.
	if _storming:
		_reserve_id = -1
	elif melee.size() >= int(sim.rules.get("ai_reserve_from", 4)) and _reserve_id < 0:
		var smallest := melee[0]
		for g in melee:
			if g.alive_count() < smallest.alive_count():
				smallest = g
		_reserve_id = smallest.id
	var reserve: BattleGroup = null
	for g in melee:
		if g.id == _reserve_id:
			reserve = g
	if reserve != null and melee.size() > 1:
		melee.erase(reserve)
	var skirmish_r := float(sim.rules.get("ai_halt_range", 34))
	var charge_r := float(sim.rules.get("ai_charge_range", 24))
	match plan:
		"march":
			# zé 0.1.23: the line stops 6-15 m from the enemy (ai_halt_max), or a little further out if
			# that keeps it just outside the enemy's missile range (up to skirmish_r); then attacks.
			var halt_here := dist <= float(sim.rules.get("ai_halt_max", 15)) \
				or (dist <= skirmish_r and _missile_margin(sim, front, foes) <= float(sim.rules.get("ai_halt_margin", 2)))
			if halt_here and style != "aggressive" and ratio < float(sim.rules.get("ai_overwhelm_ratio", 2.5)):
				plan = "halt"
				plan_since = sim.time
				_halt_dist = dist
			elif (style == "aggressive" and dist <= charge_r) or (melee.is_empty() and reserve == null):
				plan = "engage"
				plan_since = sim.time
		"halt":
			var wait := float(sim.rules.get("ai_halt_time", 4)) * (2.0 if style == "cautious" else 1.0)
			if shooters.is_empty():
				wait = minf(wait, 4.0)
			if sim.time - plan_since > wait or dist < _halt_dist - 8.0:
				plan = "engage"
				plan_since = sim.time
	if contact and plan != "engage":
		plan = "engage"
		plan_since = sim.time
	if not _storming and plan != "march" and dist < float(sim.rules.get("ai_detach_range", 45)):
		_send_detachments(sim, mine, foes)
	var exposed := _exposed(sim, foes)
	for g in mine:
		if g.ai_role != "detach" and plan != "march":
			g.pace_cap = 0.0
	if plan == "march":
		# A player group that comes over to us while we march gets hit by the nearest melee group.
		for g in melee.duplicate():
			if exposed.is_empty():
				break
			var bait := _nearest(exposed, g.anchor, false)
			if bait.centroid().distance_to(g.anchor) < float(sim.rules.get("ai_punish_range", 35)):
				g.pace_cap = 0.0
				_attack(sim, g, bait)
				g.ai_state = "punish"
				melee.erase(g)
				break
	match plan:
		"march":
			_march(sim, melee, shooters, reserve, front, target)
		"halt":
			for g in melee + ([reserve] if reserve != null else []):
				if g.ai_role == "detach":
					continue
				if not exposed.is_empty():
					var bait := _nearest(exposed, g.anchor, false)
					if bait.centroid().distance_to(g.anchor) < float(sim.rules.get("ai_punish_range", 35)):
						_attack(sim, g, bait)
						g.ai_state = "punish"
						continue
				if g.order != "hold":
					sim.order_hold(g)
				g.desired_facing = (target.centroid() - g.anchor).normalized()
				g.ai_state = "halt"
			for g in shooters:
				_think_shooter(sim, g, foes)
		"engage":
			var pairs := _assign_targets(sim, melee, foes, mid)
			var held := _second_wave(sim, melee, plan_since)
			for g in melee:
				if g.ai_role == "detach":
					continue
				if held.has(g):
					# Second wave: stand in line facing the enemy while the first wave goes in; fight
					# whoever comes at it, go in once released (_second_wave).
					if not exposed.is_empty():
						var bait := _nearest(exposed, g.anchor, false)
						if bait.centroid().distance_to(g.anchor) < float(sim.rules.get("ai_punish_range", 35)) * 0.5:
							_attack(sim, g, bait)
							g.ai_state = "punish"
							continue
					if g.order != "hold" and g.order != "attack":
						sim.order_hold(g)
						g.desired_facing = (target.centroid() - g.anchor).normalized()
					g.ai_state = "second_wave"
					continue
				var job: Array = pairs.get(g, [])
				if job.is_empty():
					_think_group(sim, g, foes, exposed)
					continue
				var tg: BattleGroup = job[0]
				if job[1] == "flank":
					if g.order != "flank" and not g.ai_flanked:
						sim.order_flank(g, tg)
						g.ai_flanked = true
						g.ai_state = "flank"
						continue
					if g.order == "flank":
						continue
				_assault(sim, g, foes, tg)
				g.ai_state = "assault"
			if reserve != null and reserve.ai_role != "detach":
				_think_reserve(sim, reserve, melee, foes, mid, target)
			for g in shooters:
				_think_shooter(sim, g, foes)


var _wave1: Dictionary = {}
var _wave_since := -1.0
var _wave_released := false


func _second_wave(sim: BattleSim, melee: Array[BattleGroup], since: float) -> Dictionary:
	## zé 0.1.23: the first wave (or everyone, in a small army or an aggressive one) charges; the rest
	## hold until ai_second_wave_time s have passed, the first wave is badly hurt, or none is left.
	## Returns the groups still held back.
	var held := {}
	if style == "aggressive" or _storming or _wave_released or melee.size() <= int(sim.rules.get("ai_wave_all_upto", 2)):
		return held
	if _wave_since != since:
		_wave_since = since
		_wave1.clear()
		var right := Vector2.ZERO
		var c := Vector2.ZERO
		for g in melee:
			c += g.anchor
		c /= melee.size()
		var fdir := -sim.edge_dir(team)
		right = Vector2(-fdir.y, fdir.x)
		var sorted := melee.duplicate()
		sorted.sort_custom(func(a: BattleGroup, b: BattleGroup) -> bool:
			return absf((a.anchor - c).dot(right)) < absf((b.anchor - c).dot(right)))
		for i in ceili(melee.size() / 2.0):
			_wave1[sorted[i].id] = true
	var alive := 0
	var start := 0
	for g in melee:
		if _wave1.has(g.id):
			alive += g.alive_count()
			start += g.start_size
	if sim.time - since > float(sim.rules.get("ai_second_wave_time", 10)) or alive == 0 \
			or alive < start * float(sim.rules.get("ai_second_wave_losses", 0.7)):
		_wave_released = true
		return held
	for g in melee:
		if not _wave1.has(g.id):
			held[g] = true
	return held


func _assign_targets(sim: BattleSim, melee: Array[BattleGroup], foes: Array[BattleGroup], mid: Vector2) -> Dictionary:
	## group -> [enemy group, "front" | "flank"]. Our groups and the enemy's are taken in order along
	## the line, so each meets the one in front of it instead of all piling onto the nearest; a group
	## keeps its foe while that foe stands. Spare groups at the ends go round the open flank.
	var out := {}
	var targets: Array[BattleGroup] = []
	for f in foes:
		if not f.is_ranged():
			targets.append(f)
	if targets.is_empty():
		targets = foes.duplicate()
	var fc := Vector2.ZERO
	for f in targets:
		fc += f.centroid()
	fc /= targets.size()
	var dir := (fc - mid).normalized()
	if dir == Vector2.ZERO:
		dir = -sim.edge_dir(team)
	var right := Vector2(-dir.y, dir.x)
	var load := {}
	for f in targets:
		load[f] = 0
	var free: Array[BattleGroup] = []
	for g in melee:
		var old: BattleGroup = sim.groups[g.ai_target_id] if g.ai_target_id >= 0 and g.ai_target_id < sim.groups.size() else null
		if old != null and old.can_fight() and load.has(old) and g.ai_role == "line":
			out[g] = [old, "flank" if g.order == "flank" else "front"]
			load[old] += 1
		else:
			free.append(g)
	free.sort_custom(func(a: BattleGroup, b: BattleGroup) -> bool: return a.anchor.dot(right) < b.anchor.dot(right))
	var by_side := targets.duplicate()
	by_side.sort_custom(func(a: BattleGroup, b: BattleGroup) -> bool: return a.centroid().dot(right) < b.centroid().dot(right))
	var cap := ceili(float(melee.size()) / targets.size())
	for g in free:
		var best: BattleGroup = null
		var best_cost := INF
		for f in targets:
			var lat := absf(f.centroid().dot(right) - g.anchor.dot(right))
			var cost := lat + g.anchor.distance_to(f.centroid()) * 0.3 + float(load[f]) * 25.0
			if load[f] >= cap:
				cost += 1000.0
			if cost < best_cost:
				best_cost = cost
				best = f
		var how := "front"
		# Our outermost spare group, when the enemy's end group already has a foe in front, goes
		# round that end (also every second group in the "flanking" style).
		if load[best] > 0 and (best == by_side[0] or best == by_side[by_side.size() - 1]) or (style == "flanking" and free.find(g) % 2 == 1):
			# Only where there is ground to go round (not in a pass between cliffs).
			var side := -1.0 if best == by_side[0] and by_side.size() > 1 else 1.0
			if by_side.size() == 1:
				side = signf(g.anchor.dot(right) - best.centroid().dot(right))
				if side == 0.0:
					side = 1.0
			var round_p := best.centroid() + right * side * (_line_w(sim, best) * 0.5 + 8.0)
			if sim.terrain.footing(round_p) and sim.terrain.reachable(g.anchor, round_p):
				how = "flank"
		load[best] += 1
		g.ai_target_id = best.id
		g.ai_role = "line"
		g.ai_flanked = false
		out[g] = [best, how]
	return out


func _think_reserve(sim: BattleSim, r: BattleGroup, line: Array[BattleGroup], foes: Array[BattleGroup], mid: Vector2, target: BattleGroup) -> void:
	## Held behind the middle of the line; goes in after ai_reserve_delay s of fighting (or when the
	## line is gone): against an enemy group nobody is fighting, else behind our weakest group's foe.
	var since := sim.time - plan_since
	var hit := sim.time - r.last_contact < 2.0 or sim.time - r.last_hit < 2.0
	if since < float(sim.rules.get("ai_reserve_delay", 10)) and not line.is_empty() and not hit:
		var back := mid - (target.centroid() - mid).normalized() * float(sim.rules.get("ai_reserve_back", 12))
		back = _walkable_near(sim.terrain, sim.terrain.clamp_to_map(back, 3.0), r.anchor)
		if r.anchor.distance_to(back) > 3.0:
			if r.order != "move" or r.waypoints.is_empty() or r.waypoints.back().distance_to(back) > 2.0:
				sim.order_move(r, back, (target.centroid() - back).normalized())
		elif r.order != "hold":
			sim.order_hold(r)
		r.ai_state = "reserve"
		return
	if r.order == "attack" and r.target_group != null and r.target_group.can_fight():
		return
	var engaged := {}
	for g in line:
		if g.target_group != null:
			engaged[g.target_group] = true
	var pick: BattleGroup = null
	var best_d := INF
	for f in foes:
		if not engaged.has(f) and not f.is_ranged() and f.centroid().distance_to(r.anchor) < best_d:
			best_d = f.centroid().distance_to(r.anchor)
			pick = f
	if pick == null:
		var weakest: BattleGroup = null
		for g in line:
			if g.target_group != null and (weakest == null or g.morale / g.max_morale < weakest.morale / weakest.max_morale):
				weakest = g
		if weakest != null:
			sim.order_flank(r, weakest.target_group)
			r.ai_state = "reserve_in"
			return
		pick = _nearest(foes, r.anchor, false)
	_assault(sim, r, foes, pick)
	r.ai_state = "reserve_in"


func _march(sim: BattleSim, melee: Array[BattleGroup], shooters: Array[BattleGroup], reserve: BattleGroup, front: Vector2, target: BattleGroup) -> void:
	## Move the army as one body toward the enemy at the pace of the slowest group: melee in line at
	## the front, missile troops behind, the reserve behind the middle; through a narrow way in
	## column, each group following the one ahead. A group never walks back to take its place: if it
	## is ahead of it, it waits facing the enemy until the line comes up.
	var t := sim.terrain
	# The line's guide point walks toward the enemy at the march pace on its own, so the army keeps
	# coming on steadily instead of every group waiting for the middle; it never gets more than
	# ai_march_slack m ahead of the army's middle, so stragglers close up.
	var slow0 := INF
	for g in melee + shooters:
		slow0 = minf(slow0, float(g.unit.get("speed", 3)) * float(sim.rules.get("walk_mult", 0.6)))
	if reserve != null:
		slow0 = minf(slow0, float(reserve.unit.get("speed", 3)) * float(sim.rules.get("walk_mult", 0.6)))
	var pace0 := slow0 * (float(sim.rules.get("ai_march_pace_aggressive", 1.0)) if style == "aggressive" else float(sim.rules.get("ai_march_pace", 0.75)))
	if _ref == Vector2.INF or sim.time - _ref_t > 5.0:
		_ref = front
		_ref_t = sim.time
	var path := t.route(_ref, target.centroid())
	var step := pace0 * (sim.time - _ref_t)
	_ref_t = sim.time
	var ahead_of_body := (_ref - front).dot((target.centroid() - front).normalized())
	if ahead_of_body < float(sim.rules.get("ai_march_slack", 6)):
		_ref = _along(_ref, path, step)
		path = t.route(_ref, target.centroid())
	var lead := float(sim.rules.get("ai_march_lead", 7)) * 0.5
	var p := _along(_ref, path, lead)
	var dir := (_along(_ref, path, 12.0) - _ref).normalized()
	if dir == Vector2.ZERO:
		dir = -sim.edge_dir(team)
	# Turn the line gently: a sharp change of direction swung the whole line round.
	if _ref_dir != Vector2.ZERO:
		dir = _ref_dir.lerp(dir, 0.35).normalized()
	_ref_dir = dir
	var right := Vector2(-dir.y, dir.x)
	var gap := float(sim.rules.get("ai_march_gap", 2.5))
	_match_width(sim, melee, right, gap)
	var need := 0.0
	for g in melee:
		need += _line_w(sim, g) + gap
	var ahead := _along(front, path, lead + 10.0)
	var room := minf(_free_width(t, p, right), _free_width(t, ahead, right))
	var narrow := minf(need, float(sim.rules.get("ai_column_room", 26)))
	_column = room < narrow * (1.2 if _column else 1.0)
	var column := _column
	var all := melee + shooters
	if reserve != null:
		all.append(reserve)
	var slow := INF
	for g in all:
		slow = minf(slow, float(g.unit.get("speed", 3)) * float(sim.rules.get("walk_mult", 0.6)))
	var pace := slow * (float(sim.rules.get("ai_march_pace_aggressive", 1.0)) if style == "aggressive" else float(sim.rules.get("ai_march_pace", 0.75)))
	melee.sort_custom(func(a: BattleGroup, b: BattleGroup) -> bool: return a.anchor.dot(right) < b.anchor.dot(right))
	shooters.sort_custom(func(a: BattleGroup, b: BattleGroup) -> bool: return a.anchor.dot(right) < b.anchor.dot(right))
	var behind := float(sim.rules.get("ai_ranged_behind", 10))
	var marks: Array[Vector2] = []
	var order: Array[BattleGroup] = []
	if column:
		# Head first (the group furthest along), each next one 8 m behind the one before it.
		var queue := all.duplicate()
		queue.sort_custom(func(a: BattleGroup, b: BattleGroup) -> bool: return a.anchor.distance_to(target.centroid()) < b.anchor.distance_to(target.centroid()))
		var prev := p
		for g in queue:
			marks.append(prev)
			order.append(g)
			prev = (g.anchor if marks.size() > 1 else p) - dir * 8.0
	else:
		var x := -need * 0.5
		for g in melee:
			var w := _line_w(sim, g)
			marks.append(p + right * (x + w * 0.5))
			order.append(g)
			x += w + gap
		var n := shooters.size()
		for i in n:
			# Aggressive: missile troops come on behind and spread wide to shoot from many sides.
			marks.append(p - dir * behind + right * ((i - (n - 1) * 0.5) * (18.0 if style == "aggressive" else 10.0)))
			order.append(shooters[i])
		if reserve != null:
			marks.append(p - dir * behind * 1.6)
			order.append(reserve)
	for i in order.size():
		var g := order[i]
		var mark := _walkable_near(t, t.clamp_to_map(marks[i], 3.0), g.anchor)
		g.pace_cap = pace
		var want := "column" if column else "line"
		if g.formation != want:
			sim.set_formation(g, want)
		if (mark - g.anchor).dot(dir) < -2.0:
			# Ahead of its place: wait for the others instead of walking back.
			if g.order != "hold":
				sim.order_hold(g)
			g.desired_facing = dir
			g.ai_state = "wait"
			continue
		if g.order != "move" or g.waypoints.is_empty() or g.waypoints.back().distance_to(mark) > 1.5:
			sim.order_move(g, mark, dir)
		g.ai_state = "column" if column else "march"


func _send_detachments(sim: BattleSim, mine: Array[BattleGroup], foes: Array[BattleGroup]) -> void:
	## Missile troops perched on high ground get a small party split off a big melee group,
	## while the main body goes up the middle (José, 2026-12-08).
	var base := _floor_height(sim, mine)
	var sent := 0
	for g in mine:
		if g.ai_role == "detach":
			sent += 1
	for f in foes:
		if sent >= int(sim.rules.get("ai_max_detachments", 2)):
			return
		if not f.is_ranged() or sim.terrain.height(f.centroid()) - base < float(sim.rules.get("ai_high_ground", 4)):
			continue
		var anyone_can_reach := false
		for g in mine:
			if not g.is_ranged() and sim.terrain.reachable(g.anchor, f.centroid()):
				anyone_can_reach = true
				break
		if not anyone_can_reach:
			continue
		var taken := false
		for g in mine:
			if g.ai_role == "detach" and g.ai_target_id == f.id:
				taken = true
		if taken:
			continue
		var big: BattleGroup = null
		for g in mine:
			if not g.is_ranged() and g.ai_role == "" and g.alive_count() >= int(sim.rules.get("ai_split_min", 8)) \
					and (big == null or g.alive_count() > big.alive_count()):
				big = g
		if big == null:
			return
		var party := sim.split_group(big)
		if party == null:
			return
		party.ai_role = "detach"
		party.ai_target_id = f.id
		party.ai_state = "detach"
		sim.order_attack(party, f)
		sent += 1
