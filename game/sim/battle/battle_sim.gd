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
## "deploy" before the player presses Start battle (troops form up on their own side), then "battle".
var phase := "battle"
## Player troops stay south of this z while deploying.
var deploy_line := 0.0
## Maps without a river: the AI treats ground north of this z as its own side.
var midline := 0.0
## Troops may be placed on high ground they can't walk to (a valley rim) while deploying; false on
## maps where that ground is out of reach for everyone (Vale Defense, 0.1.24).
var rim_deploy := true
## Things that happened, for the scene to show (shots, deaths, routs). The scene clears it.
var events: Array[Dictionary] = []
## Soldiers killed per team, for the result screen.
var losses := [0, 0]
var _pending_hits: Array[Dictionary] = []
## Ability id -> record (data/common/abilities.json).
var abilities: Dictionary = {}
## Spatial grid of soldiers on the field, rebuilt every step: cell -> Array[BattleSoldier].
var _grid: Dictionary = {}
var _cell := 4.0
## Melee attackers on each enemy soldier this step (instance id -> count): limits how many can gang up.
var _engaged: Dictionary = {}
## Last step's count, read while groups are updated (how many foes are striking each man).
var _engaged_last: Dictionary = {}
var _crowd_r2 := 1.21
## How hard each side hits, 1 = as the data says. Difficulty (0.1.26, zé: the AI's troops a little
## weaker than yours): the enemy's blows and shots are scaled by battle_rules ai_strength_<level>.
var team_strength: Array[float] = [1.0, 1.0]
var _steps := 0
## The rules asked for thousands of times a step, read once at the start of each (see _read_rules).
var _v_accel := 7.0
var _v_anti_cavalry_damage := 1.5
var _v_arrive_rate := 2.5
var _v_arrive_snap := 0.1
var _v_body_gap := 0.95
var _v_brawl := 0.0
var _v_brawl_circle := 1.3
var _v_brawl_leash := 10.0
var _v_brawl_memory := 4.0
var _v_brawl_radius := 8.0
var _v_catch_up := 1.3
var _v_crowd_attack_time := 1.3
var _v_crowd_limit := 4.0
var _v_defend_front_attackers := 1.0
var _v_engage_radius := 8.0
var _v_fight_leash := 3.0
var _v_flank_angle := 60.0
var _v_flank_memory := 3.0
var _v_flow_align_radius := 2.2
var _v_flow_pressure := 3.0
var _v_flow_radius := 1.25
var _v_flow_viscosity := 0.35
var _v_friend_hard_gap := 0.7
var _v_friend_push := 0.3
var _v_hold_leash := 3.0
var _v_melee_attackers := 2.0
var _v_melee_threat := 3.5
var _v_planted_damage := 1.25
var _v_planted_push := 0.04
var _v_ranged_melee_damage := 0.5
var _v_ranged_melee_reach := 1.2
var _v_rear_angle := 135.0
var _v_repath_time := 0.4
var _v_ring_engage := 2.5
var _v_rout_speed := 1.25
var _v_run_mult := 1.6
var _v_spacing := 1.4
var _v_stuck_time := 1.5
var _v_unstick_time := 0.6
var _v_wading_damage := 0.75
var _v_wrap_leash := 2.0
var _v_wrap_radius := 9.0


