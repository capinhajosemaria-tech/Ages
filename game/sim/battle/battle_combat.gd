class_name BattleCombat
extends BattleFormation
## The soldiers: walking like a crowd, choosing a foe, blows, missiles and their wounds.
## See BattleState for the layers.


func _update_soldier(s: BattleSoldier, g: BattleGroup, dt: float) -> void:
	if not s.on_field():
		return
	s.cooldown -= dt
	s.swing += dt
	var speed := g.now_pace
	var slot: Vector2 = g.slots.get(s, g.anchor)
	var follow := g.now_follow
	if s.fallback > 0.0:
		s.fallback -= dt
		_move_soldier(s, s.fallback_to, speed * _v_run_mult, dt)
		return
	if g.order == "retreat":
		_move_soldier(s, slot, follow, dt)
		return
	var threat := _nearest_enemy(s, _v_melee_threat)
	if g.order == "encircle" and not s.ring_in and g.target_group != null and g.target_group.on_field():
		# Round the ring to his place; he fights once there (or when cut off on the way), and then
		# freely, man against man: sending him back to his place on the ring each time he stepped out
		# of it to strike made the whole group walk back and forth (zé, 0.1.27).
		s.ring_in = s.pos.distance_to(slot) < _v_ring_engage
		if not s.ring_in and (threat == null or s.pos.distance_to(threat.pos) > g.now_reach + 0.3 or s.stuck > 0.5):
			_move_soldier(s, _ring_waypoint(s, g, slot), follow, dt)
			return
		if threat == null:
			var foe := _nearest_enemy(s, g.now_reach + 2.0)
			if foe == null:
				_move_soldier(s, slot, follow, dt)
				return
	if g.order in ["move", "form", "flank"] or (g.order == "advance" and not g.is_ranged()):
		# Walk on to the point; fight only enemies that are already at arm's length.
		if threat == null or s.pos.distance_to(threat.pos) > g.now_reach + 1.0:
			_move_soldier(s, slot, follow, dt)
			return
	if g.is_ranged() and threat == null and not g.order in ["move", "form", "flank"]:
		var target := _shoot_target(s, g)
		if target != null:
			s.facing = (target.pos - s.pos).normalized()
			if s.cooldown <= 0.0:
				_shoot(s, g, target)
		_move_soldier(s, slot, follow, dt)
		return
	var enemy := threat
	var brawl := is_brawling(g)
	var kept := s.foe() if s.claimed else null
	# Men in place (Hold, Shield Wall) let go of a foe that drew them off their place: Hold calls
	# them back at once, even in the middle of a fight (zé 0.1.26).
	if kept != null and not brawl and kept.pos.distance_to(slot) > _v_fight_leash + g.now_reach + 1.0 \
			and (g.stance == "defensive" or g.shield_wall):
		kept = null
	if kept != null:
		enemy = kept
	elif enemy == null:
		var radius := _v_engage_radius if g.order in ["attack", "encircle"] else _v_hold_leash + float(g.unit.get("range", 2)) + 1.0
		if brawl:
			radius = maxf(radius, _v_brawl_radius)
		enemy = _nearest_enemy(s, radius)
	if kept == null and enemy != null and g.order == "hold" and enemy.pos.distance_to(slot) > _v_hold_leash + g.now_reach + 0.5:
		enemy = null
	# Men keep their place in the line: they fight what comes within a few steps of their slot, and
	# rear ranks wait in their rank instead of heaping up behind the front (zé, 2026-12-09).
	var leash := _v_fight_leash + g.now_reach
	if brawl:
		# Bad North melee (zé 0.1.26): once the groups clash the line breaks up, each man goes for
		# the nearest free foe; with no foe near he walks back to his place (the group re-forms).
		leash = _v_brawl_leash
	if kept == null and enemy != null and not g.charging and enemy.pos.distance_to(slot) > leash:
		enemy = null
	if enemy == null:
		_move_soldier(s, slot, follow, dt)
		return
	# Only a few can strike one man at once: the rest wait behind or look for a free enemy.
	if kept == null and _engaged.get(enemy.iid, 0) >= _attack_cap(enemy, s.pos):
		# Attacking: look further for a man nobody is fighting yet, so the men spread round the
		# enemy's sides and back instead of queueing at its front.
		var look := _v_wrap_radius if g.order in ["attack", "guard", "encircle"] or brawl else maxf(g.now_reach + 2.5, 3.0)
		var free := _free_enemy(s, look)
		if free != null and free.pos.distance_to(slot) > leash + _v_wrap_leash:
			free = null
		if free == null:
			# Nobody free near our place: stand in rank, facing the fight; in a loose melee circle the
			# nearest fight instead, ready for the first opening (0.1.28).
			s.facing = (enemy.pos - s.pos).normalized()
			if brawl and enemy.pos.distance_to(slot) <= leash:
				var out := -s.facing * (g.now_reach + _v_brawl_circle)
				var spot := enemy.pos + out.rotated(0.45 if s.side > 0 else -0.45)
				if terrain.footing(spot):
					_move_soldier(s, spot, speed * 0.7, dt)
					s.facing = (enemy.pos - s.pos).normalized()
					return
			_move_soldier(s, slot, follow, dt)
			return
		enemy = free
	var d := s.pos.distance_to(enemy.pos)
	s.facing = (enemy.pos - s.pos).normalized()
	if d <= g.now_reach + 0.4:
		g.last_contact = time
		if kept == null:
			var eid := enemy.iid
			_engaged[eid] = int(_engaged.get(eid, 0)) + 1
			s.foe_ref = weakref(enemy)
			s.claimed = true
		if s.cooldown <= 0.0:
			# Missile troops fight hand to hand with melee_damage (about half a warrior's blow: twice
			# the blows to kill, zé 0.1.23) and at melee_attack_time.
			var base := float(g.unit.get("melee_damage", float(g.unit.get("damage", 10)) * _v_ranged_melee_damage)) \
				if g.is_ranged() else float(g.unit.get("damage", 10))
			var dmg := base * rng.randf_range(0.85, 1.15) * rank_damage(g)
			s.cooldown = float(g.unit.get("melee_attack_time" if g.is_ranged() else "attack_time", g.unit.get("attack_time", 1.2)))
			# A set line strikes harder at what comes at its front; a man wading a ford strikes badly.
			if s.planted and side_of_attack(g, enemy.pos, s.pos) == 0:
				dmg *= _v_planted_damage
			if terrain.is_ford(s.pos):
				dmg *= _v_wading_damage
			if s.crowd >= int(_v_crowd_limit):
				s.cooldown *= _v_crowd_attack_time
			if g.unit.get("anti_cavalry", false) and enemy.group.unit.get("role", "") == "cavalry":
				dmg *= _v_anti_cavalry_damage
			if time < g.fury_until:
				dmg *= float(_ability("fury").get("damage_mult", 1.4))
			if time < g.cry_until:
				dmg *= float(_ability("war_cry").get("damage_mult", 1.25))
			if s == chief:
				dmg *= _r("chief_damage", 1.5)
			s.swing = 0.0
			if g.charging and s.charge_ready:
				dmg = _charge_blow(s, g, enemy, dmg)
			if dmg > 0.0:
				_apply_damage(s.pos, g, enemy, dmg)
	else:
		_move_soldier(s, enemy.pos - s.facing * g.now_reach * 0.8, speed, dt)


