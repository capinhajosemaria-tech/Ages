class_name BattleState
extends RefCounted
## The battle as it stands: rules, groups, who is where, and the questions the other parts ask about it
## (who is near, flanked, surrounded, how fast, what may be used). Changes nothing by itself.
## The battle is built in layers, each knowing only those under it: BattleState, BattleSiege (gates and
## walls), BattleFormation (places in the ranks), BattleCombat (soldiers: moving, striking, shooting), BattleOrders (what a
## player or the AI can ask for) and BattleSim (setting up and stepping), which is the one to use.

const PLAYER := 0
const ENEMY := 1
## More than two men can move toward each other within one step (m): what was read at its start and
## leaves this much room still holds at its end.
const STEP_SLACK := 3.0

var rules: Dictionary = {}
var terrain: BattleTerrain
## The map has walls men stand on: who can reach whom must be asked there.
var walled := false
var groups: Array[BattleGroup] = []
var team_names: Array[String] = ["Player", "Enemy"]
var ai: BattleAI
## Men who come to the field while the battle is on; null in battles where everyone is there from the start.
var waves: BattleWaves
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
## Things that happened, for the scene to show (shots, deaths). The scene clears it.
var events: Array[Dictionary] = []
## Soldiers killed per team, for the result screen.
var losses := [0, 0]
var _pending_hits: Array[Dictionary] = []
## Ability id -> record (data/common/abilities.json).
var abilities: Dictionary = {}
## Spatial grid of soldiers on the field, rebuilt every step: cell -> Array[BattleSoldier].
var _grid: Dictionary = {}
var _cell := 4.0
## The same per side ([player's, enemy's]), and the men round a cell, gathered once a step when first
## asked for: cell -> men of a side / of both.
var _side_grid: Array[Dictionary] = [{}, {}]
var _side_round: Array[Dictionary] = [{}, {}]
var _all_round: Dictionary = {}
## Melee attackers on each enemy soldier this step (instance id -> count): limits how many can gang up.
var _engaged: Dictionary = {}
## Last step's count, read while groups are updated (how many foes are striking each man).
var _engaged_last: Dictionary = {}
var _crowd_r2 := 1.21
## How hard each side hits, 1 = as the data says. Difficulty (0.1.26, zé: the AI's troops a little
## weaker than yours): the enemy's blows and shots are scaled by battle_rules ai_strength_<level>.
## The Chieftain, if he came along, and the ability he brings to the group he stands in.
var chief: BattleSoldier
var chief_ability := ""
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


func _unit_record(data: GameData, era: String, unit_id: String) -> Dictionary:
	## The unit as it is in this age's roster; the newest version if no age is given.
	for u: Dictionary in data.rosters.get(era, []):
		if u["id"] == unit_id:
			return u
	return data.units.get(unit_id, {})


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


func nearest_foe(g: BattleGroup) -> BattleGroup:
	return _nearest_group(g, INF)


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
	_v_run_mult = float(rules.get("run_mult", 1.6))
	_v_spacing = float(rules.get("spacing", 1.4))
	_v_stuck_time = float(rules.get("stuck_time", 1.5))
	_v_unstick_time = float(rules.get("unstick_time", 0.6))
	_v_wading_damage = float(rules.get("wading_damage", 0.75))
	_v_wrap_leash = float(rules.get("wrap_leash", 2.0))
	_v_wrap_radius = float(rules.get("wrap_radius", 9.0))


func _coming_at(foe: BattleGroup, g: BattleGroup) -> bool:
	## A melee group that is attacking, charging or flanking toward us (or already fighting us).
	if foe.is_ranged():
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


func _read_ends(g: BattleGroup) -> void:
	## How many ends of the line are covered (deep water, map edge, a friendly group): nobody can go
	## round there. walled: only those against ground nobody can walk (a narrow place).
	var right := Vector2(-g.facing.y, g.facing.x)
	var hw := _half_width(g, _r("spacing", 1.4)) + _r("anchor_gap", 2.5)
	g.anchored = 0
	g.walled = 0
	for side in [-1.0, 1.0]:
		var end: Vector2 = g.anchor + right * hw * side
		if not terrain.walkable(end):
			g.anchored += 1
			g.walled += 1
			continue
		for o in groups:
			if o != g and o.team == g.team and o.can_fight() and o.center.distance_to(end) < _half_width(o, 1.4) + 2.0:
				g.anchored += 1
				break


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
		p *= float(_ability(g.charge_as).get("run_mult", 2.0))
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
	return _with_chief(g, out)


func _with_chief(g: BattleGroup, list: Array[Dictionary]) -> Array[Dictionary]:
	## Where the Chieftain stands his own ability takes the place of the group's third one, on V.
	if not chief_leads(g):
		return list
	var out: Array[Dictionary] = list.filter(func(a: Dictionary) -> bool: return a["key"] != "V")
	var rec := _ability(chief_ability).duplicate()
	rec["key"] = "V"
	rec["rank"] = "recruit"
	out.append(rec)
	return out


func chief_leads(g: BattleGroup) -> bool:
	return chief != null and chief.on_field() and chief.gid == g.id and abilities.has(chief_ability)


