class_name BattleOrders
extends BattleCombat
## What a group can be told to do: move, attack, formations, joining, splitting and abilities.
## See BattleState for the layers.


func order_move(g: BattleGroup, to: Vector2, face := Vector2.ZERO) -> void:
	if not g.can_fight():
		return
	to = terrain.clamp_to_map(to, 2.0)
	if phase == "deploy" and g.team == PLAYER:
		to.y = maxf(to.y, deploy_line)
	elif phase == "deploy":
		to.y = minf(to.y, enemy_deploy_line())
	g.order = "move"
	g.stance = "normal"
	g.form_up = false
	g.target_group = null
	g.end_facing = face.normalized()
	g.goal = to
	if terrain.on_walk(to):
		# Up on the wall each man takes his own way up the stairs, and they line the parapet.
		to = terrain.walk_spot(to)
		g.end_facing = terrain.outward(to)
		g.form_up = true
	elif terrain.zone(g.anchor) != BattleWalls.GROUND:
		g.form_up = true
	if phase == "deploy" and rim_deploy and not terrain.reachable(g.anchor, to) and terrain.walkable(to):
		# Deployment is placing, not marching: a spot the men can't walk to (a rim above cliffs)
		# is still a place to put them before the battle.
		g.anchor = to
		if g.end_facing != Vector2.ZERO:
			g.facing = g.end_facing
			g.desired_facing = g.end_facing
		_compute_slots(g)
		for s in g.soldiers:
			if s.on_field():
				s.pos = g.slots[s]
				s.path.clear()
		g.waypoints.clear()
		g.order = "guard"
		return
	g.waypoints = terrain.route(g.anchor, to, _r("route_clearance", 1.0))


func order_flank(g: BattleGroup, target: BattleGroup) -> void:
	## Go wide round the nearer side of the enemy line and hit it from the flank or the rear.
	if phase == "deploy" or not g.can_fight() or target == null or not target.on_field() or target.team == g.team:
		return
	var tc := target.centroid()
	var side := Vector2(-target.facing.y, target.facing.x)
	if side.dot(g.anchor - tc) < 0.0:
		side = -side
	var hw := _half_width(target, _r("spacing", 1.4))
	var wide := _r("flank_wide", 7.0)
	var p1 := terrain.firm_toward(terrain.out_of_deep(terrain.clamp_to_map(tc + side * (hw + wide) + target.facing * 2.0, 2.0), g.anchor), tc)
	var p2 := terrain.firm_toward(terrain.out_of_deep(terrain.clamp_to_map(tc + side * (hw + 3.0) - target.facing * wide, 2.0), p1), tc)
	var path := terrain.route(g.anchor, p1, _r("route_clearance", 1.0))
	path.append_array(terrain.route(p1, p2, _r("route_clearance", 1.0)))
	g.waypoints = path
	g.order = "flank"
	g.target_group = target
	g.end_facing = Vector2.ZERO
	g.stance = "normal"
	g.shield_wall = false
	events.append({"type": "flank", "group": g, "target": target})


func order_encircle(g: BattleGroup, target: BattleGroup) -> void:
	## Spread round the enemy group in a ring, close to it, and strike it from every side (zé 0.1.23,
	## replaces the wide flank march for the player). Missile troops just attack.
	if phase == "deploy" or not g.can_fight() or target == null or not target.on_field() or target.team == g.team:
		return
	if g.is_ranged() or gate_in_the_way(g, _reach_point(target)) >= 0:
		order_attack(g, target)  # (a gate in the way must come down first)
		return
	g.order = "encircle"
	g.target_group = target
	g.stance = "normal"
	g.shield_wall = false
	g.waypoints.clear()
	g.end_facing = Vector2.ZERO
	g.slot_form = ""
	for s in g.soldiers:
		s.ring_way = 0.0
		s.ring_in = false
	events.append({"type": "flank", "group": g, "target": target})