func _claim_foes() -> void:
	## Men already fighting a foe man to man keep him: they take their place on him first, before
	## anyone looks for a new foe. Without it the "only so many on one man" rule made the side
	## striking a set line spread its blows over every man of it (nobody fell, 0.1.22).
	for g in groups:
		var fighting := g.can_fight() and g.order != "retreat"
		var arm := _reach(g) + 0.6
		for s in g.soldiers:
			s.claimed = false
			if not fighting or not s.on_field() or s.fallback > 0.0 or (g.is_ranged()):
				s.foe_ref = null
				continue
			var f := s.foe()
			if f == null or not f.on_field() or s.pos.distance_to(f.pos) > arm:
				s.foe_ref = null
				continue
			var fid := f.iid
			if int(_engaged.get(fid, 0)) >= _attack_cap(f, s.pos):
				s.foe_ref = null
				continue
			_engaged[fid] = int(_engaged.get(fid, 0)) + 1
			s.claimed = true


func _charge_blow(s: BattleSoldier, g: BattleGroup, enemy: BattleSoldier, dmg: float) -> float:
	## First blow of a charge: harder hit and a morale shock, then fall back a little.
	## Into a braced line: no bonus, and the charger takes a counter blow.
	var charge := _ability(g.charge_as)
	s.charge_ready = false
	s.fallback = _r("fallback_time", 0.7)
	s.fallback_to = s.pos - s.facing * float(charge.get("fallback", 2.5))
	var tg := enemy.group
	if is_braced(tg, s.pos):
		var counter := float(tg.unit.get("damage", 10)) * _r("brace_counter", 1.0)
		if tg.stance == "defensive":
			counter *= _r("defensive_brace", 1.5)
		if tg.shield_wall:
			counter *= float(_ability("shield_wall").get("brace", 1.5))
		if tg.unit.get("anti_cavalry", false) and g.unit.get("role", "") == "cavalry":
			counter *= _r("anti_cavalry_brace", 2.0)
		_apply_damage(enemy.pos, tg, s, counter)
		events.append({"type": "braced", "group": tg, "charger": g})
		return dmg
	tg.morale -= float(charge.get("morale_shock", 4))
	events.append({"type": "charge", "group": g, "target": tg})
	return dmg * float(charge.get("damage_mult", 2.0))


