class_name BattleAISiege
extends BattleAIAttack
## A fort with a gate (0.2.4, zé). Holding it: missile troops on the wall over the enemy, spears behind
## the gate, a sortie against a ram left alone. Taking it: the ram goes to the gate under the cover of
## the missile troops while the rest wait out of range, and storms in once the gate is down.
## See BattleAIMoves.

## Where the enemy was when the wall was last manned.
var _watched := Vector2.INF
var _sortie := false
var _stormed := false
## Since when the ram stands waiting for its cover (-1: it does not wait).
var _ram_waits := -1.0


func _holds_fort(sim: BattleSim) -> bool:
	return not sim.terrain.gates.is_empty() and sim.fort_team == team


func _think_fort(sim: BattleSim, mine: Array[BattleGroup], foes: Array[BattleGroup]) -> void:
	var inside: Array[BattleGroup] = []
	for f in foes:
		if sim.terrain.is_inside(f.anchor):
			inside.append(f)
	_mind_gate(sim, mine, foes, false)
	_man_fort(sim, mine, foes)
	var ram := _ram_at_gate(sim, foes)
	for g in mine:
		if g.is_ranged():
			_think_wall_shooter(sim, g, foes)
			continue
		if _sortie and g.ai_role == "hold" and ram != null and not sim.gate_shut(0):
			if g.order != "attack" or g.target_group != ram:
				sim.order_attack(g, ram)
			g.ai_state = "sortie"
			continue
		var near := _nearest(inside, g.anchor, false) if not inside.is_empty() else null
		if near != null and (g.ai_role == "reserve" or near.centroid().distance_to(g.ai_post) > 9.0) and sim.time - g.last_contact > 2.0:
			# They are in: whoever has nobody in front of him goes for them.
			_attack(sim, g, near)
			g.ai_state = "strike"
			continue
		if g.order == "attack" and g.target_group != null and g.target_group.on_field() and g.target_group in inside:
			continue
		_think_defender(sim, g, foes)


func _man_fort(sim: BattleSim, mine: Array[BattleGroup], foes: Array[BattleGroup]) -> void:
	## Everybody's place. Worked out again when the enemy shifts round the fort.
	var t := sim.terrain
	var mid: Vector2 = t.gates[0]["mid"]
	var out: Vector2 = t.gates[0]["out"]
	var right := out.orthogonal()
	var threat := _nearest_to(foes, mid).centroid()
	if t.is_inside(threat) or threat.distance_to(mid) > 60.0:
		threat = mid + out
	var fresh := mine.any(func(g: BattleGroup) -> bool: return g.ai_post == Vector2.INF)
	if not fresh and (_watched.distance_to(threat) < 18.0 or sim.time < _next_defence):
		return
	_watched = threat
	_next_defence = sim.time + 10.0
	_core = mid - out * 20.0
	_core_r = 30.0
	var spots: Array[Vector2] = [mid - out * 9.5, mid - out * 14.0, mid - out * 11.0 + right * 8.0, mid - out * 11.0 - right * 8.0]
	var ramp := t.wall_under(threat)
	var length := float(ramp["length"])
	var above := float(BattleWalls.on_wall(ramp, threat)[1])
	var melee := 0
	var shooters := 0
	for g in mine:
		g.ai_post_face = out
		if g.is_ranged():
			# Left and right of the wall in front of them, the gate counted as part of the ring.
			var way := (7.5 + 15.0 * (shooters / 2)) * (1.0 if shooters % 2 == 0 else -1.0)
			var s := clampf(fposmod(above + way, length + 6.0), 5.0, length - 5.0)
			var spot := t.walk_spot(BattleWalls.along_wall(ramp, s)[0])
			if g.ai_post.distance_to(spot) > 14.0:  # (no running about for a few steps)
				g.ai_post = spot
			g.ai_role = "wall"
			shooters += 1
		else:
			g.ai_post = _walkable_near(t, spots[melee] if melee < spots.size() else _core, g.anchor)
			g.ai_role = "hold" if melee < 2 else "reserve"
			g.formation = "line"
			g.files = mini(5, g.alive_count())
			melee += 1


func _think_wall_shooter(sim: BattleSim, g: BattleGroup, foes: Array[BattleGroup]) -> void:
	if g.anchor.distance_to(g.ai_post) > 4.0 and not sim.time - g.last_contact < 2.0:
		if not g.order in ["move", "form"]:
			sim.order_move(g, g.ai_post, g.ai_post_face)
			g.ai_state = "to_wall"
		return
	if g.order in ["move", "form"]:
		return
	if g.order != "hold":
		sim.order_hold(g)
	g.ai_state = "shoot"
	var target := _nearest(foes, g.anchor, false)
	for id in ["volley", "rapid_fire", "aimed_shot"]:
		if sim.can_use(g, id, target) == "" and target.centroid().distance_to(g.anchor) <= float(g.unit.get("range", 20)):
			sim.use_ability(g, id, target)
			break


func _ram_at_gate(sim: BattleSim, foes: Array[BattleGroup]) -> BattleGroup:
	for f in foes:
		if sim.is_ram(f) and sim.terrain.gate_distance(0, f.centroid()) < 9.0:
			return f
	return null