func order_fall_back(g: BattleGroup) -> void:
	## Run fall_back_distance m back, away from the nearest enemy, and turn to face it (zé 0.1.23).
	if phase == "deploy" or not g.can_fight():
		return
	var foe := _nearest_group(g, 1000.0)
	var away := edge_dir(g.team)
	if foe != null and foe.centroid().distance_to(g.anchor) > 0.1:
		away = (g.anchor - foe.centroid()).normalized()
	var to := terrain.out_of_deep(terrain.clamp_to_map(g.anchor + away * _r("fall_back_distance", 12.0), 2.0), g.anchor)
	order_move(g, to, -away)
	g.run_until = time + _r("fall_back_run", 5.0)


func order_attack(g: BattleGroup, target: BattleGroup) -> void:
	if phase == "deploy" or not g.can_fight() or target == null or target.team == g.team or not target.on_field():
		return
	var gate := gate_in_the_way(g, _reach_point(target))
	if gate >= 0 and not g.is_ranged() and not terrain.is_inside(g.anchor):
		order_breach(g, gate)
		g.target_group = target
		return
	g.order = "attack"
	g.near_since = time
	g.stance = "normal"
	g.target_group = target
	g.waypoints.clear()


func order_breach(g: BattleGroup, gate: int) -> void:
	## Go to a shut gate and break it down: quick with a battering ram, slow by hand.
	if phase == "deploy" or not g.can_fight() or g.is_ranged() or not gate_shut(gate):
		return
	g.stance = "normal"
	if g.order == "breach" and g.gate == gate:
		return
	g.order = "breach"
	g.gate = gate
	g.ram_swing = 0.0
	g.target_group = null
	g.form_up = false
	g.waypoints = terrain.route(g.anchor, breach_spot(g, gate), _r("route_clearance", 1.0))


func order_hold(g: BattleGroup) -> void:
	## Stand firm: fight only what reaches the formation. Braces against charges.
	if not g.can_fight():
		return
	g.order = "hold"
	g.target_group = null
	g.waypoints.clear()


func order_defend(g: BattleGroup) -> void:
	## H: stand firm in defensive stance.
	if not g.can_fight():
		return
	order_hold(g)
	g.stance = "defensive"


func order_formation(gs: Array[BattleGroup], a: Vector2, b: Vector2, formation: String, toward: Vector2) -> void:
	## Lay the groups out on the segment a-b, as one line (facing the side of `toward`) or one column (marching a to b).
	var live: Array[BattleGroup] = []
	var total := 0
	for g in gs:
		if g.can_fight():
			live.append(g)
			total += g.alive_count()
	if live.is_empty() or a.distance_to(b) < 0.5:
		return
	var dir := (b - a).normalized()
	var length := a.distance_to(b)
	var spacing := _r("spacing", 1.4)
	live.sort_custom(func(x: BattleGroup, y: BattleGroup) -> bool: return x.anchor.dot(dir) < y.anchor.dot(dir))
	if formation == "line":
		var face := Vector2(-dir.y, dir.x)
		if face.dot(toward - (a + b) * 0.5) < 0.0:
			face = -face
		var along := 0.0
		for g in live:
			var share := length * g.alive_count() / float(total)
			g.formation = "line"
			var room := share - (_r("group_gap", 1.2) if live.size() > 1 else 0.0)
			g.files = clampi(int(round(room / spacing)) + 1, 1, g.alive_count())
			order_move(g, a + dir * (along + share * 0.5), face)
			g.form_up = g.order == "move"
			along += share
	else:
		live.reverse()
		var back := 0.0
		for g in live:
			g.formation = "column"
			g.files = 0
			var depth := ceili(g.alive_count() / float(int(_r("column_width", 2)))) * spacing
			order_move(g, b - dir * back, dir)
			g.form_up = g.order == "move"
			back += depth + spacing


