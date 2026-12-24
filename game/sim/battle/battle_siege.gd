class_name BattleSiege
extends BattleState
## Gates and walls in a battle (0.2.4, zé): who holds the fort, opening and shutting the gate, breaking
## it down with a battering ram (or slowly by hand), and the places of men on a wall-walk.
## See BattleState for the layers.

## The team whose fort it is: only its men open and shut the gates.
var fort_team := ENEMY
var _gate_ready := 0.0


func _set_up_gates() -> void:
	walled = not terrain.ramparts.is_empty()
	if terrain.gates.is_empty():
		return
	for g in terrain.gates:
		g["max_hp"] = float(g["hp"]) if float(g["hp"]) > 0.0 else _r("gate_hp", 1500)
		g["hp"] = g["max_hp"]
	var men := [0, 0]
	for g in groups:
		if terrain.is_inside(g.anchor):
			men[g.team] += g.alive_count()
	if men[PLAYER] != men[ENEMY]:
		fort_team = PLAYER if men[PLAYER] > men[ENEMY] else ENEMY


func gate_broken(i: int) -> bool:
	return float(terrain.gates[i]["hp"]) <= 0.0


func gate_shut(i: int) -> bool:
	return not terrain.gates[i]["open"]


func can_work_gate(team: int, i: int) -> String:
	## "" if this side can open (or shut) the gate now, otherwise why not.
	if gate_broken(i):
		return "The gate is broken"
	if team != fort_team:
		return "Only the defenders of the fort can open the gate"
	if time < _gate_ready and phase == "battle":
		return "The gate is still moving"
	var near := false
	for g in groups:
		if not g.on_field():
			continue
		for s in g.soldiers:
			if not s.on_field():
				continue
			var d := terrain.gate_distance(i, s.pos)
			if not gate_shut(i) and d < 1.4:
				return "Somebody is standing in the gateway"
			if g.team == team and d < _r("gate_reach", 16.0) and (terrain.is_inside(s.pos) or not gate_shut(i)):
				near = true
	return "" if near else "Bring a group closer to the gate first"


func work_gate(team: int, i: int) -> String:
	## Opens a shut gate, shuts an open one. Returns "" when done, otherwise why not.
	var why := can_work_gate(team, i)
	if why == "":
		_gate_ready = time + _r("gate_rest", 2.0)
		_swing_gate(i, gate_shut(i))
		events.append({"type": "gate", "gate": i, "open": not gate_shut(i)})
	return why


func _swing_gate(i: int, open: bool) -> void:
	terrain.set_gate(i, open)
	# Nobody goes on along a way worked out before.
	for g in groups:
		if not g.on_field():
			continue
		if not g.waypoints.is_empty():
			g.waypoints = terrain.route(g.anchor, g.goal if g.order == "move" else g.waypoints[-1], _r("route_clearance", 1.0))
		for s in g.soldiers:
			s.path.clear()


func is_ram(g: BattleGroup) -> bool:
	return g.unit.get("engine", "") == "ram"


func gate_in_the_way(g: BattleGroup, to: Vector2) -> int:
	## The shut gate between a group and a place, or -1.
	if terrain.joined(g.anchor, to):
		return -1
	for i in terrain.gates.size():
		if gate_shut(i):
			return i
	return -1


func breach_spot(g: BattleGroup, i: int) -> Vector2:
	## Where the front rank stands to break a gate.
	var gate := terrain.gates[i]
	var side := 1.0 if (g.anchor - (gate["mid"] as Vector2)).dot(gate["out"]) > 0.0 else -1.0
	return (gate["mid"] as Vector2) + (gate["out"] as Vector2) * side * (_r("ram_stand", 3.0) if is_ram(g) else 1.7)