static func load_rules() -> Dictionary:
	var r := GameData.read_json(GameData.DATA_DIR + "/common/battle_rules.json")
	if GameData.use_user_stats:
		r.merge(GameData.user_stats().get("rules", {}), true)
	return r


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
			var at := Vector2(g["x"], g["z"])
			at = sim.terrain.out_of_deep(sim.terrain.clamp_to_map(at, 4.0), at)
			var grp := sim.add_group(team, unit, at, int(g.get("size", size)))
			grp.hold_until = float(g.get("hold_until", 0))
			grp.formation = String(g.get("formation", "line"))
			grp.era = String(g.get("era", ""))
			sim.set_rank(grp, String(g.get("rank", "recruit")))
			# Scenarios lay the groups out in real formations: front width and facing (0.1.18).
			if g.has("files") or g.has("face"):
				grp.files = int(g.get("files", 0))
				if g.has("face"):
					var face := Vector2(float(g["face"][0]), float(g["face"][1]))
					if face.length() > 0.01:
						grp.facing = face.normalized()
						grp.desired_facing = grp.facing
				sim._compute_slots(grp)
				for s in grp.soldiers:
					s.pos = sim.terrain.reachable_toward(grp.slots[s], grp.anchor)
					s.facing = grp.facing
			if String(g.get("stance", "")) == "defensive":
				sim.order_defend(grp)
	sim.ai = BattleAI.new(ENEMY)
	sim.ai.posture = String(setup.get("enemy_posture", "attack"))
	sim.ai.style = String(setup.get("ai_style", "balanced"))
	sim.midline = float(setup.get("midline", 0))
	sim.rim_deploy = bool(setup.get("rim_deploy", true))
	var level := String(setup.get("difficulty", "even"))
	sim.team_strength[ENEMY] = float(sim.rules.get("ai_strength_" + level, 1.0))
	if setup.has("deploy_line"):
		sim.phase = "deploy"
		sim.deploy_line = float(setup["deploy_line"])
	return sim


func deployment() -> Array:
	## Both armies as they stand now, in the scenario format (to save a battle set up by hand).
	var out: Array = [[], []]
	for g in groups:
		if not g.can_fight() or g.team > 1:
			continue
		var e := {"unit": String(g.unit["id"]), "size": g.alive_count(), "rank": g.rank,
			"x": snappedf(g.anchor.x, 0.1), "z": snappedf(g.anchor.y, 0.1), "formation": g.formation,
			"files": g.files, "face": [snappedf(g.facing.x, 0.01), snappedf(g.facing.y, 0.01)]}
		if g.era != "":
			e["era"] = g.era
		if g.stance == "defensive":
			e["stance"] = "defensive"
		out[g.team].append(e)
	return out


func enemy_deploy_line() -> float:
	## The enemy deploys north of this z (a gap away from the player's line).
	return deploy_line - _r("deploy_gap", 12)


func start_battle() -> void:
	## End the deployment: the clock starts and the enemy moves.
	if phase != "deploy":
		return
	phase = "battle"
	time = 0.0
	for g in groups:
		g.ready_at.clear()
	events.append({"type": "start"})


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
		s.side = 1 if i % 2 == 0 else -1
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
	if phase == "deploy" and g.team == PLAYER:
		to.y = maxf(to.y, deploy_line)
	elif phase == "deploy":
		to.y = minf(to.y, enemy_deploy_line())
	g.order = "move"
	g.stance = "normal"
	g.form_up = false
	g.target_group = null
	g.end_facing = face.normalized()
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
	if g.is_ranged():
		order_attack(g, target)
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


func nearest_foe(g: BattleGroup) -> BattleGroup:
	return _nearest_group(g, INF)


func order_attack(g: BattleGroup, target: BattleGroup) -> void:
	if phase == "deploy" or not g.can_fight() or target == null or target.team == g.team or not target.on_field():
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


func join_groups(gs: Array[BattleGroup]) -> Array[BattleGroup]:
	## J (zé, 0.1.28): the chosen groups become one group per troop, in line where they stand (one
	## group has one kind of soldier: its weapons, abilities and morale). Several kinds stand together,
	## melee in front and missile troops behind.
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
	c /= maxf(1.0, out.size())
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
			order_move(g, at, look)
			if g.order == "move":
				_start_forming(g)
			x += w
		if not row.is_empty():
			back += depth + 3.0
	return out


func _join_spot(g: BattleGroup) -> Vector2:
	var c := g.centroid()
	return c if terrain.walkable(c) else terrain.out_of_deep(c, g.anchor)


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
		if g.can_fight() and g.order in ["advance", "move", "form", "attack", "flank", "encircle"]:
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


# --- Simulation ---------------------------------------------------------------

