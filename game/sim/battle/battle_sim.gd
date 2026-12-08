class_name BattleSim
extends RefCounted
## The tactical battle as pure rules: groups, orders, formations, melee, missiles, morale.
## Deterministic for a given seed. Scenes only read it and call the order_* functions.

const PLAYER := 0
const ENEMY := 1

var rules: Dictionary = {}
var terrain: BattleTerrain
var groups: Array[BattleGroup] = []
var team_names: Array[String] = ["Player", "Enemy"]
var ai: BattleAI
var time := 0.0
var tick := 1.0 / 30.0
var rng := RandomNumberGenerator.new()
## "" while fighting, then "victory", "defeat" or "draw" (from the player's side).
var result := ""
## Things that happened, for the scene to show (shots, deaths, routs). The scene clears it.
var events: Array[Dictionary] = []
## Soldiers killed per team, for the result screen.
var losses := [0, 0]
var _pending_hits: Array[Dictionary] = []


static func load_rules() -> Dictionary:
	return GameData.read_json(GameData.DATA_DIR + "/common/battle_rules.json")


static func create(data: GameData, setup: Dictionary, battle_rules: Dictionary = {}) -> BattleSim:
	var sim := BattleSim.new()
	sim.rules = battle_rules if not battle_rules.is_empty() else load_rules()
	sim.tick = float(sim.rules.get("tick", 1.0 / 30.0))
	sim.rng.seed = int(setup.get("seed", 1))
	sim.terrain = BattleTerrain.from_dict(setup.get("map", {}), sim.rules)
	var size: int = int(setup.get("group_size", 6))
	var teams: Array = setup.get("teams", [])
	for team in teams.size():
		var t: Dictionary = teams[team]
		sim.team_names[team] = String(t.get("name", sim.team_names[team]))
		for g: Dictionary in t.get("groups", []):
			var unit := sim._unit_record(data, String(setup.get("era", "")), g["unit"])
			if unit.is_empty():
				push_error("BattleSim: unknown unit %s" % g["unit"])
				continue
			var grp := sim.add_group(team, unit, Vector2(g["x"], g["z"]), int(g.get("size", size)))
			grp.hold_until = float(g.get("hold_until", 0))
			grp.formation = String(g.get("formation", "line"))
	sim.ai = BattleAI.new(ENEMY)
	return sim


func _unit_record(data: GameData, era: String, unit_id: String) -> Dictionary:
	## The unit as it is in this age's roster; the newest version if no age is given.
	for u: Dictionary in data.rosters.get(era, []):
		if u["id"] == unit_id:
			return u
	return data.units.get(unit_id, {})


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
		s.max_hp = float(unit.get("hp", 100))
		s.hp = s.max_hp
		s.ammo = int(unit.get("ammo", 0))
		s.facing = g.facing
		g.soldiers.append(s)
	_compute_slots(g)
	for s in g.soldiers:
		s.pos = g.slots[s]
	groups.append(g)
	return g


func groups_of(team: int) -> Array[BattleGroup]:
	var out: Array[BattleGroup] = []
	for g in groups:
		if g.team == team:
			out.append(g)
	return out


func edge_dir(team: int) -> Vector2:
	## Direction of the map edge a team came from (and flees to).
	return Vector2(0, 1) if team == PLAYER else Vector2(0, -1)


func _r(key: String, default := 0.0) -> float:
	return float(rules.get(key, default))


# --- Orders -----------------------------------------------------------------

func order_move(g: BattleGroup, to: Vector2, face := Vector2.ZERO) -> void:
	if not g.can_fight():
		return
	to = terrain.clamp_to_map(to, 2.0)
	g.order = "move"
	g.stance = "normal"
	g.target_group = null
	g.waypoints = terrain.route(g.anchor, to)
	g.end_facing = face.normalized()


func order_attack(g: BattleGroup, target: BattleGroup) -> void:
	if not g.can_fight() or target == null or target.team == g.team or not target.on_field():
		return
	g.order = "attack"
	g.stance = "normal"
	g.target_group = target
	g.waypoints.clear()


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
			g.files = clampi(int(round(share / spacing)) + 1, 1, g.alive_count())
			order_move(g, a + dir * (along + share * 0.5), face)
			along += share
	else:
		live.reverse()
		var back := 0.0
		for g in live:
			g.formation = "column"
			g.files = 0
			var depth := ceili(g.alive_count() / float(int(_r("column_width", 2)))) * spacing
			order_move(g, b - dir * back, dir)
			back += depth + spacing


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
		var picked: Array = by_unit[key]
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
	if not g.can_fight():
		return
	var exit := Vector2(g.anchor.x, edge_dir(g.team).y * (terrain.half() - 0.5))
	g.order = "retreat"
	g.stance = "normal"
	g.target_group = null
	g.waypoints = terrain.route(g.anchor, exit)


