class_name BattleAI
extends RefCounted
## Enemy army AI with a plan, rethought every ai_think seconds.
## Attacking (zé, 2026-12-08): "march": the army moves as one body at a slow pace, melee groups side by
##          side in line at the front and missile troops a little behind; in a narrow way (ford, bridge,
##          pass) the groups go through in column, one after the other, and open out again after.
## "halt":  near the enemy (outside charge range) it stops, shoots and invites an attack for a while
##          (not when aggressive or overwhelming). A player group that comes over gets punished.
## "engage": in charge range the melee groups charge home and the missile troops shoot.
## Defending: hold the entrances (see _think_defence). Always: missile troops step back from melee
## (kite), small parties go after missile troops on high ground, a beaten group is pulled out.

var team := 1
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


func _init(for_team := 1) -> void:
	team = for_team


func update(sim: BattleSim) -> void:
	if sim.time < _next:
		return
	_next = sim.time + float(sim.rules.get("ai_think", 1.0))
	think(sim)


func think(sim: BattleSim) -> void:
	var mine: Array[BattleGroup] = []
	var foes: Array[BattleGroup] = []
	var my_n := 0
	var foe_n := 0
	for g in sim.groups:
		if not g.on_field():
			continue
		if g.team == team:
			my_n += g.alive_count()
			if g.can_fight():
				mine.append(g)
		else:
			foe_n += g.alive_count()
			if g.can_fight() and not sim.is_hidden(g):
				foes.append(g)
	if foes.is_empty() or mine.is_empty():
		return
	# A group that is nearly gone and fighting badly is pulled out to save the survivors, like the
	# player can (no more breaking and running, zé 2026-12-08). Not when surrounded: no way out.
	for g in mine.duplicate():
		if g.order != "retreat" and g.alive_count() <= float(sim.rules.get("ai_retreat_left", 0.3)) * g.start_size \
				and g.morale <= float(sim.rules.get("ai_retreat_morale", 0.25)) * g.max_morale and not sim.is_surrounded(g):
			sim.order_retreat(g)
			g.ai_state = "pull_out"
			mine.erase(g)
	if mine.is_empty():
		return
	for g in mine:
		# The enemy set himself on Hold (or raised his shields) while our charge was on its way: walk in.
		if g.charging and g.target_group != null and _braced_front(sim, g, g.target_group):
			g.charging = false
	# The whole army leaves only once it has been badly beaten, not because the other army is bigger
	# from the start (0.1.24 bug, zé: with 3 spear + 6 slinger groups against 3 spear groups the AI
	# ran as the battle began).
	var my_start := 0
	for g in sim.groups:
		if g.team == team:
			my_start += g.start_size
	var beaten := my_n <= (1.0 - float(sim.rules.get("ai_flee_after_losses", 0.5))) * my_start
	if fleeing or (beaten and my_n < float(sim.rules.get("ai_flee_ratio", 0.35)) * foe_n):
		fleeing = true
		for g in mine:
			if g.order != "retreat":
				sim.order_retreat(g)
				g.ai_state = "flee"
		return
	if posture == "defend":
		# Counter-attack once the attacker is badly weakened.
		var sally := float(sim.rules.get("ai_sally_ratio", 1.7))
		if style == "aggressive":
			sally = 1.15
		elif style == "cautious":
			sally = 99.0
		if my_n > foe_n * sally:
			posture = "attack"
			plan = "assault"
			plan_since = sim.time
		else:
			_think_defence(sim, mine, foes)
			return
	_think_attack(sim, mine, foes, float(my_n) / maxf(1.0, foe_n))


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
		elif g.is_ranged() and g.ammo_left() > 0:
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
	if melee.size() >= int(sim.rules.get("ai_reserve_from", 4)) and _reserve_id < 0:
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
	if plan != "march" and dist < float(sim.rules.get("ai_detach_range", 45)):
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
	if style == "aggressive" or _wave_released or melee.size() <= int(sim.rules.get("ai_wave_all_upto", 2)):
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
		while k <= 30.0 and t.walkable(p + right * side * k):
			k += 1.0
		w += k - 1.0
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
	if g.is_ranged() and g.ammo_left() > 0:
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