func _read_rules() -> void:
	_v_accel = float(rules.get("accel", 7.0))
	_v_anti_cavalry_damage = float(rules.get("anti_cavalry_damage", 1.5))
	_v_arrive_rate = float(rules.get("arrive_rate", 2.5))
	_v_arrive_snap = float(rules.get("arrive_snap", 0.1))
	_v_body_gap = float(rules.get("body_gap", 0.95))
	_v_brawl = float(rules.get("brawl", 0.0))
	_v_brawl_circle = float(rules.get("brawl_circle", 1.3))
	_v_brawl_leash = float(rules.get("brawl_leash", 10.0))
	_v_brawl_memory = float(rules.get("brawl_memory", 4.0))
	_v_brawl_radius = float(rules.get("brawl_radius", 8.0))
	_v_catch_up = float(rules.get("catch_up", 1.3))
	_v_crowd_attack_time = float(rules.get("crowd_attack_time", 1.3))
	_v_crowd_limit = float(rules.get("crowd_limit", 4.0))
	_v_defend_front_attackers = float(rules.get("defend_front_attackers", 1.0))
	_v_engage_radius = float(rules.get("engage_radius", 8.0))
	_v_fight_leash = float(rules.get("fight_leash", 3.0))
	_v_flank_angle = float(rules.get("flank_angle", 60.0))
	_v_flank_memory = float(rules.get("flank_memory", 3.0))
	_v_flow_align_radius = float(rules.get("flow_align_radius", 2.2))
	_v_flow_pressure = float(rules.get("flow_pressure", 3.0))
	_v_flow_radius = float(rules.get("flow_radius", 1.25))
	_v_flow_viscosity = float(rules.get("flow_viscosity", 0.35))
	_v_friend_hard_gap = float(rules.get("friend_hard_gap", 0.7))
	_v_friend_push = float(rules.get("friend_push", 0.3))
	_v_hold_leash = float(rules.get("hold_leash", 3.0))
	_v_melee_attackers = float(rules.get("melee_attackers", 2.0))
	_v_melee_threat = float(rules.get("melee_threat", 3.5))
	_v_planted_damage = float(rules.get("planted_damage", 1.25))
	_v_planted_push = float(rules.get("planted_push", 0.04))
	_v_ranged_melee_damage = float(rules.get("ranged_melee_damage", 0.5))
	_v_ranged_melee_reach = float(rules.get("ranged_melee_reach", 1.2))
	_v_rear_angle = float(rules.get("rear_angle", 135.0))
	_v_repath_time = float(rules.get("repath_time", 0.4))
	_v_ring_engage = float(rules.get("ring_engage", 2.5))
	_v_rout_speed = float(rules.get("rout_speed", 1.25))
	_v_run_mult = float(rules.get("run_mult", 1.6))
	_v_spacing = float(rules.get("spacing", 1.4))
	_v_stuck_time = float(rules.get("stuck_time", 1.5))
	_v_unstick_time = float(rules.get("unstick_time", 0.6))
	_v_wading_damage = float(rules.get("wading_damage", 0.75))
	_v_wrap_leash = float(rules.get("wrap_leash", 2.0))
	_v_wrap_radius = float(rules.get("wrap_radius", 9.0))


func step(dt: float) -> void:
	if result != "":
		return
	time += dt
	_read_rules()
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
	for g in groups:
		if g.state == "routing" and g.alive_count() == 0:
			g.state = "gone" if g.survivors() > 0 else "dead"
	if phase == "battle":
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
		# A side with every group broken (or gone) has lost, even if some could still rally.
		if g.can_fight():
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
		if is_final_rout(g):
			return
		# A short run out of the fight, then a countdown; a blow in the back holds the countdown.
		if time - g.last_hit < 1.0:
			g.rally_time = maxf(g.rally_time, time + 1.0)
		if time >= g.rally_time:
			g.morale = _r("rally_fraction", 0.4) * g.max_morale
			_rally(g)
		return
	if g.morale <= 0.0:
		if _r("routs", 0.0) > 0.0:
			_start_rout(g)
			return
		g.morale = 0.0
	if time - g.last_hit > 3.0:
		g.morale = minf(g.max_morale, g.morale + _r("morale_regen", 2) * dt)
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
			or g.order in ["move", "form", "attack", "flank", "advance", "retreat", "encircle"]):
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
				if g.is_ranged() and g.ammo_left() > 0 and dist <= float(g.unit.get("range", 20)) * 0.9:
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
				if not g.is_ranged() or g.ammo_left() == 0:
					# The formation stops where the two front ranks meet, instead of its middle walking
					# into the enemy's middle (zé, 2026-12-09: melee got bunched up into one heap).
					var sp := _r("spacing", 1.4)
					stand = _half_depth(g, sp) + _half_depth(tg, sp) + _reach(g) + _r("contact_gap", 0.3)
				if d > stand:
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
	g.anchored = _anchored_ends(g) if planted else 0
	g.walled = _anchored_ends(g, false) if planted else 0