func set_formation(g: BattleGroup, formation: String) -> void:
	if g.can_fight() and formation in ["line", "column"]:
		g.formation = formation


# --- Simulation ---------------------------------------------------------------

func step(dt: float) -> void:
	if result != "":
		return
	time += dt
	if ai != null:
		ai.update(self)
	_resolve_hits()
	for g in groups:
		_update_group(g, dt)
	for g in groups:
		if g.on_field():
			for s in g.soldiers:
				_update_soldier(s, g, dt)
	_separate()
	for g in groups:
		if g.state == "routing" and g.alive_count() == 0:
			g.state = "gone" if g.survivors() > 0 else "dead"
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
		if g.on_field():
			active[g.team] = true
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
	if g.state == "routing":
		g.anchor = g.centroid()
		if time - g.last_hit > _r("rally_quiet_time", 4):
			g.morale = minf(g.max_morale, g.morale + _r("morale_regen", 2) * 0.5 * dt)
		if g.morale >= _r("rally_fraction", 0.4) * g.max_morale:
			_rally(g)
		return
	if g.morale <= 0.0:
		_start_rout(g)
		return
	if time - g.last_hit > 3.0:
		g.morale = minf(g.max_morale, g.morale + _r("morale_regen", 2) * dt)
	var was_wavering := is_wavering(g)
	g.charging = false
	if time - g.last_contact > _r("recharge_time", 4):
		for s in g.soldiers:
			s.charge_ready = true
	match g.order:
		"guard":
			if not g.is_ranged():
				var foe := _nearest_group(g, _r("guard_radius", 10))
				if foe != null:
					order_attack(g, foe)
		"move", "retreat":
			# A moving group stops to fight what it bumps into, then goes on.
			if not (g.order == "move" and time - g.last_contact < 0.5):
				_advance_anchor(g, dt)
			if g.waypoints.is_empty():
				if g.order == "retreat":
					g.state = "gone"
					for s in g.soldiers:
						if s.alive:
							s.left = true
					events.append({"type": "left", "group": g})
					return
				g.order = "guard"
				if g.end_facing != Vector2.ZERO:
					g.desired_facing = g.end_facing
		"attack":
			var tg := g.target_group
			if tg == null or not tg.on_field():
				order_guard(g)
			else:
				var c := tg.centroid()
				var d := g.anchor.distance_to(c)
				var stand := float(g.unit.get("range", 2)) * 0.85 if g.is_ranged() and g.ammo_left() > 0 else 1.0
				g.charging = not g.is_ranged() and d < _r("charge_distance", 14)
				if d > stand:
					g.waypoints = terrain.route(g.anchor, c)
					_advance_anchor(g, dt)
				if d > 0.5:
					g.desired_facing = (c - g.anchor).normalized()
	if is_wavering(g) and not was_wavering:
		events.append({"type": "waver", "group": g})
	_turn(g, dt)
	_compute_slots(g)


func _advance_anchor(g: BattleGroup, dt: float) -> void:
	if g.waypoints.is_empty():
		return
	var lag := 0.0
	var n := 0
	for s in g.soldiers:
		if s.on_field() and g.slots.has(s):
			lag += s.pos.distance_to(g.slots[s])
			n += 1
	var slow := 0.5 if n > 0 and lag / n > 3.0 else 1.0
	var speed := pace(g) * _formation_speed(g) * _terrain_speed(g, g.anchor) * slow
	var to := g.waypoints[0]
	var d := g.anchor.distance_to(to)
	if d > 0.01 and g.order != "attack":
		g.desired_facing = (to - g.anchor).normalized()
	if d <= speed * dt:
		g.anchor = to
		g.waypoints.pop_front()
	else:
		g.anchor += (to - g.anchor) / d * speed * dt


func pace(g: BattleGroup) -> float:
	## Walking speed in m/s, or running speed while charging.
	var p := float(g.unit.get("speed", 3)) * _r("walk_mult", 0.6)
	return p * _r("run_mult", 1.6) if g.charging else p


