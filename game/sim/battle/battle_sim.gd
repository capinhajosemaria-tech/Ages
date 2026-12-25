class_name BattleSim
extends BattleOrders
## The tactical battle as pure rules: groups, orders, formations, melee, missiles, morale.
## Deterministic for a given seed. Scenes only read it and call the order_* functions.


static func create(data: GameData, setup: Dictionary, battle_rules: Dictionary = {}) -> BattleSim:
	var sim := BattleSim.new()
	sim.rules = battle_rules if not battle_rules.is_empty() else load_rules()
	sim.tick = float(sim.rules.get("tick", 1.0 / 30.0))
	sim._read_rules()
	sim.rng.seed = int(setup.get("seed", 1))
	sim.terrain = BattleTerrain.from_dict(setup.get("map", {}), sim.rules)
	sim.abilities = data.abilities
	sim._cell = float(sim.rules.get("grid_cell", 4))
	var size: int = int(setup.get("group_size", 6))
	var teams: Array = setup.get("teams", [])
	for team in teams.size():
		var t: Dictionary = teams[team]
		sim.team_names[team] = String(t.get("name", sim.team_names[team]))
		for g: Dictionary in t.get("groups", []):
			var unit := sim._unit_record(data, String(g.get("era", setup.get("era", ""))), g["unit"])
			if unit.is_empty():
				push_error("BattleSim: unknown unit %s" % g["unit"])
				continue
			sim.muster(team, unit, g, size)
	if String(setup.get("enemy_posture", "attack")) != "defend":
		sim.fort_team = PLAYER
	sim._set_up_gates()
	sim.ai = BattleAI.new(ENEMY)
	sim.ai.posture = String(setup.get("enemy_posture", "attack"))
	sim.ai.style = String(setup.get("ai_style", "balanced"))
	sim.waves = BattleWaves.of(sim, data, setup)
	sim.midline = float(setup.get("midline", 0))
	sim.rim_deploy = bool(setup.get("rim_deploy", true))
	var level := String(setup.get("difficulty", "even"))
	sim.team_strength[ENEMY] = float(sim.rules.get("ai_strength_" + level, 1.0))
	if setup.has("deploy_line"):
		sim.phase = "deploy"
		sim.deploy_line = float(setup["deploy_line"])
	return sim


func start_battle() -> void:
	## End the deployment: the clock starts and the enemy moves.
	if phase != "deploy":
		return
	phase = "battle"
	time = 0.0
	for g in groups:
		g.ready_at.clear()
	events.append({"type": "start"})


func muster(team: int, unit: Dictionary, g: Dictionary, size: int) -> BattleGroup:
	## Sets a group down as a map, a scenario or a wave describes it.
	var at := Vector2(g["x"], g["z"])
	at = terrain.out_of_deep(terrain.clamp_to_map(at, 4.0), at)
	var grp := add_group(team, unit, at, int(g.get("size", size)) + (1 if g.has("chief") else 0))
	grp.hold_until = float(g.get("hold_until", 0))
	grp.formation = String(g.get("formation", "line"))
	grp.era = String(g.get("era", ""))
	grp.reckless = bool(g.get("reckless", false))
	set_rank(grp, String(g.get("rank", "recruit")))
	# Scenarios lay the groups out in real formations: front width and facing (0.1.18).
	if g.has("files") or g.has("face"):
		grp.files = int(g.get("files", 0))
		if g.has("face"):
			var face := Vector2(float(g["face"][0]), float(g["face"][1]))
			if face.length() > 0.01:
				grp.facing = face.normalized()
				grp.desired_facing = grp.facing
		_compute_slots(grp)
		for s in grp.soldiers:
			s.pos = terrain.reachable_toward(grp.slots[s], grp.anchor)
			s.facing = grp.facing
	if g.has("chief"):
		_bring_chief(grp, String(g["chief"]))
	if String(g.get("stance", "")) == "defensive":
		order_defend(grp)
	return grp


func _bring_chief(g: BattleGroup, ability: String) -> void:
	## The Chieftain walks in the front rank, one man more than the band has, and is harder to kill.
	chief = g.soldiers[0]
	chief_ability = ability
	chief.max_hp *= _r("chief_hp", 3.0)
	chief.hp = chief.max_hp


func add_group(team: int, unit: Dictionary, at: Vector2, count: int) -> BattleGroup:
	var g := BattleGroup.new()
	g.id = groups.size()
	g.team = team
	g.unit = unit
	g.anchor = at
	g.facing = -edge_dir(team)
	g.desired_facing = g.facing
	g.max_morale = float(unit.get("morale", 50))
	g.morale = g.max_morale
	g.start_size = count
	for i in count:
		var s := BattleSoldier.new()
		s.group = g
		s.side = 1 if i % 2 == 0 else -1
		s.max_hp = float(unit.get("hp", 100))
		s.hp = s.max_hp
		s.facing = g.facing
		g.soldiers.append(s)
	_compute_slots(g)
	for s in g.soldiers:
		s.pos = g.slots[s]
	groups.append(g)
	return g