func _coming_at(foe: BattleGroup, g: BattleGroup) -> bool:
	## A melee group that is attacking, charging or flanking toward us (or already fighting us).
	if foe.is_ranged() and foe.ammo_left() > 0:
		return false
	if time - g.last_contact < 1.0:
		return true
	if foe.charging or foe.order in ["attack", "flank", "advance", "encircle"]:
		var tg := foe.target_group
		return tg == g or tg == null or foe.center.distance_to(g.center) < _r("guard_radius", 10)
	return false


func is_planted(g: BattleGroup) -> bool:
	## Standing its ground: not walking, and holding, guarding, defending or in a shield wall.
	return g.state == "ready" and g.waypoints.is_empty() and not g.charging \
		and (g.order in ["hold", "guard"] or g.stance == "defensive" or g.shield_wall)


func is_flanked(g: BattleGroup) -> bool:
	## Struck in melee from the side or behind in the last few seconds.
	var recent := _v_flank_memory
	return time - float(g.hit_from[1]) < recent or time - float(g.hit_from[2]) < recent


func is_surrounded(g: BattleGroup) -> bool:
	## Struck in melee from two directions (front, side, rear) in the last few seconds.
	var recent := _v_flank_memory
	var n := 0
	for t: float in g.hit_from:
		if time - t < recent:
			n += 1
	return n >= 2


func _anchored_ends(g: BattleGroup, friends := true) -> int:
	## How many ends of the line are covered (deep water, map edge, a friendly group): nobody can go round there.
	## friends false: only ground nobody can walk counts (a narrow place).
	var right := Vector2(-g.facing.y, g.facing.x)
	var hw := _half_width(g, _r("spacing", 1.4)) + _r("anchor_gap", 2.5)
	var n := 0
	for side in [-1.0, 1.0]:
		var end: Vector2 = g.anchor + right * hw * side
		if not terrain.walkable(end):
			n += 1
			continue
		if not friends:
			continue
		for o in groups:
			if o != g and o.team == g.team and o.can_fight() and o.center.distance_to(end) < _half_width(o, 1.4) + 2.0:
				n += 1
				break
	return n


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


func _half_width(g: BattleGroup, spacing: float) -> float:
	var w := g.files_now(maxi(g.count, 1), int(_r("line_width", 8)), int(_r("column_width", 2)))
	return maxf(w - 1, 0) * spacing * 0.5


func _half_depth(g: BattleGroup, spacing: float) -> float:
	## Half the depth of the formation (ranks behind the front).
	var w := g.files_now(maxi(g.count, 1), int(_r("line_width", 8)), int(_r("column_width", 2)))
	var ranks := ceili(g.count / float(maxi(w, 1)))
	return maxf(ranks - 1, 0) * spacing * 0.5


func pace(g: BattleGroup) -> float:
	## Walking speed in m/s; running while charging; slow in a shield wall.
	var p := float(g.unit.get("speed", 3)) * _r("walk_mult", 0.6)
	if g.charging:
		p *= float(_ability("charge").get("run_mult", 2.0))
	if g.shield_wall:
		p *= float(_ability("shield_wall").get("speed", 0.35))
	if time < g.run_until:
		p *= _r("run_mult", 1.6)
	if g.order == "flank":
		p *= _r("flank_speed", 1.3)
	if g.pace_cap > 0.0 and not g.charging:
		p = minf(p, g.pace_cap)
	return p


func is_hidden(g: BattleGroup) -> bool:
	return time < g.hidden_until


# --- Ranks and abilities ----------------------------------------------------------