func _move_soldier(s: BattleSoldier, to: Vector2, speed: float, dt: float) -> void:
	## Men move like particles of a fluid (0.1.23, zé): each has a velocity that eases toward where he
	## wants to go (accel), slows as he comes into his place (arrive), is nudged away from friends
	## closer than arm's length (a soft pressure, not a hard shove) and matches the pace of the men of
	## his group round him (viscosity), so a group flows round obstacles and through gaps together.
	if s.vel_step < _steps - 1:
		s.vel = Vector2.ZERO
	s.vel_step = _steps
	if s.pos.distance_squared_to(to) < _v_arrive_snap ** 2:
		# In his place: stand still (a crawl round the exact spot read as fidgeting).
		s.vel = Vector2.ZERO
		return
	# Routing is the costly part: reuse the soldier's route unless the goal moved or it is stale.
	if s.path.is_empty() or s.path_goal.distance_squared_to(to) > 0.64 or time >= s.path_time:
		s.path = terrain.route(s.pos, to)
		s.path_goal = to
		s.path_time = time + _v_repath_time + rng.randf() * 0.2
	else:
		s.path[s.path.size() - 1] = to
	while s.path.size() > 1 and s.pos.distance_squared_to(s.path[0]) < 0.09:
		s.path.pop_front()
	var goal := s.path[0]
	var d := goal - s.pos
	var dist := d.length()
	if dist < 0.05:
		return
	var top := speed * _terrain_speed(groups[s.gid], s.pos)
	var step := minf(dist, top * dt)
	var near := _friends_round(s.pos, s.team)
	var dir := _sidestep(s, d / dist, near)
	if time < s.unstick_until:
		dir = s.unstick_dir
	var before := s.pos
	# Arrive: ease into the place (last waypoint) instead of stopping dead on it.
	var want := minf(top, s.pos.distance_to(to) * _v_arrive_rate) if s.path.size() == 1 else top
	var desired := dir * want + _flow(s, near)
	s.vel = s.vel.move_toward(desired.limit_length(top * 1.15), _v_accel * dt)
	var np := s.pos + s.vel * dt
	if terrain.walkable(np) or not terrain.walkable(s.pos):
		s.pos = np
	else:
		# Blocked by a cliff corner: slide along it (try turning up to 90 degrees either way).
		var slid := false
		for a in [0.5, -0.5, 1.0, -1.0, 1.57, -1.57]:
			var tp: Vector2 = s.pos + dir.rotated(a) * step
			if terrain.walkable(tp):
				s.pos = tp
				s.vel = dir.rotated(a) * step / dt
				slid = true
				break
		if not slid:
			s.vel = Vector2.ZERO
	# Not getting anywhere for a while (wedged between men or against a rock): step aside briefly.
	if dist > 1.0 and s.pos.distance_to(before) < step * 0.2:
		s.stuck += dt
		if s.stuck > _v_stuck_time:
			s.stuck = 0.0
			s.unstick_dir = (d / dist).rotated(PI * 0.5 * (1.0 if rng.randf() < 0.5 else -1.0))
			s.unstick_until = time + _v_unstick_time
	else:
		s.stuck = maxf(0.0, s.stuck - dt)
	if dist > 0.3 and s.vel.length() > 0.5:
		# A short step back into place is taken facing the enemy, not by turning round.
		var gf := groups[s.gid].facing
		var vd := s.vel.normalized()
		if not (vd.dot(gf) < -0.2 and s.pos.distance_to(to) < 3.0):
			s.facing = vd