func _think_defence(sim: BattleSim, mine: Array[BattleGroup], foes: Array[BattleGroup]) -> void:
	## Hold the place (zé, 2026-12-08): find where the enemy will come in, put the melee troops on the
	## entrances that matter (only the main one when there are too few men for all), keep a reserve,
	## and when the enemy gets inside send the reserve, or men thinned out of a quiet post, to plug it.
	if _core == Vector2.INF:
		var c := Vector2.ZERO
		for g in mine:
			c += g.anchor
		_core = c / mine.size()
		_core = _better_ground(sim, _core, foes)
		_core_r = 8.0
		for g in mine:
			_core_r = maxf(_core_r, g.anchor.distance_to(_core) + 3.0)
	if sim.time >= _next_defence:
		_next_defence = sim.time + float(sim.rules.get("ai_defence_replan", 5.0))
		_plan_defence(sim, mine, foes)
	_patch_holes(sim, mine, foes)
	for g in mine:
		_think_defender(sim, g, foes)


func _better_ground(sim: BattleSim, at: Vector2, foes: Array[BattleGroup]) -> Vector2:
	## A defender set down against its own map edge has nothing behind it to hold there: it moves up
	## to the best ground a little way out toward the enemy (zé, 2026-12-09: the AI sat in the corner).
	var t := sim.terrain
	var edge := t.half() - absf(at.y)
	if edge > float(sim.rules.get("ai_edge_room", 30)) or foes.is_empty():
		return at
	var fc := Vector2.ZERO
	for f in foes:
		fc += f.centroid()
	fc /= foes.size()
	var dir := (fc - at).normalized()
	var best := at
	var best_score := -INF
	for k in range(0, 8):
		for side in range(-3, 4):
			var p := at + dir * (k * 5.0) + Vector2(-dir.y, dir.x) * side * 6.0
			p = t.clamp_to_map(p, 6.0)
			if not t.walkable(p) or not t.reachable(at, p) or p.distance_to(fc) < 25.0 or _too_steep(sim, at, p):
				continue
			var score := t.height(p) * 1.5 + minf(t.half() - absf(p.y), 40.0) * 0.4 - absf(float(side)) * 0.5
			if score > best_score:
				best_score = score
				best = p
	return best


func _entry_point(sim: BattleSim, from: Vector2) -> Vector2:
	## Where a route from "from" to the core first comes within the core radius.
	if from.distance_to(_core) <= _core_r:
		return from
	var prev := from
	for p in sim.terrain.route(from, _core):
		if p.distance_to(_core) <= _core_r:
			# Walk back along the last leg to the circle.
			var a := prev
			var b := p
			for i in 12:
				var m := (a + b) * 0.5
				if m.distance_to(_core) > _core_r:
					a = m
				else:
					b = m
			return b
		prev = p
	return _core