func set_rank(g: BattleGroup, rank: String) -> void:
	var ranks: Dictionary = rules.get("ranks", {})
	if not ranks.has(rank):
		return
	var old_bonus := float(ranks.get(g.rank, {}).get("morale", 0))
	g.rank = rank
	var bonus := float(ranks[rank].get("morale", 0))
	g.max_morale = float(g.unit.get("morale", 50)) + bonus
	g.morale = clampf(g.morale + bonus - old_bonus, 0.0, g.max_morale)


func rank_damage(g: BattleGroup) -> float:
	var ranks: Dictionary = rules.get("ranks", {})
	return float(ranks.get(g.rank, {}).get("damage", 1.0))


func _ability(id: String) -> Dictionary:
	return abilities.get(id, {})


func abilities_of(g: BattleGroup) -> Array[Dictionary]:
	## Abilities this group has at its rank, as ability records.
	var order := ["recruit", "veteran", "elite"]
	var out: Array[Dictionary] = []
	for a: Dictionary in g.unit.get("abilities", []):
		if order.find(String(a.get("rank", "recruit"))) <= order.find(g.rank) and abilities.has(a["id"]):
			var rec: Dictionary = abilities[a["id"]].duplicate()
			rec["key"] = String(a.get("key", "F"))
			out.append(rec)
	return out


func abilities_all(g: BattleGroup) -> Array[Dictionary]:
	## Every ability of the unit type, with "rank" (to show locked ones greyed out).
	var out: Array[Dictionary] = []
	for a: Dictionary in g.unit.get("abilities", []):
		if abilities.has(a["id"]):
			var rec: Dictionary = abilities[a["id"]].duplicate()
			rec["key"] = String(a.get("key", "F"))
			rec["rank"] = String(a.get("rank", "recruit"))
			out.append(rec)
	return out


func cooldown_left(g: BattleGroup, id: String) -> float:
	return maxf(0.0, float(g.ready_at.get(id, 0.0)) - time)


func can_use(g: BattleGroup, id: String, target: BattleGroup = null) -> String:
	## "" if the ability can be used now, otherwise a short reason for the player.
	var a := _ability(id)
	var has := false
	for x in abilities_of(g):
		if x["id"] == id:
			has = true
	if a.is_empty() or not has:
		return "Not available"
	if not g.can_fight():
		return "Cannot act"
	if phase == "deploy":
		return "Start the battle first"
	if a.get("forest_only", false) and not terrain.in_forest(g.centroid()):
		return "Only in a forest"
	if cooldown_left(g, id) > 0.0:
		return "Ready in %d s" % ceili(cooldown_left(g, id))
	if a.get("targeted", false):
		if target == null or target.team == g.team or not target.on_field():
			return "Pick an enemy"
		var reach := float(a.get("range", g.unit.get("range", 20)))
		if g.centroid().distance_to(target.centroid()) > reach:
			return "Too far (%d m)" % int(reach)
	if id == "volley" and g.ammo_left() == 0:
		return "No ammo"
	return ""


func use_ability(g: BattleGroup, id: String, target: BattleGroup = null) -> bool:
	if can_use(g, id, target) != "":
		return false
	var a := _ability(id)
	if id != "shield_wall":  # its rest starts when the wall comes down
		g.ready_at[id] = time + float(a.get("cooldown", 10))
	match id:
		"charge":
			order_attack(g, target)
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
				if s.on_field() and s.ammo > 0:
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
		"fury":
			g.fury_until = time + float(a.get("duration", 8))
	events.append({"type": "ability", "group": g, "id": id})
	return true


func _lower_wall(g: BattleGroup) -> void:
	g.shield_wall = false
	g.ready_at["shield_wall"] = time + float(_ability("shield_wall").get("cooldown", 4))


func _charge_left(g: BattleGroup) -> bool:
	for s in g.soldiers:
		if s.on_field() and s.charge_ready:
			return true
	return false