func _flow(s: BattleSoldier, near: Array) -> Vector2:
	## Pressure and viscosity of the crowd (see _move_soldier): away from friends closer than
	## flow_radius (stronger the closer), and toward the mean velocity of the men of his own group
	## within flow_align_radius.
	var g := groups[s.gid]
	var spacing := _v_spacing
	if g.shield_wall:
		spacing = float(_ability("shield_wall").get("spacing", 1.0))
	var rad := minf(_v_flow_radius, spacing * 0.9)
	var align_r2 := _v_flow_align_radius ** 2
	var push := Vector2.ZERO
	var mean := Vector2.ZERO
	var n := 0
	var rad2 := rad * rad
	var look2 := maxf(align_r2, rad2)
	var at := s.pos
	var gid := s.gid
	for o: BattleSoldier in near:
		var to_me := at - o.pos
		var l2 := to_me.length_squared()
		if l2 >= look2 or o == s or not o.alive or o.left:
			continue
		if l2 < rad2 and l2 > 0.000001:
			var l := sqrt(l2)
			var k := 1.0 - l / rad
			push += to_me / l * k * k
		if o.gid == gid and l2 < align_r2 and o.vel_step >= _steps - 1:
			mean += o.vel
			n += 1
	var out := push * _v_flow_pressure
	if n > 0:
		out += (mean / n - s.vel) * _v_flow_viscosity
	return out


func _sidestep(s: BattleSoldier, dir: Vector2, near: Array) -> Vector2:
	## Walk round a friend of another group standing in the way, instead of pushing into him.
	var at := s.pos
	var gid := s.gid
	for o: BattleSoldier in near:
		if o.gid == gid:
			continue
		var to_o := o.pos - at
		var l2 := to_o.length_squared()
		if l2 < 1.44 and l2 > 0.0001 and o.alive and not o.left and to_o.dot(dir) > 0.6 * sqrt(l2):
			var side := Vector2(-dir.y, dir.x)
			if side.dot(to_o) > 0.0:
				side = -side
			return (dir + side * 0.9).normalized()
	return dir