func join_groups(gs: Array[BattleGroup]) -> Array[BattleGroup]:
	## J (zé, 0.1.28): the chosen groups become one group per troop, in line where they stand (one
	## group has one kind of soldier: its weapons, abilities and morale). Several kinds stand together,
	## melee in front and missile troops behind.
	if gs.size() > 1 and not gs.all(func(g: BattleGroup) -> bool: return terrain.joined(g.anchor, gs[0].anchor)):
		# A shut gate between them: those inside join, and those outside.
		var inside: Array[BattleGroup] = []
		var outside: Array[BattleGroup] = []
		for g in gs:
			(inside if terrain.is_inside(g.anchor) else outside).append(g)
		if not inside.is_empty() and not outside.is_empty():
			return join_groups(inside) + join_groups(outside)
	var by_unit: Dictionary = {}
	for g in gs:
		if g.can_fight():
			var key := String(g.unit.get("id", ""))
			if not by_unit.has(key):
				by_unit[key] = []
			by_unit[key].append(g)
	var out: Array[BattleGroup] = []
	var merged := false
	var ranks := ["recruit", "veteran", "elite"]
	for key: String in by_unit:
		var list: Array = by_unit[key]
		var first: BattleGroup = list[0]
		if list.size() == 1:
			out.append(first)
			continue
		merged = true
		var men := 0
		var morale := 0.0
		var face := Vector2.ZERO
		var rank := first.rank
		for g: BattleGroup in list:
			men += g.alive_count()
			morale += g.morale / maxf(1.0, g.max_morale) * g.alive_count()
			face += g.facing * g.alive_count()
			# The new group knows what all its men know.
			if ranks.find(g.rank) < ranks.find(rank):
				rank = g.rank
		for g: BattleGroup in list.slice(1):
			first.start_size += g.start_size
			first.kills += g.kills
			first.last_contact = maxf(first.last_contact, g.last_contact)
			for id: String in g.ready_at:
				first.ready_at[id] = maxf(float(first.ready_at.get(id, 0.0)), float(g.ready_at[id]))
			for s in g.soldiers:
				s.group = first
				first.soldiers.append(s)
			g.soldiers.clear()
			g.start_size = 0
			g.state = "merged"
			g.waypoints.clear()
		set_rank(first, rank)
		first.morale = first.max_morale * morale / maxf(1.0, men)
		if face.length() > 0.01:
			first.facing = face.normalized()
			first.desired_facing = first.facing
		first.shield_wall = false
		first.charging = false
		first.formation = "line"
		first.files = clampi(ceili(sqrt(men * 3.0)), 1, 14)
		first.anchor = _join_spot(first)
		out.append(first)
		events.append({"type": "regroup", "group": first, "from": list.slice(1)})
	if not merged and out.size() < 2:
		return out
	# Set them down as one body: melee side by side in front, missile troops side by side behind.
	var c := Vector2.ZERO
	var look := Vector2.ZERO
	for g in out:
		c += g.centroid()
		look += g.facing
	c = _where_they_stand(out, c / maxf(1.0, out.size()))
	look = look.normalized() if look.length() > 0.01 else -edge_dir(out[0].team)
	var right := Vector2(-look.y, look.x)
	var back := 0.0
	for ranged in [false, true]:
		var row: Array[BattleGroup] = []
		var width := 0.0
		var depth := 0.0
		for g in out:
			if g.is_ranged() == ranged:
				g.count = g.alive_count()
				row.append(g)
				width += _half_width(g, _r("spacing", 1.4)) * 2.0 + 2.5
				depth = maxf(depth, _half_depth(g, _r("spacing", 1.4)) * 2.0)
		row.sort_custom(func(a: BattleGroup, b: BattleGroup) -> bool: return a.anchor.dot(right) < b.anchor.dot(right))
		var x := -width * 0.5
		for g in row:
			var w := _half_width(g, _r("spacing", 1.4)) * 2.0 + 2.5
			var at := terrain.firm_toward(terrain.out_of_deep(c + right * (x + w * 0.5) - look * back, c), c)
			if terrain.on_walk(at) != terrain.on_walk(c):
				at = c
			order_move(g, at, look)
			if g.order == "move":
				_start_forming(g)
			x += w
		if not row.is_empty():
			back += depth + 3.0
	return out


func _join_spot(g: BattleGroup) -> Vector2:
	return _where_they_stand([g], g.centroid())


func _where_they_stand(gs: Array[BattleGroup], c: Vector2) -> Vector2:
	## The middle of some men; the man nearest to it when that is rock, water or a fort they stand
	## around (its walls, or its yard behind a shut gate).
	var best := c
	var near := INF
	for g in gs:
		for s in g.soldiers:
			if s.on_field() and s.pos.distance_squared_to(c) < near and terrain.walkable(s.pos):
				near = s.pos.distance_squared_to(c)
				best = s.pos
	return c if terrain.walkable(c) and not terrain.on_walk(c) and terrain.joined(c, best) else best