func _choke(sim: BattleSim, from: Vector2) -> Dictionary:
	## Read the ground on the enemy's way in: walking out from our core along his route, the
	## narrowest place (a ford, a causeway, a gap between cliffs or woods) within reach of the core.
	## {"at", "out" (facing the enemy), "width"}.
	var t := sim.terrain
	var path: Array[Vector2] = [from]
	path.append_array(t.route(from, _core))
	var pts: Array[Vector2] = []
	var dirs: Array[Vector2] = []
	var walked := 0.0
	var limit := float(sim.rules.get("ai_choke_search", 45))
	# Walk the route backwards, from the core outwards, a metre at a time.
	for i in range(path.size() - 1, 0, -1):
		var a := path[i]
		var b := path[i - 1]
		var seg := a.distance_to(b)
		var k := 0.0
		while k < seg and walked < limit:
			var p := a.lerp(b, k / maxf(seg, 0.001))
			pts.append(p)
			dirs.append((b - a).normalized())
			k += 1.0
			walked += 1.0
		if walked >= limit:
			break
	var best := {"at": _entry_point(sim, from), "out": (from - _core).normalized(), "width": 99.0}
	var core_safe := float(sim.rules.get("ai_choke_min", 6))
	for i in pts.size():
		var p := pts[i]
		if p.distance_to(_core) < core_safe or t.in_river(p):
			continue
		var right := Vector2(-dirs[i].y, dirs[i].x)
		var w := _free_width(t, p, right)
		# Narrower wins; nearly as narrow and closer to home wins too.
		if w < float(best["width"]) - 1.0:
			best = {"at": p, "out": dirs[i], "width": w}
	# A ford: hold its bank on our side, where the enemy comes out of the water.
	if t.has_river:
		for i in pts.size():
			if t.in_river(pts[i]):
				# Square across the ford mouth on our bank, facing over the water.
				var ours := signf(_core.y - t.river_center(_core.x))
				var fx := pts[i].x
				var fw := 6.0
				var best_fd := INF
				for f: Dictionary in t.fords:
					var fd := absf(float(f["x"]) - pts[i].x)
					if fd < best_fd:
						best_fd = fd
						fx = float(f["x"])
						fw = float(f["half_width"]) * 2.0 + 2.0
				var bank := Vector2(fx, t.river_center(fx) + ours * (t.river_hw + float(sim.rules.get("ai_bank_back", 2.5))))
				best = {"at": bank, "out": Vector2(0, -ours), "width": fw}
				break
	return best


func _shooter_spot(sim: BattleSim, g: BattleGroup, e: Dictionary, taken: Array[Vector2]) -> Vector2:
	## High ground behind the line, with the way in inside our range, not on top of another group.
	var t := sim.terrain
	var at: Vector2 = e["at"]
	var out: Vector2 = e["out"]
	var right := Vector2(-out.y, out.x)
	var reach := float(g.unit.get("range", 20))
	var best := at - out * 8.0
	var best_score := -INF
	var back := 5.0
	while back <= reach * 0.75:
		for side in range(-16, 17, 4):
			var p := at - out * back + right * float(side)
			if not t.walkable(p) or not t.reachable(p, _core) or p.distance_to(at) > reach * 0.8 or _too_steep(sim, g.anchor, p):
				continue
			var clash := false
			for q in taken:
				if q.distance_to(p) < 7.0:
					clash = true
			if clash:
				continue
			var score := t.height(p) * 1.5 - absf(back - reach * 0.45) * 0.15 - absf(float(side)) * 0.05
			if score > best_score:
				best_score = score
				best = p
		back += 2.0
	return best


