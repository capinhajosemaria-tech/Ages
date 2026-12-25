class_name BattleAI
extends BattleAISiege
## Enemy army AI with a plan, rethought every ai_think seconds.
## Attacking (zé, 2026-12-08): "march": the army moves as one body at a slow pace, melee groups side by
##          side in line at the front and missile troops a little behind; in a narrow way (ford, bridge,
##          pass) the groups go through in column, one after the other, and open out again after.
## "halt":  near the enemy (outside charge range) it stops, shoots and invites an attack for a while
##          (not when aggressive or overwhelming). A player group that comes over gets punished.
## "engage": in charge range the melee groups charge home and the missile troops shoot.
## Defending: hold the entrances (see _think_defence). Always: missile troops step back from melee
## (kite), small parties go after missile troops on high ground, a beaten group is pulled out.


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
		if not g.on_field() or (g.team == team and g.id < first_id):
			continue
		if g.team == team:
			my_n += g.alive_count()
			# One that has been pulled out stays out of every plan. It used to be called back at the next
			# thought and walked to and fro until it was dead (0.1.15 to 0.2.5.8).
			if g.can_fight() and g.order != "retreat":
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
		if sim.terrain.joined(g.anchor, _way_home(sim, g)) and g.alive_count() <= float(sim.rules.get("ai_retreat_left", 0.3)) * g.start_size \
				and g.morale <= float(sim.rules.get("ai_retreat_morale", 0.25)) * g.max_morale and not sim.is_surrounded(g):
			sim.order_retreat(g)
			g.ai_state = "pull_out"
			mine.erase(g)
	if mine.is_empty():
		return
	for g in mine:
		# The enemy set himself on Hold (or raised his shields) while our charge was on its way: walk in.
		if g.charging and not g.reckless and g.target_group != null and _braced_front(sim, g, g.target_group):
			g.charging = false
	# The whole army leaves only once it has been badly beaten, not because the other army is bigger
	# from the start (0.1.24 bug, zé: with 3 spear + 6 slinger groups against 3 spear groups the AI
	# ran as the battle began).
	var my_start := 0
	for g in sim.groups:
		if g.team == team and g.id >= first_id:
			my_start += g.start_size
	var beaten := my_n <= (1.0 - float(sim.rules.get("ai_flee_after_losses", 0.5))) * my_start
	if (fleeing or beaten) and not sim.terrain.joined(mine[0].anchor, _way_home(sim, mine[0])):
		beaten = false  # shut in its own fort: it fights to the end
		fleeing = false
	if fleeing or (beaten and my_n < float(sim.rules.get("ai_flee_ratio", 0.35)) * foe_n):
		fleeing = true
		for g in mine:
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
		elif _holds_fort(sim):
			_think_fort(sim, mine, foes)
			return
		else:
			_think_defence(sim, mine, foes)
			return
	var ratio := float(my_n) / maxf(1.0, foe_n)
	if sim.terrain.gates.is_empty():
		_think_attack(sim, mine, foes, ratio)
	elif _holds_fort(sim):
		_mind_gate(sim, mine, foes, true)
		_think_attack(sim, mine, foes, ratio)
	else:
		_think_siege_attack(sim, mine, foes, ratio)


func _way_home(sim: BattleSim, g: BattleGroup) -> Vector2:
	return Vector2(g.anchor.x, sim.edge_dir(team).y * (sim.terrain.half() - 2.0))