func regroup(chosen: Array[BattleSoldier]) -> Array[BattleGroup]:
	## The chosen soldiers become groups of their own, one per unit type. A whole group chosen stays as it is.
	var by_unit: Dictionary = {}
	for s in chosen:
		if s.on_field() and s.group != null and s.group.can_fight():
			var key := String(s.group.unit.get("id", ""))
			if not by_unit.has(key):
				by_unit[key] = []
			by_unit[key].append(s)
	var out: Array[BattleGroup] = []
	for key: String in by_unit:
		var all_picked: Array = by_unit[key]
		# Groups chosen whole stay as they are, in their own formation (zé, 2026-12-08: selecting
		# everything for an advance must not melt the army into one group per type).
		var per_group: Dictionary = {}
		for s: BattleSoldier in all_picked:
			if not per_group.has(s.group):
				per_group[s.group] = 0
			per_group[s.group] += 1
		var picked: Array = []
		for s: BattleSoldier in all_picked:
			if per_group[s.group] == s.group.alive_count():
				if not s.group in out:
					out.append(s.group)
			else:
				picked.append(s)
		if picked.is_empty():
			continue
		var first: BattleGroup = (picked[0] as BattleSoldier).group
		var whole := true
		for s: BattleSoldier in picked:
			if s.group != first:
				whole = false
		if whole and picked.size() == first.alive_count():
			out.append(first)
			continue
		var ng := BattleGroup.new()
		ng.id = groups.size()
		ng.team = first.team
		ng.unit = first.unit
		ng.formation = first.formation
		ng.max_morale = first.max_morale
		var morale_sum := 0.0
		var facing_sum := Vector2.ZERO
		var olds: Array[BattleGroup] = []
		for s: BattleSoldier in picked:
			var old := s.group
			morale_sum += old.morale
			facing_sum += old.facing
			old.soldiers.erase(s)
			old.start_size -= 1
			if not old in olds:
				olds.append(old)
			s.group = ng
			ng.soldiers.append(s)
		ng.morale = morale_sum / picked.size()
		ng.facing = facing_sum.normalized() if facing_sum.length() > 0.01 else -edge_dir(ng.team)
		ng.desired_facing = ng.facing
		ng.start_size = ng.soldiers.size()
		ng.anchor = ng.centroid()
		groups.append(ng)
		for old in olds:
			if old.alive_count() == 0:
				old.state = "merged"
		events.append({"type": "regroup", "group": ng, "from": olds})
		out.append(ng)
	return out


func order_advance(gs: Array[BattleGroup], toward: Vector2) -> void:
	## Walk forward together, slowly, keeping the line: everyone at the pace of the slowest group.
	if phase == "deploy" or gs.is_empty():
		return
	var avg := Vector2.ZERO
	var speed := INF
	var n := 0
	for g in gs:
		if g.can_fight():
			avg += g.anchor
			speed = minf(speed, pace(g))
			n += 1
	if n == 0:
		return
	avg /= n
	var dir := (toward - avg).normalized()
	if dir == Vector2.ZERO:
		dir = -edge_dir(gs[0].team)
	for g in gs:
		if not g.can_fight():
			continue
		g.order = "advance"
		g.advance_dir = dir
		g.advance_speed = speed * _r("advance_mult", 0.7)
		g.waypoints.clear()
		g.target_group = null
		g.end_facing = Vector2.ZERO
		g.desired_facing = dir


func order_stop(gs: Array[BattleGroup]) -> void:
	## Halt where they are and stand guard.
	for g in gs:
		if g.can_fight() and g.order in ["advance", "move", "form", "attack", "flank", "encircle", "breach"]:
			order_guard(g)


func order_guard(g: BattleGroup) -> void:
	## Stand, but go for melee enemies that come within guard_radius. What a group does after a move.
	if not g.can_fight():
		return
	g.order = "guard"
	g.target_group = null
	g.waypoints.clear()


