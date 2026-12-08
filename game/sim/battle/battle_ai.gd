class_name BattleAI
extends RefCounted
## Enemy army AI with a plan, rethought every ai_think seconds.
## "probe": against a player who stands his ground, missile troops step up and shoot at his line
##          while the melee troops wait out of reach. A player group that crosses to our bank is
##          "exposed" and the melee troops fall on it (the bait worked).
## "assault": after ai_probe_time (or with a big advantage, or with nothing left to shoot) the melee
##          troops attack, spread over the fords instead of all queueing at one; missile troops support.
## Always: missile troops step back from melee (kite), flankers go round, the army flees when outnumbered.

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
	if fleeing or my_n < float(sim.rules.get("ai_flee_ratio", 0.35)) * foe_n:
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
	_choose_plan(sim, mine, foes, float(my_n) / maxf(1.0, foe_n))
	if plan == "assault":
		_send_detachments(sim, mine, foes)
	var exposed := _exposed(sim, foes)
	for g in mine:
		_think_group(sim, g, foes, exposed)


func _choose_plan(sim: BattleSim, mine: Array[BattleGroup], foes: Array[BattleGroup], ratio: float) -> void:
	var shooters := 0
	for g in mine:
		if g.is_ranged() and g.ammo_left() > 0:
			shooters += 1
	if plan == "":
		plan = "probe" if shooters > 0 and ratio < float(sim.rules.get("ai_probe_ratio", 1.8)) else "assault"
		if style == "aggressive":
			plan = "assault"
		plan_since = sim.time
	elif plan == "probe":
		var probe_time := float(sim.rules.get("ai_probe_time", 50)) * (2.4 if style == "cautious" else 1.0)
		var long_enough := sim.time - plan_since > probe_time
		var strong := ratio >= float(sim.rules.get("ai_probe_ratio", 1.8)) and sim.time - plan_since > 15.0
		if long_enough or strong or shooters == 0 or not _player_waits(sim, foes):
			plan = "assault"
			plan_since = sim.time


func _player_waits(sim: BattleSim, foes: Array[BattleGroup]) -> bool:
	## Most of the player's melee troops stand their ground on their own side.
	var melee := 0
	var standing := 0
	for f in foes:
		if f.is_ranged():
			continue
		melee += 1
		if sim.is_planted(f) or not _on_our_bank(sim, f.anchor):
			standing += 1
	return melee == 0 or standing * 2 >= melee


func _on_our_bank(sim: BattleSim, p: Vector2) -> bool:
	var t := sim.terrain
	if not t.has_river:
		return (p.y - sim.midline) * sim.edge_dir(team).y > float(sim.rules.get("ai_exposed_margin", 4))
	return t.bank_side(p) == sim.edge_dir(team).y and absf(p.y - t.river_z) > t.river_hw + float(sim.rules.get("ai_exposed_margin", 4))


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
	if plan == "probe":
		_wait_out_of_reach(sim, g, foes)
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
		_core_r = 8.0
		for g in mine:
			_core_r = maxf(_core_r, g.anchor.distance_to(_core) + 3.0)
	if sim.time >= _next_defence:
		_next_defence = sim.time + float(sim.rules.get("ai_defence_replan", 5.0))
		_plan_defence(sim, mine, foes)
	_patch_holes(sim, mine, foes)
	for g in mine:
		_think_defender(sim, g, foes)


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


func _plan_defence(sim: BattleSim, mine: Array[BattleGroup], foes: Array[BattleGroup]) -> void:
	# Entrances: where each enemy group's way in meets our ground, merged when close together.
	entrances.clear()
	for f in foes:
		var e := _entry_point(sim, f.centroid())
		var merged := false
		for x: Dictionary in entrances:
			if (x["at"] as Vector2).distance_to(e) < float(sim.rules.get("ai_entrance_merge", 12)):
				x["men"] = int(x["men"]) + f.alive_count()
				merged = true
				break
		if not merged:
			entrances.append({"at": e, "men": f.alive_count()})
	entrances.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["men"]) > int(b["men"]))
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
	if melee.size() > k and men >= per * (k + 1):
		reserve = melee.pop_back()
	var load := []
	for i in k:
		load.append(0)
	for g in melee:
		# The entrance with the most enemy men per defender, nearest first on ties.
		var best := 0
		var best_score := -INF
		for i in k:
			var e: Dictionary = entrances[i]
			var score: float = float(e["men"]) / (1.0 + float(load[i])) - g.anchor.distance_to(e["at"]) * 0.05
			if score > best_score:
				best_score = score
				best = i
		load[best] = int(load[best]) + g.alive_count()
		var at: Vector2 = entrances[best]["at"]
		var out := (at - _core).normalized() if at.distance_to(_core) > 0.5 else -sim.edge_dir(team)
		# Stand just inside the entrance, facing out; several groups at one entrance stand side by side.
		var post := at - out * 2.0
		var n_here := int(load[best] / maxf(1, g.alive_count())) - 1
		if n_here > 0:
			post += Vector2(-out.y, out.x) * (6.0 * n_here * (1 if n_here % 2 == 1 else -1))
		g.ai_post = sim.terrain.reachable_toward(post, _core)
		g.ai_post_face = out
		g.ai_role = "hold"
	if reserve != null:
		reserve.ai_post = _core
		reserve.ai_post_face = (entrances[0]["at"] - _core).normalized() if entrances[0]["at"].distance_to(_core) > 0.5 else -sim.edge_dir(team)
		reserve.ai_role = "reserve"