func _attack_cap(enemy: BattleSoldier, from: Vector2) -> int:
	## Two can strike a man from the front; one more from the side or behind.
	var cap := int(_v_melee_attackers)
	var side := side_of_attack(enemy.group, from, enemy.pos)
	if side != 0:
		cap += 1
	elif enemy.group.can_fight() and (enemy.group.shield_wall or enemy.group.stance == "defensive") \
			and is_planted(enemy.group) and enemy.group.walled >= 2:
		# A line set to defend (H) or in a shield wall across a narrow place (both ends against water,
		# cliffs, walls or the map edge) keeps its front to one foe per man: the defender's edge in a
		# narrow place (zé, 2026-12-08). In the open it can be worked over like any line (0.1.22: in
		# the open it lost almost nobody and won every fight).
		cap = int(_v_defend_front_attackers)
	return cap


func _free_enemy(s: BattleSoldier, radius: float) -> BattleSoldier:
	## The nearest enemy within reach that is not already fully engaged.
	var best: BattleSoldier = null
	var best_d := radius * radius
	if groups[s.gid].foe_gap > radius:
		return null
	var grid := _side_grid[1 - s.team]
	var c := _cell_of(s.pos)
	var r := ceili(radius / _cell)
	for dz in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var cell: Variant = grid.get(c + Vector2i(dx, dz))
			if cell == null:
				continue
			for e: BattleSoldier in cell:
				var d := e.pos.distance_squared_to(s.pos)
				if d >= best_d or not e.alive or e.left:
					continue
				var busy: int = _engaged.get(e.iid, 0)
				if (busy == 0 or busy < _attack_cap(e, s.pos)) and (not walled or terrain.same_level(s.pos, e.pos)):
					best_d = d
					best = e
	return best


func _shoot_target(s: BattleSoldier, g: BattleGroup) -> BattleSoldier:
	var rng_m := float(g.unit.get("range", 20))
	var aim := g.target_group
	var at := s.pos
	var best: BattleSoldier = null
	var best_d := INF
	for eg in groups:
		if eg.team == g.team or not eg.on_field():
			continue
		if eg.anchor.distance_to(s.pos) > rng_m + 12.0 or is_hidden(eg):
			continue
		var bias := -1000.0 if eg == aim else 0.0
		# Nobody of a group whose nearest man must be further off than the one already found.
		var near := minf(rng_m, best_d - bias)
		if eg.center.distance_to(at) - eg.spread - STEP_SLACK > near:
			continue
		for e in eg.soldiers:
			if e.pos.distance_squared_to(at) > near * near * 1.001 or not e.alive or e.left:
				continue
			var d := e.pos.distance_to(at)
			if d <= rng_m and d + bias < best_d:
				best_d = d + bias
				near = d
				best = e
	return best


func _shoot(s: BattleSoldier, g: BattleGroup, target: BattleSoldier, bonus := 0.0) -> void:
	s.cooldown = float(g.unit.get("attack_time", 2)) / sqrt(g.fight)
	if time < g.rapid_until:
		s.cooldown *= float(_ability("rapid_fire").get("attack_time", 0.5))
	g.hidden_until = -1.0
	s.swing = 0.0
	var chance := _r("hit_chance", 0.65) + bonus
	var aimed := time < g.aimed_until
	if aimed:
		chance += float(_ability("aimed_shot").get("hit_bonus", 0.25))
	if g.forest_expert() and terrain.in_forest(s.pos):
		chance += _r("forest_expert_hit", 0.15)
	if terrain.in_forest(target.pos):
		chance *= _r("forest_cover", 0.5)
	if walled and terrain.on_walk(target.pos) and not terrain.on_walk(s.pos):
		chance *= _r("wall_cover", 0.5)
	if terrain.height(s.pos) - terrain.height(target.pos) > _r("height_bonus_m", 1.5):
		chance += _r("height_hit", 0.15)
	# Packed crowds are easy to hit (a shield wall is packed on purpose and covered by its shields).
	if not target.group.shield_wall:
		chance += minf(_r("crowd_hit_max", 0.25), maxf(0.0, target.crowd - 1) * _r("crowd_hit", 0.06))
	var hit := rng.randf() < chance
	var dist := s.pos.distance_to(target.pos)
	var flight := dist / _r("projectile_speed", 28)
	var land := target.pos
	if not hit:
		land += Vector2(rng.randf_range(-2, 2), rng.randf_range(-2, 2))
	_pending_hits.append({"time": time + flight, "target": target, "group": g, "from": s.pos,
		"hit": hit, "damage": float(g.unit.get("damage", 8)) * rng.randf_range(0.85, 1.15) * rank_damage(g)
			* (float(_ability("aimed_shot").get("damage_mult", 1.5)) if aimed else 1.0)})
	events.append({"type": "shot", "unit": String(g.unit.get("id", "")), "team": g.team,
		"from": Vector3(s.pos.x, terrain.height(s.pos) + 1.5, s.pos.y),
		"to": Vector3(land.x, terrain.height(land) + (1.0 if hit else 0.0), land.y), "flight": flight})