func _plan_defence(sim: BattleSim, mine: Array[BattleGroup], foes: Array[BattleGroup]) -> void:
	# Entrances: where each enemy group's way in meets our ground, merged when close together.
	entrances.clear()
	for f in foes:
		var c := _choke(sim, f.centroid())
		var e: Vector2 = c["at"]
		var merged := false
		for x: Dictionary in entrances:
			if (x["at"] as Vector2).distance_to(e) < float(sim.rules.get("ai_entrance_merge", 12)):
				x["men"] = int(x["men"]) + f.alive_count()
				merged = true
				break
		if not merged:
			entrances.append({"at": e, "out": c["out"], "width": c["width"], "men": f.alive_count()})
	# Every river crossing near home is a way in too, even if nobody is heading there yet: it is
	# watched last, with men to spare (0.1.18: a bridge and a ford, the ford left open was a gift).
	var t := sim.terrain
	if t.has_river and not foes.is_empty():
		var ours := signf(_core.y - t.river_center(_core.x))
		for f: Dictionary in t.fords:
			var fx := float(f["x"])
			if absf(fx - _core.x) > float(sim.rules.get("ai_watch_crossings", 70)):
				continue
			var e := Vector2(fx, t.river_center(fx) + ours * (t.river_hw + float(sim.rules.get("ai_bank_back", 2.5))))
			var c := {"out": Vector2(0, -ours), "width": float(f["half_width"]) * 2.0 + 2.0}
			var known := false
			for x: Dictionary in entrances:
				if (x["at"] as Vector2).distance_to(e) < float(sim.rules.get("ai_entrance_merge", 12)):
					known = true
			if not known:
				entrances.append({"at": e, "out": c["out"], "width": c["width"], "men": 1})
	entrances.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["men"]) > int(b["men"]))
	_merge_open_ways(sim, foes)
	var melee: Array[BattleGroup] = []
	var men := 0
	for g in mine:
		if not g.is_ranged() and g.ai_role != "patch" and g.ai_role != "detach":
			melee.append(g)
			men += g.alive_count()
	if melee.is_empty() or entrances.is_empty():
		return
	# Too few men for every entrance: hold the busiest ones only.
	var per := float(sim.rules.get("ai_men_per_entrance", 8))
	var k := clampi(int(men / per), 1, mini(entrances.size(), melee.size()))
	# A reserve stays in the middle when there are men to spare.
	melee.sort_custom(func(a: BattleGroup, b: BattleGroup) -> bool: return a.alive_count() > b.alive_count())
	var reserve: BattleGroup = null
	var open_field := entrances[0].get("open", false) as bool
	if melee.size() > k and men >= per * (k + 1) and (not open_field or melee.size() >= int(sim.rules.get("ai_reserve_from", 4))):
		reserve = melee.pop_back()
	var load := []
	for i in k:
		load.append(0)
	if open_field:
		_open_line(sim, melee, entrances[0])
	for g in melee:
		if open_field:
			break
		# The entrance with the most enemy men per defender, nearest first on ties.
		var best := 0
		var best_score := -INF
		var open_left := load.has(0)
		for i in k:
			var e: Dictionary = entrances[i]
			# Every entrance we mean to hold gets a group before any gets a second one.
			if open_left and int(load[i]) > 0:
				continue
			var score: float = float(e["men"]) / (1.0 + float(load[i])) - g.anchor.distance_to(e["at"]) * 0.05
			if score > best_score:
				best_score = score
				best = i
		var first_here := int(load[best]) == 0
		load[best] = int(load[best]) + g.alive_count()
		var e: Dictionary = entrances[best]
		var at: Vector2 = e["at"]
		var out: Vector2 = e["out"]
		var spacing := float(sim.rules.get("spacing", 1.4))
		var width := float(e["width"])
		var post := at
		if first_here:
			# Close the gap from side to side: as many files as the gap is wide, the rest in depth.
			g.files = clampi(int(width / spacing) + 1, 3, g.alive_count())
		elif width < 20.0:
			# A second group backs up the first one in a narrow place...
			post = at - out * 4.0
			g.files = clampi(int(width / spacing) + 1, 3, g.alive_count())
		else:
			# ...or extends the line in a wide one.
			post = at + Vector2(-out.y, out.x) * (_line_w(sim, g) + 2.0) * (1.0 if g.id % 2 == 0 else -1.0)
		g.formation = "line"
		g.ai_post = sim.terrain.firm_toward(sim.terrain.reachable_toward(post, _core), _core)
		g.ai_post_face = out
		g.ai_role = "hold"
	var taken: Array[Vector2] = []
	for g in melee:
		taken.append(g.ai_post)
	var i_e := 0
	# Shooters back the entrances the enemy is heading for, not the ones only watched.
	var busy := 0
	for i in mini(k, entrances.size()):
		if int(entrances[i]["men"]) > 1:
			busy += 1
	busy = maxi(busy, 1)
	for g in mine:
		if g.is_ranged() and g.ai_role != "detach":
			var e2: Dictionary = entrances[i_e % busy]
			g.ai_post = _shooter_spot(sim, g, e2, taken)
			g.ai_post_face = e2["out"]
			taken.append(g.ai_post)
			i_e += 1
	if reserve != null:
		reserve.ai_post = _core
		reserve.ai_post_face = entrances[0]["out"]
		reserve.ai_role = "reserve"