func is_wavering(g: BattleGroup) -> bool:
	## Shaken but still fighting: hits harder to land, slower blows. Comes before the rout.
	return g.state == "ready" and g.morale < _r("waver_fraction", 0.35) * g.max_morale


func _terrain_speed(g: BattleGroup, p: Vector2) -> float:
	return terrain.speed_mult(p, g.forest_expert())


func _formation_speed(g: BattleGroup) -> float:
	var fs: Dictionary = rules.get("formation_speed", {})
	return float(fs.get(g.formation, 1.0))


func _turn(g: BattleGroup, dt: float) -> void:
	if g.desired_facing == Vector2.ZERO:
		return
	var a := g.facing.angle_to(g.desired_facing)
	var max_turn := deg_to_rad(_r("turn_rate", 60)) * dt
	g.facing = g.facing.rotated(clampf(a, -max_turn, max_turn)).normalized()


func _compute_slots(g: BattleGroup) -> void:
	var alive: Array[BattleSoldier] = []
	for s in g.soldiers:
		if s.on_field():
			alive.append(s)
	var offs := g.formation_offsets(alive.size(), _r("spacing", 1.4), int(_r("line_width", 8)), int(_r("column_width", 2)))
	var right := Vector2(-g.facing.y, g.facing.x)
	g.slots.clear()
	for i in alive.size():
		var p := g.anchor + right * offs[i].x - g.facing * offs[i].y
		if not terrain.walkable(p):
			p = g.anchor
		g.slots[alive[i]] = terrain.clamp_to_map(p, 0.5)


func _start_rout(g: BattleGroup) -> void:
	g.state = "routing"
	g.order = "rout"
	g.morale = 0.0
	g.waypoints.clear()
	g.target_group = null
	events.append({"type": "rout", "group": g})


func _rally(g: BattleGroup) -> void:
	g.state = "ready"
	g.order = "guard"
	g.anchor = g.centroid()
	g.facing = -edge_dir(g.team)
	g.desired_facing = g.facing
	events.append({"type": "rally", "group": g})


# --- Soldiers -----------------------------------------------------------------

func _update_soldier(s: BattleSoldier, g: BattleGroup, dt: float) -> void:
	if not s.on_field():
		return
	s.cooldown -= dt
	s.swing += dt
	var speed := pace(g)
	if g.state == "routing":
		var exit := Vector2(s.pos.x, edge_dir(g.team).y * terrain.half())
		_move_soldier(s, terrain.route(s.pos, exit)[0], speed * _r("rout_speed", 1.25), dt)
		if absf(s.pos.y) >= terrain.half() - 0.6 and signf(s.pos.y) == edge_dir(g.team).y:
			s.left = true
		return
	var slot: Vector2 = g.slots.get(s, g.anchor)
	var follow := speed * _formation_speed(g) * _r("catch_up", 1.3)
	if s.fallback > 0.0:
		s.fallback -= dt
		_move_soldier(s, s.fallback_to, speed * _r("run_mult", 1.6), dt)
		return
	if g.order == "retreat":
		_move_soldier(s, slot, follow, dt)
		return
	var threat := _nearest_enemy(s, _r("melee_threat", 3.5))
	if g.order == "move":
		# Walk on to the point; fight only enemies that are already at arm's length.
		if threat == null or s.pos.distance_to(threat.pos) > _reach(g) + 1.0:
			_move_soldier(s, slot, follow, dt)
			return
	if g.is_ranged() and s.ammo > 0 and threat == null and g.order != "move":
		var target := _shoot_target(s, g)
		if target != null:
			s.facing = (target.pos - s.pos).normalized()
			if s.cooldown <= 0.0:
				_shoot(s, g, target)
		_move_soldier(s, slot, follow, dt)
		return
	var enemy := threat
	if enemy == null:
		var radius := _r("engage_radius", 8) if g.order == "attack" else _r("hold_leash", 3) + float(g.unit.get("range", 2)) + 1.0
		enemy = _nearest_enemy(s, radius)
	if enemy != null and g.order == "hold" and enemy.pos.distance_to(slot) > _r("hold_leash", 3) + _reach(g) + 0.5:
		enemy = null
	if enemy == null:
		_move_soldier(s, slot, follow, dt)
		return
	var d := s.pos.distance_to(enemy.pos)
	s.facing = (enemy.pos - s.pos).normalized()
	if d <= _reach(g) + 0.4:
		g.last_contact = time
		if s.cooldown <= 0.0:
			var dmg := float(g.unit.get("damage", 10)) * rng.randf_range(0.85, 1.15)
			if g.is_ranged():
				dmg *= _r("ranged_melee_damage", 0.5)
			s.cooldown = float(g.unit.get("attack_time", 1.2))
			if is_wavering(g):
				dmg *= _r("waver_damage", 0.7)
				s.cooldown *= _r("waver_attack_time", 1.3)
			s.swing = 0.0
			if g.charging and s.charge_ready and g.unit.has("charge"):
				dmg = _charge_blow(s, g, enemy, dmg)
			if dmg > 0.0:
				_apply_damage(s.pos, g, enemy, dmg)
	else:
		_move_soldier(s, enemy.pos - s.facing * _reach(g) * 0.8, speed, dt)