func _mind_gate(sim: BattleSim, mine: Array[BattleGroup], foes: Array[BattleGroup], going_out: bool) -> void:
	## Opens the gate to let its own men in or out, and shuts it behind them.
	if sim.gate_broken(0):
		_sortie = false
		return
	var safe := float(sim.rules.get("ai_gate_safe", 24.0))
	var danger := 0
	for f in foes:
		if sim.is_ram(f):
			continue
		for s in f.soldiers:
			if s.on_field() and sim.terrain.gate_distance(0, s.pos) < safe and not sim.terrain.is_inside(s.pos):
				danger += 1
	var melee := 0
	var coming := false
	for g in mine:
		if not g.is_ranged() and g.ai_role == "hold":
			melee += g.alive_count()
		if not sim.terrain.is_inside(g.centroid()) and sim.terrain.gate_distance(0, g.centroid()) < 30.0:
			coming = true
	# A sortie when the ram has been at work for a while and few men stand by it.
	var ram := _ram_at_gate(sim, foes)
	if _sortie:
		_sortie = ram != null and danger <= melee
	elif ram != null and style != "cautious" and sim.gate_shut(0):
		var left := float(sim.terrain.gates[0]["hp"]) / float(sim.terrain.gates[0]["max_hp"])
		_sortie = left < 0.75 and melee >= 6 and danger < melee * 0.5
	var want := going_out or _sortie or (coming and danger == 0)
	if want == sim.gate_shut(0):
		sim.work_gate(team, 0)


func _covered(sim: BattleSim, men: Array[BattleGroup], foes: Array[BattleGroup]) -> bool:
	## Our missile troops are at their work, or there is nobody on the walls to keep busy. The ram does
	## not wait for ever.
	if not foes.any(func(f: BattleGroup) -> bool: return sim.terrain.on_walk(f.anchor)):
		return true
	if _ram_waits >= 0.0 and sim.time - _ram_waits > float(sim.rules.get("ai_ram_patience", 25.0)):
		return true
	for g in men:
		if g.is_ranged() and _nearest(foes, g.anchor, false).centroid().distance_to(g.anchor) > float(g.unit.get("range", 20)):
			return false
	return true


func _think_siege_attack(sim: BattleSim, mine: Array[BattleGroup], foes: Array[BattleGroup], ratio: float) -> void:
	var t := sim.terrain
	var engines: Array[BattleGroup] = []
	var men: Array[BattleGroup] = []
	for g in mine:
		if sim.is_ram(g):
			engines.append(g)
		else:
			men.append(g)
	if men.is_empty():
		for g in engines:
			if g.order != "breach":
				_attack(sim, g, _nearest(foes, g.anchor, false))
		return
	if not sim.gate_shut(0):
		if not _stormed:
			_stormed = true
			plan = "engage"
			plan_since = sim.time
		_storming = true
		_think_attack(sim, men, foes, ratio)
		_storming = false
		return
	_stormed = false
	var met: Array[BattleGroup] = []
	for f in foes:
		if t.joined(men[0].anchor, f.anchor):
			met.append(f)
	if met.is_empty():
		plan = "siege"
	var mid: Vector2 = t.gates[0]["mid"]
	var out: Vector2 = t.gates[0]["out"]
	var melee: Array[BattleGroup] = []
	for g in men:
		if not g.is_ranged():
			melee.append(g)
	# Without a ram the biggest group hacks at the gate.
	var breakers := engines
	if engines.is_empty() and not melee.is_empty() and met.is_empty():
		var pick := melee[0]
		for g in melee:
			if g.order == "breach":
				pick = g
				break
			if g.alive_count() > pick.alive_count():
				pick = g
		breakers = [pick]
		melee.erase(pick)
	for g in breakers:
		g.pace_cap = 0.0
		if engines.has(g) and g.order != "breach" and not _covered(sim, men, foes) and g.anchor.distance_to(mid) < float(sim.rules.get("ai_ram_wait", 45.0)):
			# The ram goes in under a hail of stones, not ahead of it.
			if _ram_waits < 0.0:
				_ram_waits = sim.time
			if g.order != "hold":
				sim.order_hold(g)
			g.ai_state = "wait"
			continue
		if engines.has(g) and g.order != "breach" and g.anchor.distance_to(mid) >= float(sim.rules.get("ai_ram_wait", 45.0)):
			var stop := _walkable_near(t, mid + out * (float(sim.rules.get("ai_ram_wait", 45.0)) - 3.0), g.anchor)
			if g.order != "move" or g.goal.distance_to(stop) > 2.0:
				sim.order_move(g, stop, -out)
			g.ai_state = "march"
			continue
		if g.order != "breach":
			sim.order_breach(g, 0)
		g.ai_state = "breach"
	if not met.is_empty():
		# Some of them are outside the walls: beat those first.
		_think_attack(sim, men, met, ratio)
		return
	for g in men:
		if g.is_ranged():
			_think_shooter(sim, g, foes)
	var hp := float(t.gates[0]["hp"]) / float(t.gates[0]["max_hp"])
	var wait := float(sim.rules.get("ai_siege_wait", 33.0)) * (0.6 if hp < 0.3 or style == "aggressive" else 1.0)
	var right := out.orthogonal()
	melee.sort_custom(func(a: BattleGroup, b: BattleGroup) -> bool: return a.anchor.dot(right) < b.anchor.dot(right))
	for i in melee.size():
		var g := melee[i]
		g.pace_cap = 0.0
		var spot := _walkable_near(t, mid + out * wait + right * (i - (melee.size() - 1) * 0.5) * 11.0, g.anchor)
		if g.anchor.distance_to(spot) > 3.0:
			if g.order != "move" or g.goal.distance_to(spot) > 2.0:
				sim.order_move(g, spot, -out)
		elif g.order != "hold":
			sim.order_hold(g)
			g.desired_facing = -out
		g.ai_state = "wait"