func _patch_holes(sim: BattleSim, mine: Array[BattleGroup], foes: Array[BattleGroup]) -> void:
	## An enemy group inside our ground that none of our melee troops is fighting: plug the hole.
	for f in foes:
		if f.centroid().distance_to(_core) > _core_r - 2.0:
			continue
		var met := false
		for g in mine:
			if not g.is_ranged() and g.target_group == f and g.order == "attack":
				met = true
		if met:
			continue
		var plug: BattleGroup = null
		for g in mine:
			if g.ai_role == "reserve":
				plug = g
		if plug == null:
			# Thin the quietest post: half of its men go.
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
			sim.order_move(g, sim.terrain.clamp_to_map(g.anchor + away * 8.0, 3.0), g.ai_post_face)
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
	if g.order == "move":
		return
	if g.anchor.distance_to(g.ai_post) > 3.0:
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
		sim.order_move(g, sim.terrain.clamp_to_map(g.anchor + away * 10.0, 3.0), -away)
		g.ai_state = "kite"
		return
	if g.order == "move" and g.ai_state in ["kite", "step_up"]:
		return
	if g.order == "attack" and g.ai_state == "close_in" and g.target_group != null and g.target_group.on_field() \
			and g.anchor.distance_to(g.target_group.centroid()) > float(g.unit.get("range", 20)) * 0.9:
		return
	# Shoot at the player's melee line if there is one (that is the point of probing), else the nearest.
	var target := _nearest(foes, g.anchor, true) if plan == "probe" else null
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
	var p := tc + dir * dist
	if t.has_river and t.bank_side(p) != t.bank_side(g.anchor):
		# Shoot across the water instead of wading over.
		p.y = t.river_z + t.bank_side(g.anchor) * (t.river_hw + 1.5)
	return t.out_of_deep(t.clamp_to_map(p, 3.0), g.anchor)


func _wait_out_of_reach(sim: BattleSim, g: BattleGroup, foes: Array[BattleGroup]) -> void:
	## Probing: the melee troops wait behind, out of reach of the player's missiles.
	var danger := 0.0
	var shooter: BattleGroup = null
	for f in foes:
		if f.is_ranged() and f.ammo_left() > 0:
			var reach := float(f.unit.get("range", 20)) + 4.0
			var left := reach - g.anchor.distance_to(f.anchor)
			if left > danger:
				danger = left
				shooter = f
	if shooter != null:
		var away := ((g.anchor - shooter.anchor).normalized() + sim.edge_dir(team)).normalized()
		sim.order_move(g, sim.terrain.clamp_to_map(g.anchor + away * (danger + 3.0), 3.0), -away)
		g.ai_state = "wait"
		return
	if g.order != "hold" and g.order != "move":
		sim.order_hold(g)
	if sim.time - g.last_hit < 2.0 and not g.shield_wall and sim.can_use(g, "shield_wall") == "":
		sim.use_ability(g, "shield_wall")
	g.ai_state = "wait"


func _assault(sim: BattleSim, g: BattleGroup, foes: Array[BattleGroup]) -> void:
	## Cross at the ford given to this group (spread over all fords), then attack the nearest enemy.
	var t := sim.terrain
	if t.has_river and t.fords.size() > 1 and _on_our_bank(sim, g.anchor) and g.ai_ford < 0:
		g.ai_ford = _pick_ford(sim, g)
	if t.has_river and g.ai_ford >= 0 and t.bank_side(g.anchor) == sim.edge_dir(team).y and not t.in_river(g.anchor):
		var fx := float(t.fords[g.ai_ford]["x"])
		var far_side := t.river_z - sim.edge_dir(team).y * (t.river_hw + 3.0)
		var target := _main_target(sim, g, foes)
		if target.centroid().distance_to(Vector2(fx, far_side)) > 40.0:
			target = _nearest_to(foes, Vector2(fx, far_side))
		var gate := Vector2(fx, t.river_z + sim.edge_dir(team).y * (t.river_hw + 2.0))
		if g.anchor.distance_to(gate) > 4.0:
			if g.order != "move" or g.waypoints.is_empty() or g.waypoints.back().distance_to(gate) > 1.0:
				sim.order_move(g, gate, -sim.edge_dir(team))
			g.ai_state = "to_ford"
			return
		_attack(sim, g, target)
		g.ai_state = "cross"
		return
	_attack(sim, g, _main_target(sim, g, foes))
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
	if sim.can_use(g, "charge", target) == "":
		sim.use_ability(g, "charge", target)
		return
	if g.order != "attack" or g.target_group != target:
		sim.order_attack(g, target)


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