func _resolve_hits() -> void:
	var keep: Array[Dictionary] = []
	for h in _pending_hits:
		if float(h["time"]) > time:
			keep.append(h)
			continue
		var t: BattleSoldier = h["target"]
		if h["hit"] and t.on_field():
			_apply_damage(h["from"], h["group"], t, h["damage"], true)
	_pending_hits = keep


func _apply_damage(from: Vector2, attacker: BattleGroup, t: BattleSoldier, base: float, missile := false) -> void:
	if not t.on_field():
		return  # another blow of this same step already felled him: nobody dies twice
	var tg := t.group
	var side := side_of_attack(tg, from, t.pos)
	var mult: float = [1.0, _r("flank_damage", 1.25), _r("rear_damage", 1.5)][side]
	var defensive := tg.stance == "defensive" and tg.can_fight()
	if defensive:
		mult *= _r("defensive_missile", 0.7) if missile else _r("defensive_melee", 0.85)
	if missile and tg.unit.get("roof", false) and rng.randf() < _r("roof_block", 0.85):
		tg.last_hit = time
		events.append({"type": "block", "soldier": t, "side": side, "from": from, "missile": missile, "stone": missile and String(attacker.unit.get("id", "")) == "slinger"})
		return
	# Blocks and critical blows (0.1.23, zé): a blow either lands in full, is blocked or is a critical.
	# Only a man facing the blow can block it: melee men parry some frontal blows, shields catch more
	# (and catch missiles), a shield wall most. From the side or behind nothing is blocked.
	var block := 0.0
	if side == 0 and tg.can_fight():
		if tg.shield_wall:
			var wall := _ability("shield_wall")
			block = float(wall.get("block_missile", 0.75)) if missile else float(wall.get("block_melee", 0.55))
		elif tg.unit.get("shield", false):
			block = _r("shield_block_missile", 0.4) if missile else _r("shield_block_melee", 0.35)
		elif not missile and not tg.is_ranged():
			block = _r("melee_block", 0.2)
	if block > 0.0 and rng.randf() < block:
		tg.last_hit = time
		events.append({"type": "block", "soldier": t, "side": side, "from": from, "missile": missile, "stone": missile and String(attacker.unit.get("id", "")) == "slinger"})
		return
	if rng.randf() < _r("crit_chance", 0.1):
		mult *= _r("crit_missile", 3.0) if missile else _r("crit_melee", 2.6)
	if terrain.height(from) - terrain.height(t.pos) > _r("height_bonus_m", 1.5):
		mult *= _r("height_damage", 1.2)
	if time < tg.fury_until:
		mult *= float(_ability("fury").get("taken_mult", 1.25))
	# Bad footing on a steep slope: no formation, no shields set; easy prey, above all for missiles.
	if terrain.slope_at(t.pos) > _r("climb_exposed_slope", 0.8):
		mult *= _r("climb_exposed_missile", 1.4) if missile else _r("climb_exposed_melee", 1.2)
	# A group fighting badly (low morale, flanked, outnumbered) also guards itself badly.
	mult *= 1.0 + (1.0 - tg.fight) * _r("weak_taken", 0.5)
	# How well the striker's group fights scales what gets through the armour (after it, so a weak
	# group still hurts: before, armour ate almost all of a shaken group's blows).
	var dmg := maxf(1.0, base - float(tg.unit.get("armor", 0))) * mult * attacker.fight \
		* (team_strength[attacker.team] if attacker.team < team_strength.size() else 1.0)
	t.hp -= dmg
	if not missile:
		tg.hit_from[side] = time
	if tg.state == "ready":
		var mm: float = [1.0, _r("flank_morale", 2.5), _r("rear_morale", 4.0)][side]
		var mm2 := _r("defensive_morale", 0.75) if defensive else 1.0
		if tg.shield_wall:
			mm2 *= float(_ability("shield_wall").get("morale", 0.7))
		if tg.shield_wall or defensive:
			mm2 *= [1.0, _r("anchored_one_morale", 0.75), _r("anchored_both_morale", 0.45)][tg.anchored]
		tg.morale -= _r("morale_per_hit", 0.6) * mm * mm2
	tg.last_hit = time
	if t.hp > 0.0:
		var push := t.pos - from
		if push.length() > 0.01:
			var np := t.pos + push.normalized() * _r("knockback", 0.25)
			if terrain.walkable(np):
				t.pos = np
		events.append({"type": "hit", "soldier": t, "side": side, "from": from, "missile": missile, "stone": missile and String(attacker.unit.get("id", "")) == "slinger"})
	if t.hp <= 0.0:
		t.alive = false
		t.hp = 0.0
		losses[tg.team] += 1
		attacker.kills += 1
		if tg.state == "ready":
			tg.morale -= _r("morale_per_death", 8)
		if t == chief:
			_chief_fell(tg)
		events.append({"type": "death", "group": tg, "soldier": t, "side": side, "from": from})