var _open_at := Vector2.INF
var _open_out := Vector2.ZERO


func _merge_open_ways(sim: BattleSim, foes: Array[BattleGroup]) -> void:
	## Open ground (audit, 0.1.28): when every way in is wide and they lie side by side there is no
	## gap to close; treat them as one front facing the middle of the enemy, so the defenders draw one
	## line instead of a post per enemy group with open sides.
	if entrances.is_empty() or foes.is_empty():
		return
	var at := Vector2.ZERO
	var men := 0
	for e: Dictionary in entrances:
		if float(e["width"]) < float(sim.rules.get("ai_open_width", 22)) \
				or (e["at"] as Vector2).distance_to(entrances[0]["at"]) > float(sim.rules.get("ai_open_merge", 60)):
			return
		at += (e["at"] as Vector2) * int(e["men"])
		men += int(e["men"])
	at /= maxf(1.0, men)
	var fc := Vector2.ZERO
	for f in foes:
		fc += f.centroid()
	fc /= foes.size()
	var out := (fc - _core).normalized()
	if out == Vector2.ZERO:
		out = -sim.edge_dir(team)
	# Don't shuffle the line about for every step the enemy takes.
	if _open_at != Vector2.INF and _open_at.distance_to(at) < 8.0 and absf(_open_out.angle_to(out)) < 0.45:
		at = _open_at
		out = _open_out
	_open_at = at
	_open_out = out
	entrances = [{"at": at, "out": out, "width": 99.0, "men": men, "open": true}]


func _open_line(sim: BattleSim, melee: Array[BattleGroup], e: Dictionary) -> void:
	## One line abreast across the open front, as wide as the attacker's melee line.
	var out: Vector2 = e["out"]
	var right := Vector2(-out.y, out.x)
	var gap := float(sim.rules.get("ai_march_gap", 2.5))
	_match_width(sim, melee, right, gap)
	melee.sort_custom(func(a: BattleGroup, b: BattleGroup) -> bool: return a.anchor.dot(right) < b.anchor.dot(right))
	var need := -gap
	for g in melee:
		need += _line_w(sim, g) + gap
	var x := -need * 0.5
	for g in melee:
		var w := _line_w(sim, g)
		var post: Vector2 = (e["at"] as Vector2) + right * (x + w * 0.5)
		g.formation = "line"
		g.ai_post = _walkable_near(sim.terrain, sim.terrain.clamp_to_map(post, 3.0), _core)
		g.ai_post_face = out
		g.ai_role = "hold"
		x += w + gap


func _patch_holes(sim: BattleSim, mine: Array[BattleGroup], foes: Array[BattleGroup]) -> void:
	## An enemy group inside our ground that none of our melee troops is fighting: plug the hole.
	for f in foes:
		if f.centroid().distance_to(_core) > _core_r - 2.0:
			continue
		var met := sim.time - f.last_contact < 2.0
		for g in mine:
			if not g.is_ranged() and g.target_group == f and g.order == "attack":
				met = true
		# A foe already locked in a fight with one of our lines is no hole: splitting a post to meet it
		# only threw away the line's strength (0.1.22).
		if met:
			continue
		var plug: BattleGroup = null
		for g in mine:
			if g.ai_role == "reserve":
				plug = g
		if plug == null and float(sim.rules.get("ai_split_posts", 0)) > 0.0:
			# Thin the quietest post: half of its men go. Off since 0.1.22: half-groups sent out of the
			# line were cut down and left the post too thin (AI against AI, the defender lost on open ground).
			var quiet: BattleGroup = null
			var quiet_foes := INF
			for g in mine:
				if g.is_ranged() or g.ai_role != "hold" or g.alive_count() < int(sim.rules.get("ai_split_min", 8)):
					continue
				var near := 0
				for o in foes:
					if o.centroid().distance_to(g.anchor) < 12.0:
						near += o.alive_count()
				if near < quiet_foes:
					quiet_foes = near
					quiet = g
			if quiet != null:
				plug = sim.split_group(quiet)
				if plug != null:
					mine.append(plug)
		if plug == null:
			continue
		plug.ai_role = "patch"
		plug.ai_post = _core
		plug.ai_state = "patch"
		_attack(sim, plug, f)