func split_group(g: BattleGroup) -> BattleGroup:
	## Split a group in two halves side by side. Returns the new group, or null if too small.
	if not g.can_fight() or g.alive_count() < 2:
		return null
	var alive: Array[BattleSoldier] = []
	for s in g.soldiers:
		if s.on_field():
			alive.append(s)
	var right := Vector2(-g.facing.y, g.facing.x)
	alive.sort_custom(func(a: BattleSoldier, b: BattleSoldier) -> bool: return a.pos.dot(right) < b.pos.dot(right))
	var moving := alive.slice(alive.size() / 2)
	var ng := BattleGroup.new()
	ng.id = groups.size()
	ng.team = g.team
	ng.unit = g.unit
	ng.formation = g.formation
	ng.facing = g.facing
	ng.desired_facing = g.facing
	ng.max_morale = g.max_morale
	ng.morale = g.morale
	ng.last_hit = g.last_hit
	for s: BattleSoldier in moving:
		g.soldiers.erase(s)
		s.group = ng
		ng.soldiers.append(s)
	ng.start_size = ng.soldiers.size()
	g.start_size = g.soldiers.size()
	var gap := maxf(g.width_m(_r("spacing", 1.4), int(_r("line_width", 8)), int(_r("column_width", 2))), 2.0) * 0.5 + 1.5
	ng.anchor = ng.centroid()
	g.anchor = g.centroid()
	groups.append(ng)
	order_move(g, g.anchor - right * gap * 0.5, g.facing)
	order_move(ng, ng.anchor + right * gap * 0.5, g.facing)
	events.append({"type": "split", "group": g, "new": ng})
	return ng


func order_retreat(g: BattleGroup) -> void:
	## Walk off the map by the edge the group came from. Survivors keep their lives.
	if phase == "deploy" or not g.can_fight():
		return
	var exit := Vector2(g.anchor.x, edge_dir(g.team).y * (terrain.half() - 0.5))
	g.order = "retreat"
	g.stance = "normal"
	g.target_group = null
	g.waypoints = terrain.route(g.anchor, exit, _r("route_clearance", 1.0))


func set_formation(g: BattleGroup, formation: String) -> void:
	if g.can_fight() and formation in ["line", "column"]:
		g.formation = formation


func use_ability(g: BattleGroup, id: String, target: BattleGroup = null) -> bool:
	if can_use(g, id, target) != "":
		return false
	var a := _ability(id)
	if id != "shield_wall":  # its rest starts when the wall comes down
		g.ready_at[id] = time + float(a.get("cooldown", 10))
	match id:
		"charge", "chiefs_charge":
			order_attack(g, target)
			g.charge_as = id
			g.charging = true
			g.charge_until = time + float(a.get("max_time", 12))
			for s in g.soldiers:
				s.charge_ready = true
		"shield_wall":
			if g.shield_wall:
				_lower_wall(g)
			else:
				g.shield_wall = true
				g.wall_until = time + float(a.get("duration", 8))
		"volley":
			for s in g.soldiers:
				if s.on_field():
					var best: BattleSoldier = null
					var best_d := float(g.unit.get("range", 20))
					for e in target.soldiers:
						if e.on_field() and e.pos.distance_to(s.pos) <= best_d:
							best_d = e.pos.distance_to(s.pos)
							best = e
					if best != null:
						_shoot(s, g, best, float(a.get("hit_bonus", 0.15)))
		"aimed_shot":
			g.aimed_until = time + float(a.get("duration", 8))
		"rally":
			g.morale = minf(g.max_morale, g.morale + float(a.get("morale", 30)))
		"fall_back":
			var foe := _nearest_group(g, 1000.0)
			var away := edge_dir(g.team)
			if foe != null and foe.center.distance_to(g.anchor) > 0.1:
				away = (g.anchor - foe.center).normalized()
			order_move(g, g.anchor + away * float(a.get("distance", 12)), -away)
			g.run_until = time + float(a.get("duration", 4))
		"rapid_fire":
			g.rapid_until = time + float(a.get("duration", 6))
		"hide":
			g.hidden_until = time + float(a.get("duration", 12))
		"war_cry":
			for x in groups_of(g.team):
				if x.on_field() and x.centroid().distance_to(chief.pos) <= float(a.get("reach", 25)):
					x.morale = minf(x.max_morale, x.morale + float(a.get("morale", 25)))
					x.cry_until = time + float(a.get("duration", 10))
		"fury":
			g.fury_until = time + float(a.get("duration", 8))
	events.append({"type": "ability", "group": g, "id": id})
	return true