func step(dt: float) -> void:
	if result != "":
		return
	time += dt
	_read_rules()
	if waves != null and phase == "battle":
		waves.step(self, dt)
	if ai != null and phase == "battle":
		ai.update(self)
	_resolve_hits()
	_build_grid()
	_engaged_last = _engaged
	_engaged = {}
	for g in groups:
		_update_group(g, dt)
	if phase == "battle":
		_keep_apart()
	# Blows land at once, so whoever is updated first strikes first: take the groups in turn from the
	# front and from the back of the list, so neither army always gets the first blow (0.1.22: the
	# player's side won every even fight).
	_steps += 1
	_claim_foes()
	var n := groups.size()
	for k in n:
		var g := groups[k if _steps % 2 == 0 else n - 1 - k]
		if g.on_field():
			g.now_pace = pace(g)
			g.now_follow = g.now_pace * _formation_speed(g) * _r("catch_up", 1.3)
			g.now_reach = _reach(g)
			for s in g.soldiers:
				_update_soldier(s, g, dt)
	_separate()
	if phase == "battle":
		_strike_gates(dt)
		_check_result()


func run(seconds: float) -> void:
	var steps := int(ceil(seconds / tick))
	for i in steps:
		step(tick)


func _check_result() -> void:
	var active := [false, false]
	var present := [false, false]
	for g in groups:
		present[g.team] = true
		if g.can_fight():
			active[g.team] = true
	if waves != null and waves.to_come(ENEMY):
		# More of them are on the way: only a defeat can end it now.
		present[ENEMY] = true
		active[ENEMY] = true
	if not (present[PLAYER] and present[ENEMY]):
		return
	if active[PLAYER] and active[ENEMY]:
		return
	if not active[PLAYER] and not active[ENEMY]:
		result = "draw"
	elif active[PLAYER]:
		result = "victory"
	else:
		result = "defeat"
	events.append({"type": "end", "result": result})