func _think_defender(sim: BattleSim, g: BattleGroup, foes: Array[BattleGroup]) -> void:
	## Hold the post: missile troops shoot from it, melee troops strike whatever comes close and go back.
	if g.ai_post == Vector2.INF:
		g.ai_post = g.anchor
		g.ai_post_face = g.facing
	var guard := float(sim.rules.get("ai_guard_radius", 16))
	if style == "aggressive":
		guard *= 1.6
	elif style == "cautious":
		guard *= 0.65
	var near := _nearest(foes, g.ai_post, false)
	var near_d := near.centroid().distance_to(g.ai_post)
	if g.is_ranged() and g.ammo_left() > 0:
		var melee := _nearest(foes, g.anchor, true)
		if melee != null and g.anchor.distance_to(melee.anchor) < float(sim.rules.get("ai_kite_distance", 7)):
			var away := ((g.anchor - melee.anchor).normalized() - g.ai_post_face).normalized()
			sim.order_move(g, _walkable_near(sim.terrain, sim.terrain.clamp_to_map(g.anchor + away * 8.0, 3.0), g.anchor), g.ai_post_face)
			g.ai_state = "kite"
			return
		if g.order == "move":
			return
		if g.anchor.distance_to(g.ai_post) > 5.0:
			sim.order_move(g, g.ai_post, g.ai_post_face)
			g.ai_state = "return"
			return
		if g.order != "hold":
			sim.order_hold(g)
		g.ai_state = "shoot"
		var target := _nearest(foes, g.anchor, false)
		if target.centroid().distance_to(g.anchor) <= float(g.unit.get("range", 20)):
			for id in ["volley", "rapid_fire", "aimed_shot"]:
				if sim.can_use(g, id, target) == "":
					sim.use_ability(g, id, target)
					break
		return
	if g.ai_role == "patch":
		if g.order == "attack" and g.target_group != null and g.target_group.can_fight():
			return
		g.ai_role = "reserve"
	if g.ai_role in ["hold", "reserve"]:
		# Stand: the men strike whatever comes within reach of the post, nobody runs out.
		if near_d < _core_r * 0.5 + 3.0 and g.ai_role == "reserve" and near.centroid().distance_to(_core) < _core_r:
			_attack(sim, g, near)
			g.ai_state = "strike"
			return
	elif near_d < guard:
		if g.shield_wall:
			sim.use_ability(g, "shield_wall")
		_attack(sim, g, near)
		g.ai_state = "strike"
		return
	var fighting := sim.time - g.last_contact < 3.0 or sim.time - g.last_hit < 2.0
	if g.order == "move":
		if not fighting:
			return
		# Caught walking: stand and fight where we are, as a set line (0.1.22); back to the post later.
	elif g.anchor.distance_to(g.ai_post) > 3.0:
		if fighting:
			# Shoved off the post in a fight: hold here; walking back while struck threw the line's
			# bracing and its defence away (0.1.22). Go back once it is quiet.
			pass
		else:
			sim.order_move(g, g.ai_post, g.ai_post_face)
			g.ai_state = "return"
			return
	if g.stance != "defensive" or g.order != "hold":
		sim.order_defend(g)
	if sim.time - g.last_hit < 2.0 and not g.shield_wall and sim.can_use(g, "shield_wall") == "":
		sim.use_ability(g, "shield_wall")
	g.ai_state = "hold"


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
		if not t.reachable(g.anchor, p) or _too_steep(sim, g.anchor, p):
			continue
		var score := t.height(p) - absf(deg) * 0.05
		if score > best_score:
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
	if sim.can_use(g, "charge", target) == "" and not sim.is_braced(target, g.anchor) and not _braced_front(sim, g, target):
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