func abilities_all(g: BattleGroup) -> Array[Dictionary]:
	## Every ability of the unit type, with "rank" (to show locked ones greyed out).
	var out: Array[Dictionary] = []
	for a: Dictionary in g.unit.get("abilities", []):
		if abilities.has(a["id"]):
			var rec: Dictionary = abilities[a["id"]].duplicate()
			rec["key"] = String(a.get("key", "F"))
			rec["rank"] = String(a.get("rank", "recruit"))
			out.append(rec)
	return _with_chief(g, out)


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
	return ""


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
			striking += int(_engaged_last.get(s.iid, 0))
	return float(striking) / maxf(1.0, mine)


func is_wavering(g: BattleGroup) -> bool:
	## Shaken but still fighting: hits harder to land, slower blows. Comes before the rout.
	return g.state == "ready" and g.morale < _r("waver_fraction", 0.35) * g.max_morale


func _terrain_speed(g: BattleGroup, p: Vector2) -> float:
	return terrain.speed_mult(p, g.forest_expert())


func _formation_speed(g: BattleGroup) -> float:
	var fs: Dictionary = rules.get("formation_speed", {})
	return float(fs.get(g.formation, 1.0))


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


func _reach_point(g: BattleGroup) -> Vector2:
	## Where to go to get at a group: the middle of its men; by a fort, the man nearest to it, as the
	## middle of men round a corner of the wall is no place to stand.
	var c := g.centroid()
	if terrain.ramparts.is_empty():
		return c
	var best := g.anchor
	var best_d := INF
	for s in g.soldiers:
		if s.on_field() and s.pos.distance_squared_to(c) < best_d:
			best_d = s.pos.distance_squared_to(c)
			best = s.pos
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


func _build_grid() -> void:
	_grid.clear()
	_all_round.clear()
	for side in 2:
		_side_grid[side].clear()
		_side_round[side].clear()
	for g in groups:
		if not g.on_field():
			continue
		g.center = g.centroid()
		g.count = g.alive_count()
		var far := 0.0
		var side := _side_grid[g.team]
		for x in g.soldiers:
			x.crowd = 0
			if x.on_field():
				var key := _cell_of(x.pos)
				if not _grid.has(key):
					_grid[key] = []
				_grid[key].append(x)
				if not side.has(key):
					side[key] = []
				side[key].append(x)
				far = maxf(far, x.pos.distance_squared_to(g.center))
		g.spread = sqrt(far)
		g.foe_gap = INF
	for i in groups.size():
		var a := groups[i]
		if not a.on_field():
			continue
		for j in range(i + 1, groups.size()):
			var b := groups[j]
			if b.team != a.team and b.on_field():
				var gap := a.center.distance_to(b.center) - a.spread - b.spread - STEP_SLACK
				a.foe_gap = minf(a.foe_gap, gap)
				b.foe_gap = minf(b.foe_gap, gap)


func _cell_of(p: Vector2) -> Vector2i:
	return Vector2i(floori(p.x / _cell), floori(p.y / _cell))


func _friends_round(p: Vector2, team: int) -> Array:
	## The men of one side in the grid cell of a point and the eight round it. Shared: don't change it.
	return _gather(_side_round[team], _side_grid[team], _cell_of(p))


func _men_round(p: Vector2) -> Array:
	## The same with both sides.
	return _gather(_all_round, _grid, _cell_of(p))


static func _gather(known: Dictionary, grid: Dictionary, c: Vector2i) -> Array:
	var have: Variant = known.get(c)
	if have != null:
		return have
	var out: Array = []
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			var cell: Variant = grid.get(c + Vector2i(dx, dz))
			if cell != null:
				out.append_array(cell)
	known[c] = out
	return out


func _nearest_enemy(s: BattleSoldier, radius: float) -> BattleSoldier:
	if groups[s.gid].foe_gap > radius:
		return null
	var best: BattleSoldier = null
	var best_d := radius * radius
	var grid := _side_grid[1 - s.team]
	var c := _cell_of(s.pos)
	var r := ceili(radius / _cell)
	for dz in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var cell: Variant = grid.get(c + Vector2i(dx, dz))
			if cell == null:
				continue
			for e: BattleSoldier in cell:
				if e.alive and not e.left:
					var d := e.pos.distance_squared_to(s.pos)
					if d < best_d and (not walled or terrain.same_level(s.pos, e.pos)):
						best_d = d
						best = e
	return best


func side_of_attack(target_group: BattleGroup, from: Vector2, at := Vector2.INF) -> int:
	## 0 front, 1 flank, 2 rear, seen from the target group's facing. With "at" (the man struck), the
	## angle is taken from him: a blow straight at the end man of a wide line is a frontal one,
	## not a flank attack as it was when measured from the middle of the line.
	var dir := from - (target_group.anchor if at == Vector2.INF else at)
	if dir.length() < 0.01:
		return 0
	var angle := absf(rad_to_deg(target_group.facing.angle_to(dir)))
	if angle < _v_flank_angle:
		return 0
	if angle < _v_rear_angle:
		return 1
	return 2