func _strike_gates(dt: float) -> void:
	## The blows of the groups at a gate. A ram swings as one; other men hack at it, each for himself.
	for g in groups:
		if not g.on_field() or g.order != "breach" or g.gate < 0 or not gate_shut(g.gate):
			continue
		if is_ram(g):
			var there := g.waypoints.is_empty() and g.anchor.distance_to(breach_spot(g, g.gate)) < 1.0 and g.centroid().distance_to(g.anchor) < 4.5
			if not there or g.count < int(_r("ram_crew_min", 3)) or time - g.last_contact < 1.5:
				g.ram_swing = 0.0
				continue
			g.ram_swing += dt
			if g.ram_swing >= _r("ram_time", 3.0):
				g.ram_swing = 0.0
				_hurt_gate(g.gate, _r("ram_damage", 110) * minf(1.0, float(g.count) / maxf(1.0, minf(g.start_size, 8))) * minf(1.25, g.start_size / 8.0), g)
			continue
		for s in g.soldiers:
			if s.on_field() and s.cooldown <= 0.0 and time - g.last_contact > 1.0 and terrain.gate_distance(g.gate, s.pos) <= _r("gate_hand_reach", 3.2):
				s.cooldown = float(g.unit.get("attack_time", 1.5))
				s.swing = 0.0
				s.facing = -(terrain.gates[g.gate]["out"] as Vector2) * signf((s.pos - (terrain.gates[g.gate]["mid"] as Vector2)).dot(terrain.gates[g.gate]["out"]))
				_hurt_gate(g.gate, float(g.unit.get("melee_damage", g.unit.get("damage", 10))) * _r("gate_hand", 0.1), g)
				if not gate_shut(g.gate):
					break


func _hurt_gate(i: int, damage: float, by: BattleGroup) -> void:
	var gate := terrain.gates[i]
	gate["hp"] = maxf(0.0, float(gate["hp"]) - damage)
	events.append({"type": "gate_hit", "gate": i, "ram": is_ram(by), "group": by})
	if gate_broken(i):
		_swing_gate(i, true)
		events.append({"type": "gate_broken", "gate": i})


func _wall_places(g: BattleGroup, n: int, spacing: float) -> Array[Vector2]:
	## Places for n men behind the parapet, spreading both ways from the middle of the group; a second
	## rank behind when the front is full; round the men of other groups already standing there.
	var ramp := terrain.wall_under(g.anchor)
	var middle := float(BattleWalls.on_wall(ramp, g.anchor)[1])
	var taken: Array[Vector2] = []
	for o in groups:
		if o != g and o.on_field() and o.waypoints.is_empty() and terrain.on_walk(o.anchor):
			for p: Vector2 in o.slots.values():
				taken.append(p)
	var files := clampi(g.files if g.files > 0 else int(_r("line_width", 8)), ceili(n / 2.0), n)
	var front: Array[Vector2] = []
	var back: Array[Vector2] = []
	var length := float(ramp["length"])
	for k in range(0, int(length / spacing) * 2 + 2):
		if front.size() + back.size() >= n and front.size() >= files:
			break
		var s := middle + spacing * ceili(k / 2.0) * (1.0 if k % 2 == 1 else -1.0)
		if s < 1.3 or s > length - 1.3:
			continue
		var at := BattleWalls.along_wall(ramp, s)
		for rank in 2:
			var p: Vector2 = (at[0] as Vector2) + (at[1] as Vector2) * (BattleWalls.PARAPET + 0.8 + rank * 1.5)
			if terrain.on_walk(p) and terrain.walkable(p) and not _on_someone(p, taken, spacing * 0.7) and not _on_someone(p, front, 1.0) and not _on_someone(p, back, 1.0):
				(front if rank == 0 else back).append(p)
	var out := front.slice(0, mini(files, n))
	for p in back + front.slice(out.size()):
		if out.size() < n:
			out.append(p)
	while out.size() < n:
		out.append(terrain.walk_spot(g.anchor))
	return out


static func _on_someone(p: Vector2, others: Array[Vector2], d: float) -> bool:
	for q in others:
		if q.distance_squared_to(p) < d * d:
			return true
	return false
