class_name BattleAI
extends RefCounted
## Simple enemy AI, one decision per group every ai_think seconds:
## hold (until hold_until or the foe is close), advance (attack the nearest group),
## flank (flankers go round the side first), kite (ranged step away from melee), flee (army retreats when badly outnumbered).

var team := 1
var _next := 0.0
var fleeing := false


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
	if foes.is_empty():
		return
	if fleeing or my_n < float(sim.rules.get("ai_flee_ratio", 0.35)) * foe_n:
		fleeing = true
		for g in mine:
			if g.order != "retreat":
				sim.order_retreat(g)
				g.ai_state = "flee"
		return
	for g in mine:
		_think_group(sim, g, foes)


func _think_group(sim: BattleSim, g: BattleGroup, foes: Array[BattleGroup]) -> void:
	var target := _nearest(foes, g.anchor, false)
	var d := g.anchor.distance_to(target.anchor)
	if sim.time < g.hold_until and d > 25.0:
		if g.order != "hold":
			sim.order_hold(g)
		g.ai_state = "hold"
		return
	if g.is_ranged() and g.ammo_left() > 0:
		var melee := _nearest(foes, g.anchor, true)
		if melee != null and g.anchor.distance_to(melee.anchor) < float(sim.rules.get("ai_kite_distance", 9)):
			var away := (g.anchor - melee.anchor).normalized()
			sim.order_move(g, g.anchor + away * 10.0)
			g.ai_state = "kite"
			return
	if g.unit.get("flanker", false) and not g.ai_flanked:
		if g.ai_state == "flank" and g.order == "move":
			return
		var reach := float(sim.rules.get("ai_flank_distance", 14))
		if g.ai_state == "flank" or d <= reach:
			g.ai_flanked = true
		else:
			var side := Vector2(-target.facing.y, target.facing.x)
			if side.dot(g.anchor - target.anchor) < 0.0:
				side = -side
			sim.order_move(g, target.anchor + side * reach - target.facing * 4.0)
			g.ai_state = "flank"
			return
	if sim.can_use(g, "charge", target) == "":
		sim.use_ability(g, "charge", target)
		g.ai_state = "charge"
		return
	if g.order != "attack" or g.target_group != target:
		sim.order_attack(g, target)
	g.ai_state = "advance"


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