func is_braced(target: BattleGroup, from: Vector2) -> bool:
	## A standing infantry formation, hit from the front, meets a charge with its weapons ready.
	return target.can_fight() and target.order in ["hold", "guard"] and target.waypoints.is_empty() \
		and not target.is_ranged() and side_of_attack(target, from) == 0


func _charge_blow(s: BattleSoldier, g: BattleGroup, enemy: BattleSoldier, dmg: float) -> float:
	## First blow of a charge: harder hit and a morale shock, then fall back a little.
	## Into a braced line: no bonus, and the charger takes a counter blow.
	var charge: Dictionary = g.unit["charge"]
	s.charge_ready = false
	s.fallback = _r("fallback_time", 0.7)
	s.fallback_to = s.pos - s.facing * float(charge.get("fallback", 2.5))
	var tg := enemy.group
	if is_braced(tg, s.pos):
		var counter := float(tg.unit.get("damage", 10)) * _r("brace_counter", 1.0)
		if tg.stance == "defensive":
			counter *= _r("defensive_brace", 1.5)
		_apply_damage(enemy.pos, tg, s, counter)
		events.append({"type": "braced", "group": tg, "charger": g})
		return dmg
	tg.morale -= _r("charge_morale", 3)
	events.append({"type": "charge", "group": g, "target": tg})
	return dmg * float(charge.get("damage_mult", 2.0))


func _nearest_group(g: BattleGroup, radius: float) -> BattleGroup:
	var best: BattleGroup = null
	var best_d := radius
	for e in groups:
		if e.team == g.team or not e.can_fight():
			continue
		var d := g.anchor.distance_to(e.centroid())
		if d < best_d:
			best_d = d
			best = e
	return best


func _reach(g: BattleGroup) -> float:
	return _r("ranged_melee_reach", 1.2) if g.is_ranged() else float(g.unit.get("range", 1.8))


func _move_soldier(s: BattleSoldier, to: Vector2, speed: float, dt: float) -> void:
	var goal := terrain.route(s.pos, to)[0]
	var d := goal - s.pos
	var dist := d.length()
	if dist < 0.05:
		return
	var step := minf(dist, speed * _terrain_speed(s.group, s.pos) * dt)
	var dir := d / dist
	var np := s.pos + dir * step
	if terrain.walkable(np) or not terrain.walkable(s.pos):
		s.pos = np
	elif terrain.walkable(Vector2(np.x, s.pos.y)):
		s.pos = Vector2(np.x, s.pos.y)
	elif terrain.walkable(Vector2(s.pos.x, np.y)):
		s.pos = Vector2(s.pos.x, np.y)
	if dist > 0.3:
		s.facing = dir


func _nearest_enemy(s: BattleSoldier, radius: float) -> BattleSoldier:
	var best: BattleSoldier = null
	var best_d := radius
	for g in groups:
		if g.team == s.group.team or not g.on_field():
			continue
		if g.anchor.distance_to(s.pos) > radius + 20.0:
			continue
		for e in g.soldiers:
			if e.on_field():
				var d := e.pos.distance_to(s.pos)
				if d < best_d:
					best_d = d
					best = e
	return best


func _shoot_target(s: BattleSoldier, g: BattleGroup) -> BattleSoldier:
	var rng_m := float(g.unit.get("range", 20))
	var best: BattleSoldier = null
	var best_d := INF
	for eg in groups:
		if eg.team == g.team or not eg.on_field():
			continue
		var bias := -1000.0 if eg == g.target_group else 0.0
		for e in eg.soldiers:
			if not e.on_field():
				continue
			var d := e.pos.distance_to(s.pos)
			if d <= rng_m and d + bias < best_d:
				best_d = d + bias
				best = e
	return best