func _chief_fell(his: BattleGroup) -> void:
	## Everybody sees it, his own men first.
	for g in groups_of(his.team):
		g.morale = maxf(0.0, g.morale - _r("chief_fell_morale", 25) * (1.0 if g == his else 0.5))
	events.append({"type": "chief_fell", "group": his})


func _separate() -> void:
	## Bodies keep apart (body_gap, 0.95 m). Uses the grid, so the cost grows with the crowd, not its square.
	for cell: Array in _grid.values():
		for a: BattleSoldier in cell:
			if a.on_field():
				_push_apart(a, _men_round(a.pos), _v_body_gap)


func _push_apart(a: BattleSoldier, others: Array, min_d: float) -> void:
	## Bodies keep apart; a soldier standing his ground gives way much less than an enemy walking into him.
	var aid := a.iid
	var min_d2 := min_d * min_d
	var look2 := maxf(_crowd_r2, min_d2)
	for b: BattleSoldier in others:
		if b.iid <= aid:
			continue
		var d := a.pos - b.pos
		var l2 := d.length_squared()
		if l2 >= look2 or not b.alive or b.left:
			continue
		if l2 < _crowd_r2 and a.team == b.team:
			a.crowd += 1
			b.crowd += 1
		if l2 >= min_d2:
			continue
		var l := sqrt(l2)
		if l < 0.001:
			d = Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1))
			l = maxf(d.length(), 0.001)
		var foes := a.team != b.team
		var wa := _v_planted_push if a.planted and foes else 1.0
		var wb := _v_planted_push if b.planted and foes else 1.0
		var push := d / l * (min_d - l)
		# Friends who only brush each other are eased apart by the crowd's pressure (_flow); a hard
		# shove here every step made walking groups shake. Only a deep overlap is fixed at once.
		if not foes and l > min_d * _v_friend_hard_gap:
			push *= _v_friend_push
		var pa := push * (wa / (wa + wb))
		var pb := push * (wb / (wa + wb))
		if terrain.walkable(a.pos + pa):
			a.pos += pa
		if terrain.walkable(b.pos - pb):
			b.pos -= pb