func fight_mult(g: BattleGroup) -> float:
	## zé (2026-12-08): no breaking and running; a group fights to the last man or until ordered off,
	## but low morale, a flank or rear attack, being surrounded or badly outnumbered make it fight worse.
	# Morale only bites in its lower half: a steady group fights at full strength.
	var f := lerpf(_r("fight_low_morale", 0.7), 1.0, clampf(2.0 * g.morale / maxf(1.0, g.max_morale), 0.0, 1.0))
	if is_surrounded(g):
		f *= _r("surrounded_fight", 0.7)
	elif is_flanked(g):
		f *= _r("flanked_fight", 0.88)
	var ratio := outnumbered(g)
	g.outnum = ratio
	var crush := smoothstep(_r("outnumber_from", 1.8), _r("outnumber_to", 4.0), ratio)
	if is_planted(g):
		# A line standing its ground (holding, defending, shield wall) shrugs off numbers better.
		crush *= _r("planted_outnumber", 0.5)
	f *= lerpf(1.0, _r("outnumber_fight", 0.65), crush)
	return clampf(f, _r("fight_min", 0.3), 1.0)


func outnumbered(g: BattleGroup) -> float:
	## Enemy men striking the group per man of ours (last step). Men queueing behind a narrow
	## front, or kept off by a defended line, don't count: they can't strike.
	var striking := 0
	var mine := 0
	for s in g.soldiers:
		if s.on_field():
			mine += 1
			striking += int(_engaged_last.get(s.get_instance_id(), 0))
	return float(striking) / maxf(1.0, mine)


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
	var depth := _half_depth(g, _r("spacing", 1.4)) * 2.0
	var p := g.anchor - g.facing * depth
	return p if terrain.walkable(p) else g.anchor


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
	var front := c + face * _half_depth(g, _r("spacing", 1.4))
	front = terrain.out_of_deep(terrain.clamp_to_map(front, 1.0), c)
	if not terrain.walkable(front):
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
		if not a.can_fight() or not a.waypoints.is_empty() or a.charging or a.order in ["attack", "flank", "advance", "retreat", "encircle"]:
			continue
		for j in range(i + 1, groups.size()):
			var b := groups[j]
			if b.team != a.team or not b.can_fight() or not b.waypoints.is_empty() or b.charging \
					or b.order in ["attack", "flank", "advance", "retreat", "encircle"]:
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
		spacing *= float(_ability("charge").get("spacing", 0.8))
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
	for i in alive.size():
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


func is_final_rout(g: BattleGroup) -> bool:
	## The last allowed break: this time the group runs off the field for good.
	return g.routs >= int(_r("max_routs", 3))


func _start_rout(g: BattleGroup) -> void:
	g.routs += 1
	var edge := edge_dir(g.team)
	var c := g.centroid()
	# Run a little way from the nearest enemy, leaning towards our own side.
	var away := edge
	var foe := _nearest_group(g, 60.0)
	if foe != null and foe.center.distance_to(c) > 0.1:
		away = ((c - foe.center).normalized() + edge * 0.6).normalized()
	var rp := c + away * _r("rout_distance", 16)
	g.rally_point = terrain.out_of_deep(terrain.clamp_to_map(rp, 4.0), c)
	g.rally_time = time + _r("rally_countdown", 8)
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
	var speed := g.now_pace
	if g.state == "routing":
		if not is_final_rout(g):
			if s.pos.distance_to(g.rally_point) > 2.5:
				_move_soldier(s, terrain.route(s.pos, g.rally_point)[0], speed * _v_rout_speed, dt)
			return
		var exit := Vector2(s.pos.x, edge_dir(g.team).y * terrain.half())
		_move_soldier(s, terrain.route(s.pos, exit)[0], speed * _v_rout_speed, dt)
		if absf(s.pos.y) >= terrain.half() - 0.6 and signf(s.pos.y) == edge_dir(g.team).y:
			s.left = true
		return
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
	if g.is_ranged() and s.ammo > 0 and threat == null and not g.order in ["move", "form", "flank"]:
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
	if kept == null and _engaged.get(enemy.get_instance_id(), 0) >= _attack_cap(enemy, s.pos):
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
			var eid := enemy.get_instance_id()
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
			if not fighting or not s.on_field() or s.fallback > 0.0 or (g.is_ranged() and s.ammo > 0):
				s.foe_ref = null
				continue
			var f := s.foe()
			if f == null or not f.on_field() or s.pos.distance_to(f.pos) > arm:
				s.foe_ref = null
				continue
			var fid := f.get_instance_id()
			if int(_engaged.get(fid, 0)) >= _attack_cap(f, s.pos):
				s.foe_ref = null
				continue
			_engaged[fid] = int(_engaged.get(fid, 0)) + 1
			s.claimed = true