func _shoot(s: BattleSoldier, g: BattleGroup, target: BattleSoldier) -> void:
	s.ammo -= 1
	s.cooldown = float(g.unit.get("attack_time", 2))
	if is_wavering(g):
		s.cooldown *= _r("waver_attack_time", 1.3)
	s.swing = 0.0
	var chance := _r("hit_chance", 0.65)
	if g.forest_expert() and terrain.in_forest(s.pos):
		chance += _r("forest_expert_hit", 0.15)
	if terrain.in_forest(target.pos):
		chance *= _r("forest_cover", 0.5)
	if terrain.height(s.pos) - terrain.height(target.pos) > _r("height_bonus_m", 1.5):
		chance += _r("height_hit", 0.15)
	var hit := rng.randf() < chance
	var dist := s.pos.distance_to(target.pos)
	var flight := dist / _r("projectile_speed", 28)
	var land := target.pos
	if not hit:
		land += Vector2(rng.randf_range(-2, 2), rng.randf_range(-2, 2))
	_pending_hits.append({"time": time + flight, "target": target, "group": g, "from": s.pos,
		"hit": hit, "damage": float(g.unit.get("damage", 8)) * rng.randf_range(0.85, 1.15)})
	events.append({"type": "shot", "unit": String(g.unit.get("id", "")),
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


func side_of_attack(target_group: BattleGroup, from: Vector2) -> int:
	## 0 front, 1 flank, 2 rear, seen from the target group's facing.
	if target_group.state == "routing":
		return 2
	var dir := from - target_group.anchor
	if dir.length() < 0.01:
		return 0
	var angle := absf(rad_to_deg(target_group.facing.angle_to(dir)))
	if angle < _r("flank_angle", 60):
		return 0
	if angle < _r("rear_angle", 135):
		return 1
	return 2


func _apply_damage(from: Vector2, attacker: BattleGroup, t: BattleSoldier, base: float, missile := false) -> void:
	var tg := t.group
	var side := side_of_attack(tg, from)
	var mult: float = [1.0, _r("flank_damage", 1.25), _r("rear_damage", 1.5)][side]
	var defensive := tg.stance == "defensive" and tg.can_fight()
	if defensive:
		mult *= _r("defensive_missile", 0.7) if missile else _r("defensive_melee", 0.85)
	if terrain.height(from) - terrain.height(t.pos) > _r("height_bonus_m", 1.5):
		mult *= _r("height_damage", 1.2)
	var dmg := maxf(1.0, base - float(tg.unit.get("armor", 0))) * mult
	t.hp -= dmg
	if tg.state == "ready":
		var mm: float = [1.0, _r("flank_morale", 2.5), _r("rear_morale", 4.0)][side]
		tg.morale -= _r("morale_per_hit", 0.6) * mm * (_r("defensive_morale", 0.75) if defensive else 1.0)
	tg.last_hit = time
	if t.hp > 0.0:
		var push := t.pos - from
		if push.length() > 0.01:
			var np := t.pos + push.normalized() * _r("knockback", 0.25)
			if terrain.walkable(np):
				t.pos = np
		events.append({"type": "hit", "soldier": t, "side": side})
	if t.hp <= 0.0:
		t.alive = false
		t.hp = 0.0
		losses[tg.team] += 1
		attacker.kills += 1
		if tg.state == "ready":
			tg.morale -= _r("morale_per_death", 8)
		events.append({"type": "death", "group": tg, "soldier": t, "side": side})


func _separate() -> void:
	var all: Array[BattleSoldier] = []
	for g in groups:
		if g.on_field():
			for s in g.soldiers:
				if s.on_field():
					all.append(s)
	var min_d := 0.8
	for i in all.size():
		var a := all[i]
		for j in range(i + 1, all.size()):
			var b := all[j]
			var d := a.pos - b.pos
			var l := d.length()
			if l >= min_d:
				continue
			if l < 0.001:
				d = Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1))
				l = maxf(d.length(), 0.001)
			var push := d / l * (min_d - l) * 0.5
			if terrain.walkable(a.pos + push):
				a.pos += push
			if terrain.walkable(b.pos - push):
				b.pos -= push