func _update_group(g: BattleGroup, dt: float) -> void:
	if not g.on_field():
		return
	if g.alive_count() == 0:
		g.state = "gone" if g.survivors() > 0 else "dead"
		return
	g.morale = maxf(g.morale, 0.0)
	if time - g.last_hit > 3.0:
		g.morale = minf(g.max_morale, g.morale + _r("morale_regen", 2) * dt)
	if chief != null and chief.on_field() and chief.team == g.team and chief.pos.distance_to(g.center) < _r("chief_reach", 18):
		g.morale = minf(g.max_morale, g.morale + _r("chief_morale", 1.5) * dt)
	# Attacked from the side or behind: morale drains every second; worst when surrounded.
	if is_surrounded(g):
		g.morale -= _r("surrounded_morale", 4.0) * dt
	elif is_flanked(g):
		g.morale -= _r("flanked_morale", 1.5) * dt
	g.morale = maxf(g.morale, 0.0)
	g.fight = fight_mult(g)
	var flanked := is_flanked(g)
	if flanked and not g.was_flanked:
		events.append({"type": "flanked", "group": g})
	g.was_flanked = flanked
	# A shield wall holds for its 8 s while the men stand; told to walk anywhere, they break it (zé).
	if g.shield_wall and phase == "battle" and (time >= g.wall_until or not g.waypoints.is_empty() or g.charging \
			or g.order in ["move", "form", "attack", "flank", "advance", "retreat", "encircle", "breach"]):
		_lower_wall(g)
		events.append({"type": "ability", "group": g, "id": "shield_wall"})
	var was_wavering := is_wavering(g)
	if g.charging and (time > g.charge_until or g.order != "attack" or not _charge_left(g)):
		g.charging = false
	match g.order:
		"guard":
			# With no orders (zé 0.1.23): melee men go for an enemy that comes within guard_contact m of
			# them; missile troops shoot whatever is in range (and fight hand to hand what reaches them).
			# A shield wall stands and fights where it is: going for the foe broke the wall on the first
			# contact (0.1.24 bug, zé: charges against a shield wall).
			if not g.is_ranged() and not g.shield_wall and (_steps + g.id) % 6 == 0:  # (a fifth of a second is soon enough)
				var foe := _foe_within(g, _r("guard_contact", 3.0))
				if foe != null:
					order_attack(g, foe)
		"encircle":
			var et := g.target_group
			if et == null or not et.on_field():
				order_guard(g)
			else:
				g.anchor = g.centroid()
				var ec := et.centroid()
				if ec.distance_to(g.anchor) > 0.5:
					g.desired_facing = (ec - g.anchor).normalized()
		"advance":
			# Walk slowly, in the group's own formation, toward the nearest enemy (round obstacles);
			# in range, melee troops go in and missile troops stand and shoot (zé, 2026-12-08).
			var foe := _nearest_group(g, INF)
			if time - g.last_contact < 0.3 or foe == null:
				order_guard(g)
			else:
				var fc := foe.centroid()
				var dist := g.anchor.distance_to(fc)
				if g.is_ranged() and dist <= float(g.unit.get("range", 20)) * 0.9:
					order_hold(g)
					g.desired_facing = (fc - g.anchor).normalized()
				elif not g.is_ranged() and dist <= _r("advance_engage", 12):
					order_attack(g, foe)
				else:
					var path := terrain.route(g.anchor, fc, _r("route_clearance", 1.0))
					var dir := (path[0] - g.anchor).normalized()
					if path.size() > 1 and g.anchor.distance_to(path[0]) < 0.5:
						dir = (path[1] - g.anchor).normalized()
					var next := g.anchor + dir * g.advance_speed * terrain.climb_mult(g.anchor) * terrain.speed_mult(g.anchor, g.forest_expert()) * dt
					if terrain.walkable(next):
						g.anchor = next
					if dir != Vector2.ZERO:
						g.desired_facing = dir
		"flank":
			var ft := g.target_group
			if ft == null or not ft.on_field():
				order_guard(g)
			else:
				_advance_anchor(g, dt)
				if g.waypoints.is_empty():
					order_attack(g, ft)
		"form":
			if time - g.last_contact < 0.3 or _formed(g):
				g.order = "guard"
		"move", "retreat":
			if g.form_up and _form_near(g):
				_start_forming(g)
				_compute_slots(g)
				return
			# A moving group stops to fight what it bumps into, then goes on.
			if not (g.order == "move" and time - g.last_contact < 0.5):
				_advance_anchor(g, dt)
			if g.waypoints.is_empty():
				if g.order == "retreat" and not terrain.joined(g.anchor, Vector2(g.anchor.x, edge_dir(g.team).y * (terrain.half() - 2.0))):
					order_guard(g)  # shut in: nowhere to run to
				elif g.order == "retreat":
					g.state = "gone"
					for s in g.soldiers:
						if s.alive:
							s.left = true
					events.append({"type": "left", "group": g})
					return
				g.order = "guard"
				if g.end_facing != Vector2.ZERO:
					g.desired_facing = g.end_facing
		"breach":
			if not gate_shut(g.gate):
				var after := g.target_group
				order_guard(g)
				if after != null and after.on_field() and not is_ram(g):
					order_attack(g, after)
			else:
				_advance_anchor(g, dt)
				if g.anchor.distance_to(breach_spot(g, g.gate)) < 8.0:
					g.desired_facing = (terrain.gates[g.gate]["mid"] - g.anchor).normalized()
		"attack":
			var tg := g.target_group
			if tg == null or not tg.on_field():
				order_guard(g)
			else:
				var c := _reach_point(tg)
				var d := g.anchor.distance_to(c)
				var stand := float(g.unit.get("range", 2)) * 0.85 if g.is_ranged() else 1.0
				if not g.is_ranged():
					# The formation stops where the two front ranks meet, instead of its middle walking
					# into the enemy's middle (zé, 2026-12-09: melee got bunched up into one heap).
					var sp := _r("spacing", 1.4)
					stand = _half_depth(g, sp) + _half_depth(tg, sp) + _reach(g) + _r("contact_gap", 0.3)
				if not g.is_ranged() and (_steps + g.id) % 6 == 0 and not terrain.gates.is_empty() \
						and gate_in_the_way(g, c) >= 0 and not terrain.is_inside(g.anchor):
					order_attack(g, tg)  # shut in our face: break it down
					return
				if d > stand:
					g.near_since = time
				# Near enough, but for a while nobody has crossed spears: a wall lies between, or the ranks
				# are so deep (on stairs, on a bridge) that the front stopped short. On, until they meet.
				if d > stand or (not g.is_ranged() and time - maxf(g.near_since, g.last_contact) > 2.0):
					# (the way there is dear to work out: five times a second is soon enough)
					if g.waypoints.is_empty() or (_steps + g.id) % 6 == 0:
						g.waypoints = terrain.route(g.anchor, c, _r("route_clearance", 1.0))
					_advance_anchor(g, dt)
				if d > 0.5:
					g.desired_facing = (c - g.anchor).normalized()
	if is_wavering(g) and not was_wavering:
		events.append({"type": "waver", "group": g})
	_reform(g)
	_turn(g, dt)
	_compute_slots(g)
	var planted := is_planted(g)
	for s in g.soldiers:
		s.planted = planted
	if planted:
		_read_ends(g)
	else:
		g.anchored = 0
		g.walled = 0