func is_brawling(g: BattleGroup) -> bool:
	## A melee group that met the enemy in the last brawl_memory s fights loose, man against man
	## (zé 0.1.26, Bad North). Shield Wall, Hold and missile troops keep their places.
	return _v_brawl > 0.5 and not g.is_ranged() and not g.shield_wall and g.stance != "defensive" \
		and g.order in ["guard", "attack", "advance", "encircle"] \
		and g.last_contact >= 0.0 and time - g.last_contact < _v_brawl_memory


func is_braced(target: BattleGroup, from: Vector2) -> bool:
	## A standing infantry formation, hit from the front, meets a charge with its weapons ready.
	return target.can_fight() and target.order in ["hold", "guard"] and target.waypoints.is_empty() \
		and not target.is_ranged() and side_of_attack(target, from) == 0


func _charge_blow(s: BattleSoldier, g: BattleGroup, enemy: BattleSoldier, dmg: float) -> float:
	## First blow of a charge: harder hit and a morale shock, then fall back a little.
	## Into a braced line: no bonus, and the charger takes a counter blow.
	var charge := _ability("charge")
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


func _nearest_group(g: BattleGroup, radius: float) -> BattleGroup:
	var best: BattleGroup = null
	var best_d := radius
	for e in groups:
		if e.team == g.team or not e.can_fight() or is_hidden(e):
			continue
		var d := g.anchor.distance_to(e.centroid())
		if d < best_d:
			best_d = d
			best = e
	return best


func _foe_within(g: BattleGroup, d: float) -> BattleGroup:
	## The enemy group of the nearest enemy man within d m of any of our men, or null.
	var best: BattleSoldier = null
	var best_d := INF
	for s in g.soldiers:
		if not s.on_field():
			continue
		var e := _nearest_enemy(s, d)
		if e != null and not is_hidden(e.group):
			var dd := e.pos.distance_squared_to(s.pos)
			if dd < best_d:
				best_d = dd
				best = e
	return best.group if best != null else null


func _reach(g: BattleGroup) -> float:
	return _v_ranged_melee_reach if g.is_ranged() else float(g.unit.get("range", 1.8))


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
	var near := _cells_round(s.pos)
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
	for cell: Array in near:
		for o: BattleSoldier in cell:
			if o == s or o.team != s.team or not o.on_field():
				continue
			var to_me := s.pos - o.pos
			var l2 := to_me.length_squared()
			if l2 >= align_r2 and l2 >= rad * rad:
				continue
			if l2 < rad * rad and l2 > 0.000001:
				var l := sqrt(l2)
				var k := 1.0 - l / rad
				push += to_me / l * k * k
			if o.gid == s.gid and l2 < align_r2 and o.vel_step >= _steps - 1:
				mean += o.vel
				n += 1
	var out := push * _v_flow_pressure
	if n > 0:
		out += (mean / n - s.vel) * _v_flow_viscosity
	return out


func _build_grid() -> void:
	_grid.clear()
	for g in groups:
		if not g.on_field():
			continue
		g.center = g.centroid()
		g.count = g.alive_count()
		for x in g.soldiers:
			x.crowd = 0
			if x.on_field():
				var key := _cell_of(x.pos)
				if not _grid.has(key):
					_grid[key] = []
				_grid[key].append(x)


func _cell_of(p: Vector2) -> Vector2i:
	return Vector2i(floori(p.x / _cell), floori(p.y / _cell))


func _cells_round(p: Vector2) -> Array:
	## The men in the grid cell of a point and the eight round it, cell by cell.
	var out: Array = []
	var c := _cell_of(p)
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			var cell: Variant = _grid.get(c + Vector2i(dx, dz))
			if cell != null:
				out.append(cell)
	return out


func _near(p: Vector2, radius: float) -> Array:
	## Soldiers in the grid cells that touch a circle (may include some a bit farther).
	var out: Array = []
	var c := _cell_of(p)
	var r := ceili(radius / _cell)
	for dz in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var cell: Variant = _grid.get(c + Vector2i(dx, dz))
			if cell != null:
				out.append_array(cell)
	return out


func _sidestep(s: BattleSoldier, dir: Vector2, near: Array) -> Vector2:
	## Walk round a friend of another group standing in the way, instead of pushing into him.
	for cell: Array in near:
		for o: BattleSoldier in cell:
			if o.gid == s.gid or o.team != s.team or not o.on_field():
				continue
			var to_o := o.pos - s.pos
			var l2 := to_o.length_squared()
			if l2 < 1.44 and l2 > 0.0001 and to_o.dot(dir) > 0.6 * sqrt(l2):
				var side := Vector2(-dir.y, dir.x)
				if side.dot(to_o) > 0.0:
					side = -side
				return (dir + side * 0.9).normalized()
	return dir


func _nearest_enemy(s: BattleSoldier, radius: float) -> BattleSoldier:
	var best: BattleSoldier = null
	var best_d := radius * radius
	var c := _cell_of(s.pos)
	var r := ceili(radius / _cell)
	for dz in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var cell: Variant = _grid.get(c + Vector2i(dx, dz))
			if cell == null:
				continue
			for e: BattleSoldier in cell:
				if e.team != s.team and e.on_field():
					var d := e.pos.distance_squared_to(s.pos)
					if d < best_d:
						best_d = d
						best = e
	return best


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
	for e: BattleSoldier in _near(s.pos, radius):
		if e.team == s.team or not e.on_field():
			continue
		var d := e.pos.distance_squared_to(s.pos)
		if d < best_d and _engaged.get(e.get_instance_id(), 0) < _attack_cap(e, s.pos):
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
		if eg.anchor.distance_to(s.pos) > rng_m + 12.0 or is_hidden(eg):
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


func _shoot(s: BattleSoldier, g: BattleGroup, target: BattleSoldier, bonus := 0.0) -> void:
	if not bool(rules.get("infinite_ammo", false)):  # zé 0.1.23: missile troops never run out
		s.ammo -= 1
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


func side_of_attack(target_group: BattleGroup, from: Vector2, at := Vector2.INF) -> int:
	## 0 front, 1 flank, 2 rear, seen from the target group's facing. With "at" (the man struck), the
	## angle is taken from him: a blow straight at the end man of a wide line is a frontal one,
	## not a flank attack as it was when measured from the middle of the line.
	if target_group.state == "routing":
		return 2
	var dir := from - (target_group.anchor if at == Vector2.INF else at)
	if dir.length() < 0.01:
		return 0
	var angle := absf(rad_to_deg(target_group.facing.angle_to(dir)))
	if angle < _v_flank_angle:
		return 0
	if angle < _v_rear_angle:
		return 1
	return 2


func _apply_damage(from: Vector2, attacker: BattleGroup, t: BattleSoldier, base: float, missile := false) -> void:
	var tg := t.group
	var side := side_of_attack(tg, from, t.pos)
	var mult: float = [1.0, _r("flank_damage", 1.25), _r("rear_damage", 1.5)][side]
	var defensive := tg.stance == "defensive" and tg.can_fight()
	if defensive:
		mult *= _r("defensive_missile", 0.7) if missile else _r("defensive_melee", 0.85)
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
		events.append({"type": "block", "soldier": t, "side": side})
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
	## Bodies keep apart (body_gap, 0.95 m). Uses the grid, so the cost grows with the crowd, not its square.
	for cell: Array in _grid.values():
		for a: BattleSoldier in cell:
			if a.on_field():
				var aid := a.get_instance_id()
				for other: Array in _cells_round(a.pos):
					_push_apart(a, aid, other, _v_body_gap)


func _push_apart(a: BattleSoldier, aid: int, others: Array, min_d: float) -> void:
	## Bodies keep apart; a soldier standing his ground gives way much less than an enemy walking into him.
	for b: BattleSoldier in others:
		if b.get_instance_id() <= aid or not b.on_field():
			continue
		var d := a.pos - b.pos
		var l2 := d.length_squared()
		if l2 < _crowd_r2 and a.team == b.team:
			a.crowd += 1
			b.crowd += 1
		if l2 >= min_d * min_d:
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
