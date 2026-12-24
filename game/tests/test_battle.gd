extends TestCase
## Combat prototype rules (M1): terrain, orders, formations, morale, missiles, AI.


func _data() -> GameData:
	return GameData.load_all()


func _empty_setup() -> Dictionary:
	var setup := GameData.read_json("res://data/common/test_battle.json")
	setup["teams"] = []
	setup.erase("deploy_line")
	return setup


func _duel_sim() -> BattleSim:
	## Test map with no groups and no AI; tests add their own groups.
	var sim := BattleSim.create(_data(), _empty_setup())
	sim.ai = null
	return sim


func test_test_map_terrain() -> void:
	var sim := BattleSim.create(_data(), GameData.read_json("res://data/common/test_battle.json"))
	var t := sim.terrain
	check(t.height(Vector2(-18, 20)) > 3.0, "hill top is high")
	check(t.is_deep(Vector2(0, 0)), "river is deep away from the fords")
	check(t.is_ford(Vector2(-20, 0)) and t.walkable(Vector2(-20, 0)), "west ford can be crossed")
	check(t.height(Vector2(-20, 0)) > t.height(Vector2(0, 0)), "ford is shallower than the river")
	check(t.in_forest(Vector2(20, 11)), "forest east of the player")
	check(t.speed_mult(Vector2(20, 11)) < 1.0 and t.speed_mult(Vector2(-20, 0)) < 1.0, "forest and ford slow down")
	check_eq(sim.groups.size(), 4, "2 groups vs 2")
	for g in sim.groups:
		check_eq(g.soldiers.size(), 6, "%s has 6 soldiers" % g.display_name())


func test_route_uses_a_ford() -> void:
	var t := _duel_sim().terrain
	var path := t.route(Vector2(0, 20), Vector2(0, -20))
	check(path.size() >= 2, "crossing needs a ford waypoint")
	check(t.ford_at(path[0].x) >= 0, "first waypoint is at a ford")
	var prev := Vector2(0, 20)
	for p in path:
		check(t.clear_line(prev, p), "no leg crosses deep water")
		prev = p
	check_eq(t.route(Vector2(0, 20), Vector2(5, 10)).size(), 1, "same bank goes straight")


func test_group_crosses_river_at_ford() -> void:
	var sim := _duel_sim()
	var d := _data()
	var g := sim.add_group(BattleSim.PLAYER, d.units["spear_warrior"], Vector2(0, 20), 6)
	sim.order_move(g, Vector2(0, -20))
	var ever_deep := false
	for i in 1800:
		sim.step(sim.tick)
		for s in g.soldiers:
			if sim.terrain.is_deep(s.pos):
				ever_deep = true
	check(not ever_deep, "no soldier stands in deep water")
	check(g.anchor.distance_to(Vector2(0, -20)) < 1.0, "group reached the far bank (at %s)" % g.anchor)
	check_eq(g.order, "guard", "group stands guard after moving")
	for s in g.soldiers:
		check(s.pos.y < -10.0, "every soldier crossed")


func test_formations() -> void:
	var sim := _duel_sim()
	var g := sim.add_group(BattleSim.PLAYER, _data().units["spear_warrior"], Vector2(0, 20), 12)
	var line := g.width_m(1.4, 8, 2)
	sim.set_formation(g, "column")
	check(g.width_m(1.4, 8, 2) < line, "column is narrower than line")
	g.order = "move"
	check(sim._formation_speed(g) > 1.0, "column marches faster")


func test_melee_ends_with_a_winner() -> void:
	var sim := _duel_sim()
	var d := _data()
	var a := sim.add_group(BattleSim.PLAYER, d.units["spear_warrior"], Vector2(0, 14), 6)
	var b := sim.add_group(BattleSim.ENEMY, d.units["spear_warrior"], Vector2(0, 8), 6)
	sim.order_attack(a, b)
	sim.order_attack(b, a)
	sim.run(180)
	check(sim.result != "", "battle ended (result '%s')" % sim.result)
	check(a.alive_count() < 6 or b.alive_count() < 6 or a.state != "ready" or b.state != "ready", "there were losses")


func _morale_after_attack(attacker_from: Vector2) -> float:
	var sim := _duel_sim()
	var d := _data()
	var defender := sim.add_group(BattleSim.PLAYER, d.units["spear_warrior"], Vector2(0, 14), 6)
	defender.facing = Vector2(0, -1)
	sim.order_hold(defender)
	var attacker := sim.add_group(BattleSim.ENEMY, d.units["spear_warrior"], attacker_from, 6)
	sim.order_attack(attacker, defender)
	sim.run(8)
	return defender.morale if defender.state == "ready" else 0.0


func test_rear_attack_breaks_morale_faster() -> void:
	var front := _morale_after_attack(Vector2(0, 8))
	var rear := _morale_after_attack(Vector2(0, 20))
	check(rear < front, "rear attack hurts morale more (front %.1f, rear %.1f)" % [front, rear])


func test_side_of_attack() -> void:
	var sim := _duel_sim()
	var g := sim.add_group(BattleSim.PLAYER, _data().units["spear_warrior"], Vector2(0, 14), 6)
	g.facing = Vector2(0, -1)
	check_eq(sim.side_of_attack(g, Vector2(0, 4)), 0, "in front")
	check_eq(sim.side_of_attack(g, Vector2(10, 14)), 1, "on the flank")
	check_eq(sim.side_of_attack(g, Vector2(0, 24)), 2, "behind")


func test_no_breaking_but_fight_worse() -> void:
	## zé (2026-12-08): no breaking and running. A group fights on at no morale, only worse;
	## surrounded or badly outnumbered it fights worse still.
	var sim := _duel_sim()
	var d := _data()
	var g := sim.add_group(BattleSim.PLAYER, d.units["spear_warrior"], Vector2(0, 30), 6)
	sim.add_group(BattleSim.ENEMY, d.units["spear_warrior"], Vector2(0, -40), 6)
	var fresh := sim.fight_mult(g)
	g.morale = 0.0
	sim.run(3)
	check_eq(g.state, "ready", "no morale, but it stays")
	check(g.can_fight(), "it still fights")
	var low := sim.fight_mult(g)
	check(low < fresh, "but worse (%.2f vs %.2f)" % [low, fresh])
	g.hit_from = [sim.time, sim.time, -100.0]
	check(sim.fight_mult(g) < low, "and worse again when surrounded")
	sim.order_move(g, Vector2(0, 60))
	for x in g.soldiers:
		sim._engaged_last[x.get_instance_id()] = 3
	check(sim.outnumbered(g) > 2.5, "three foes striking each man")
	g.hit_from = [-100.0, -100.0, -100.0]
	check(sim.fight_mult(g) < low, "being badly outnumbered makes it fight worse")


func test_two_groups_wrap_round_one() -> void:
	## zé (2026-12-08): men attack the nearest enemy nobody is fully fighting yet, so two groups sent
	## at one spread over its front, sides and back.
	var sim := _duel_sim()
	var d := _data()
	var e := sim.add_group(BattleSim.ENEMY, d.units["spear_warrior"], Vector2(0, 10), 8)
	e.morale = 10000.0
	sim.order_hold(e)
	var a := sim.add_group(BattleSim.PLAYER, d.units["spear_warrior"], Vector2(-3, 24), 10)
	var b := sim.add_group(BattleSim.PLAYER, d.units["spear_warrior"], Vector2(3, 24), 10)
	sim.order_attack(a, e)
	sim.order_attack(b, e)
	var sides := [false, false, false]
	for i in 30:
		sim.run(0.5)
		for k in 3:
			if sim.time - float(e.hit_from[k]) < 0.6:
				sides[k] = true
	check(sides[0] and (sides[1] or sides[2]), "struck from the front and from a side or behind %s" % [sides])


func test_ai_pulls_out_a_beaten_group() -> void:
	var sim := _duel_sim()
	var d := _data()
	sim.ai = BattleAI.new(BattleSim.ENEMY)
	var g := sim.add_group(BattleSim.ENEMY, d.units["spear_warrior"], Vector2(0, -20), 10)
	sim.add_group(BattleSim.PLAYER, d.units["spear_warrior"], Vector2(0, 30), 10)
	for i in 8:
		g.soldiers[i].alive = false
	g.morale = 0.0
	sim.ai.think(sim)
	check_eq(g.order, "retreat", "two men left and no morale: the AI pulls them out")


func _shots(sim: BattleSim) -> int:
	return sim.events.filter(func(e: Dictionary) -> bool: return e["type"] == "shot").size()


func test_slingers_shoot_and_never_run_out() -> void:
	var sim := _duel_sim()
	var d := _data()
	sim.add_group(BattleSim.PLAYER, d.units["slinger"], Vector2(0, 30), 6)
	var target := sim.add_group(BattleSim.ENEMY, d.units["spear_warrior"], Vector2(0, 16), 6)
	target.morale = 10000.0
	sim.order_hold(target)
	sim.run(10)
	check(_shots(sim) > 0, "slingers shot")
	check(target.soldiers.any(func(x: BattleSoldier) -> bool: return x.hp < x.max_hp), "stones hit")
	for x in target.soldiers:
		x.hp = 100000.0  # blows kill fast since 0.1.23: keep a target standing
	sim.run(120)
	sim.events.clear()
	sim.run(10)
	check(_shots(sim) > 0, "and still shoot after two minutes")


func test_retreat_saves_the_group() -> void:
	var sim := _duel_sim()
	var g := sim.add_group(BattleSim.PLAYER, _data().units["spear_warrior"], Vector2(0, 30), 6)
	sim.add_group(BattleSim.ENEMY, _data().units["spear_warrior"], Vector2(0, -30), 6)
	sim.order_retreat(g)
	sim.run(45)
	check_eq(g.state, "gone", "retreating group left the map")
	check_eq(g.survivors(), 6, "everyone survived")
	check_eq(sim.result, "defeat", "no player group left on the field")


func test_ai_marches_halts_then_charges() -> void:
	## zé (2026-12-08): the attacker moves as one body, melee in front and missile troops behind,
	## in column through the ford, halts near the enemy to invite an attack, then charges.
	var sim := BattleSim.create(_data(), GameData.read_json("res://data/common/test_battle.json"))
	sim.start_battle()
	var enemy := sim.groups_of(BattleSim.ENEMY)
	sim.run(4)
	check_eq(sim.ai.plan, "march", "marches first")
	var spear: BattleGroup = enemy[0]
	var hunter: BattleGroup = enemy[1]
	check(spear.ai_state in ["march", "column", "wait"] and hunter.ai_state in ["march", "column", "wait"], "everyone marches (%s, %s)" % [spear.ai_state, hunter.ai_state])
	check(spear.pace_cap > 0.0 and sim.pace(spear) <= sim.pace(hunter) + 0.01, "at one slow pace")
	var dir := sim.edge_dir(BattleSim.ENEMY)
	check(hunter.anchor.dot(dir) > spear.anchor.dot(dir) - 2.0, "missile troops behind the melee")
	var saw_column := false
	var saw_halt := false
	var saw_engage := false
	for i in 120:
		sim.run(1)
		saw_column = saw_column or spear.formation == "column"
		saw_halt = saw_halt or sim.ai.plan == "halt"
		if sim.ai.plan == "engage":
			saw_engage = true
			break
	check(saw_column, "column through the ford")
	check(saw_halt, "halts near the enemy")
	check(saw_engage, "then goes in")


func test_ai_punishes_a_group_that_crosses() -> void:
	var sim := BattleSim.create(_data(), GameData.read_json("res://data/common/test_battle.json"))
	sim.start_battle()
	sim.run(3)
	var bait := sim.groups[0]
	sim.order_move(bait, Vector2(12, -14))
	var punished := false
	for i in 50:
		sim.run(1)
		if sim.groups[2].target_group == bait:
			punished = true
			break
	check(punished, "enemy spearmen fall on the group that comes over")


func test_full_battle_finishes() -> void:
	var sim := BattleSim.create(_data(), GameData.read_json("res://data/common/test_battle.json"))
	sim.start_battle()
	sim.run(400)
	check(sim.result != "", "AI vs idle player finishes in 400 s (result '%s')" % sim.result)


func test_deterministic() -> void:
	var a := BattleSim.create(_data(), GameData.read_json("res://data/common/test_battle.json"))
	var b := BattleSim.create(_data(), GameData.read_json("res://data/common/test_battle.json"))
	a.start_battle()
	b.start_battle()
	a.run(60)
	b.run(60)
	check_eq(a.groups[0].soldiers[0].pos, b.groups[0].soldiers[0].pos, "same seed, same battle")


func test_playtest_balance() -> void:
	## José's first playtest (2026-12-08): equal ranges, walking pace, Hunters' edge is the forest.
	var d := _data()
	var tribal: Dictionary = {}
	for u: Dictionary in d.rosters["tribal"]:
		tribal[u["id"]] = u
	# zé's own numbers since 0.1.28: hunters reach a little further, everybody walks a little faster.
	check(absf(float(tribal["slinger"]["range"]) - float(tribal["hunter"]["range"])) <= 5.0, "slingers and hunters reach about as far")
	var sim := _duel_sim()
	var spear := sim.add_group(BattleSim.PLAYER, tribal["spear_warrior"], Vector2(0, 20), 6)
	var walk := sim.pace(spear)
	check(walk <= 2.7, "groups walk at about 2.5 m/s (%.2f)" % walk)
	spear.charging = true
	check(sim.pace(spear) > walk * 1.5, "groups run when they charge")
	var hunters := sim.add_group(BattleSim.ENEMY, tribal["hunter"], Vector2(20, -20), 6)
	var forest := Vector2(20, 11)
	check(sim._terrain_speed(hunters, forest) > sim._terrain_speed(spear, forest), "hunters are not slowed by forest")


func test_wavering_keeps_fighting() -> void:
	var sim := _duel_sim()
	var g := sim.add_group(BattleSim.PLAYER, _data().units["spear_warrior"], Vector2(0, 20), 6)
	check(not sim.is_wavering(g), "fresh group is steady")
	g.morale = g.max_morale * 0.2
	check(sim.is_wavering(g) and g.state == "ready", "low morale wavers but still fights")
	sim.add_group(BattleSim.ENEMY, _data().units["spear_warrior"], Vector2(0, -30), 6)
	sim.step(sim.tick)
	check_eq(g.state, "ready", "a wavering group stays and fights")


func test_one_death_does_not_break_a_group() -> void:
	var sim := _duel_sim()
	var g := sim.add_group(BattleSim.PLAYER, _data().units["spear_warrior"], Vector2(0, 20), 6)
	var e := sim.add_group(BattleSim.ENEMY, _data().units["spear_warrior"], Vector2(0, 10), 6)
	sim._apply_damage(e.anchor, e, g.soldiers[0], 1000.0)
	check(not sim.is_wavering(g), "losing one man from the front does not shake a group (morale %.0f)" % g.morale)


func _charge_duel(defender_order: String) -> Array:
	## Spear Warriors charge a standing group from the front. Returns [defender hp lost, attacker hp lost] after the first blows.
	var sim := _duel_sim()
	sim.rules["crit_chance"] = 0.0  # compare the brace alone, without lucky blows or blocks
	sim.rules["melee_block"] = 0.0
	sim.rules["shield_block_melee"] = 0.0
	var d := _data()
	var defender := sim.add_group(BattleSim.PLAYER, d.units["spear_warrior"], Vector2(0, 24), 6)
	defender.facing = Vector2(0, -1)
	defender.morale = 10000.0
	if defender_order == "hold":
		sim.order_hold(defender)
	else:
		sim.order_move(defender, Vector2(-30, 24))
	var attacker := sim.add_group(BattleSim.ENEMY, d.units["spear_warrior"], Vector2(0, 12), 6)
	attacker.morale = 10000.0
	if not sim.use_ability(attacker, "charge", defender):
		failures.append("charge ability refused: %s" % sim.can_use(attacker, "charge", defender))
	var charged := false
	for i in 300:
		sim.step(sim.tick)
		for s in attacker.soldiers:
			if s.fallback > 0.0:
				charged = true
		if charged:
			break
	sim.run(0.5)
	var lost_def := 0.0
	var lost_att := 0.0
	for s in defender.soldiers:
		lost_def += s.max_hp - maxf(s.hp, 0.0)
	for s in attacker.soldiers:
		lost_att += s.max_hp - maxf(s.hp, 0.0)
	var struck := 0
	for s in attacker.soldiers:
		if not s.charge_ready:
			struck += 1
	return [lost_def, lost_att, charged, lost_def / maxf(1.0, struck)]


func test_charge_hits_hard_and_falls_back() -> void:
	var r := _charge_duel("move")
	check(r[2], "spearmen fall back after the charge blow")
	check(r[0] > r[1], "a charge into a moving group hurts it more (def %.0f, att %.0f)" % [r[0], r[1]])


func test_braced_line_punishes_a_charge() -> void:
	var loose := _charge_duel("move")
	var braced := _charge_duel("hold")
	check(braced[1] > loose[1], "chargers take more damage from a braced line (%.0f vs %.0f)" % [braced[1], loose[1]])
	check(braced[3] < loose[3], "a charging man hurts a braced line less (%.0f vs %.0f)" % [braced[3], loose[3]])


func test_move_goes_to_the_point_and_ranged_do_not_stop() -> void:
	var sim := _duel_sim()
	var d := _data()
	var sl := sim.add_group(BattleSim.PLAYER, d.units["slinger"], Vector2(0, 30), 6)
	var foe := sim.add_group(BattleSim.ENEMY, d.units["spear_warrior"], Vector2(10, 5), 6)
	sim.order_hold(foe)
	sim.order_move(sl, Vector2(0, 12))
	sim.run(6)
	check_eq(_shots(sim), 0, "slingers do not shoot while walking")
	sim.run(12)
	check(sl.anchor.distance_to(Vector2(0, 12)) < 0.5, "slingers reached the point")
	sim.run(4)
	check(_shots(sim) > 0, "slingers shoot once there")


func test_split_group() -> void:
	var sim := _duel_sim()
	var g := sim.add_group(BattleSim.PLAYER, _data().units["spear_warrior"], Vector2(0, 20), 6)
	var ng := sim.split_group(g)
	check(ng != null, "group splits")
	check_eq(g.alive_count() + ng.alive_count(), 6, "no soldier lost")
	check_eq(ng.alive_count(), 3, "half and half")
	check_eq(sim.groups.size(), 2, "new group on the field")
	for s in ng.soldiers:
		check(s.group == ng, "soldiers belong to the new group")
	sim.run(5)
	check(g.anchor.distance_to(ng.anchor) > 3.0, "the halves stand apart")


func test_defensive_stance() -> void:
	var sim := _duel_sim()
	var g := sim.add_group(BattleSim.PLAYER, _data().units["spear_warrior"], Vector2(0, 20), 6)
	sim.order_defend(g)
	check_eq(g.stance, "defensive", "H puts the group in defensive stance")
	check_eq(g.order, "hold", "defensive groups stand")
	var e := sim.add_group(BattleSim.ENEMY, _data().units["slinger"], Vector2(0, 8), 6)
	var hp := g.soldiers[0].hp
	sim._apply_damage(e.anchor, e, g.soldiers[0], 20.0, true)
	var defended := hp - g.soldiers[0].hp
	sim.order_move(g, Vector2(5, 20))
	check_eq(g.stance, "normal", "moving ends the stance")
	hp = g.soldiers[1].hp
	sim._apply_damage(e.anchor, e, g.soldiers[1], 20.0, true)
	check(defended < hp - g.soldiers[1].hp, "defensive stance takes less missile damage")


func test_draw_a_line() -> void:
	var sim := _duel_sim()
	var d := _data()
	var a := sim.add_group(BattleSim.PLAYER, d.units["spear_warrior"], Vector2(-5, 25), 6)
	var b := sim.add_group(BattleSim.PLAYER, d.units["slinger"], Vector2(5, 25), 6)
	var gs: Array[BattleGroup] = [a, b]
	sim.order_formation(gs, Vector2(-10, 15), Vector2(10, 15), "line", Vector2(0, -20))
	sim.run(20)
	check(a.anchor.distance_to(Vector2(-5, 15)) < 0.5 and b.anchor.distance_to(Vector2(5, 15)) < 0.5, "groups share the line (%s, %s)" % [a.anchor, b.anchor])
	check(a.facing.dot(Vector2(0, -1)) > 0.9, "the line faces the enemy side")
	check(a.files >= 6, "a long line is one rank deep")
	sim.order_formation(gs, Vector2(0, 25), Vector2(0, 10), "column", Vector2.ZERO)
	check_eq(a.formation, "column", "column order")


func test_regroup_soldiers() -> void:
	var sim := _duel_sim()
	var d := _data()
	var a := sim.add_group(BattleSim.PLAYER, d.units["spear_warrior"], Vector2(-5, 25), 6)
	var b := sim.add_group(BattleSim.PLAYER, d.units["slinger"], Vector2(5, 25), 6)
	var chosen: Array[BattleSoldier] = [a.soldiers[0], a.soldiers[1], b.soldiers[0]]
	var made := sim.regroup(chosen)
	check_eq(made.size(), 2, "one new group per unit type")
	check_eq(a.alive_count(), 4, "soldiers left their old group")
	var whole: Array[BattleSoldier] = []
	for s in b.soldiers:
		whole.append(s)
	check_eq(sim.regroup(whole), [b] as Array[BattleGroup], "a whole group stays as it is")
	var rest: Array[BattleSoldier] = []
	for s in a.soldiers:
		rest.append(s)
	for s in made[0].soldiers:
		rest.append(s)
	var kept := sim.regroup(rest)
	check_eq(kept.size(), 2, "whole groups chosen together keep their own groups (zé, 2026-12-08)")
	var part: Array[BattleSoldier] = [a.soldiers[0], a.soldiers[1], made[0].soldiers[0]]
	var merged := sim.regroup(part)
	check_eq(merged[0].alive_count(), 3, "men picked out of two groups form one new group")



func test_abilities_by_rank_and_cooldown() -> void:
	var sim := _duel_sim()
	var d := _data()
	var spear := sim.add_group(BattleSim.PLAYER, d.units["spear_warrior"], Vector2(0, 24), 6)
	var sl := sim.add_group(BattleSim.PLAYER, d.units["slinger"], Vector2(10, 24), 6)
	var foe := sim.add_group(BattleSim.ENEMY, d.units["spear_warrior"], Vector2(0, -30), 6)
	check_eq(sim.abilities_of(spear).size(), 2, "recruit spearmen: Charge and Shield Wall")
	check_eq(sim.abilities_of(sl).size(), 2, "recruit slingers: Volley and Fall Back")
	sim.set_rank(sl, "veteran")
	check_eq(sim.abilities_of(sl).size(), 3, "veteran slingers also get Rapid Fire")
	check_eq(sim.abilities_all(spear).size(), 3, "three abilities per troop in all")
	check(sl.max_morale > float(d.units["slinger"]["morale"]), "veterans hold longer")
	check(sim.can_use(spear, "charge", foe).begins_with("Too far"), "charge only within 25 m")
	check(sim.use_ability(spear, "shield_wall"), "shield wall on")
	# zé 0.1.28: it lasts 8 s, then rests 4 s before it can go up again.
	sim.run(7.5)
	check(spear.shield_wall, "the wall is still up after 7.5 s")
	sim.run(1)
	check(not spear.shield_wall, "it comes down after 8 s")
	check(sim.can_use(spear, "shield_wall").begins_with("Ready in"), "then a cooldown")
	sim.run(4)
	check_eq(sim.can_use(spear, "shield_wall"), "", "ready again 4 s later")


func test_shield_wall_blocks_the_front() -> void:
	## 0.1.23: a shield blocks some frontal missiles outright, a shield wall most, nothing from behind;
	## a stone that gets through hurts in full.
	var sim := _duel_sim()
	var d := _data()
	var spear := sim.add_group(BattleSim.PLAYER, d.units["spear_warrior"], Vector2(0, 24), 6)
	spear.facing = Vector2(0, -1)
	spear.morale = 100000.0
	var foe := sim.add_group(BattleSim.ENEMY, d.units["slinger"], Vector2(0, 10), 6)
	sim.rules["crit_chance"] = 0.0
	var s0 := spear.soldiers[0]
	var home := s0.pos
	var blocked := func(from: Vector2) -> int:
		var n := 0
		for i in 400:
			s0.pos = home  # knockback pushes him back each hit
			s0.hp = 1000.0
			sim._apply_damage(from, foe, s0, 20.0, true)
			if s0.hp == 1000.0:
				n += 1
		return n
	var shield: int = blocked.call(foe.anchor)
	var share := float(sim.rules["shield_block_missile"])
	check(absf(shield / 400.0 - share) < 0.1, "a shield blocks about %.0f%% of frontal stones (%d of 400)" % [share * 100.0, shield])
	sim.use_ability(spear, "shield_wall")
	var wall: int = blocked.call(foe.anchor)
	check(wall > 330, "the wall blocks almost every stone (%d of 400)" % wall)
	check_eq(blocked.call(Vector2(0, 40)), 0, "nothing blocked from behind")
	s0.hp = 1000.0
	s0.pos = home
	sim._apply_damage(Vector2(0, 40), foe, s0, 20.0, true)
	check(1000.0 - s0.hp > 18.0 * 0.9, "a stone from behind hurts in full (%.1f)" % (1000.0 - s0.hp))


func test_shield_wall_breaks_when_moving() -> void:
	## zé 0.1.23: broken by an order to walk.
	var sim := _duel_sim()
	sim.phase = "battle"
	var g := sim.add_group(BattleSim.PLAYER, _data().units["spear_warrior"], Vector2(0, 24), 6)
	sim.use_ability(g, "shield_wall")
	sim.run(5)
	check(g.shield_wall, "the wall holds while standing")
	sim.order_move(g, Vector2(10, 24))
	sim.run(0.2)
	check(not g.shield_wall, "walking breaks the wall")


func test_blows_kill_in_a_few_hits() -> void:
	## zé 0.1.23: warriors kill in 3-4 blows, hunters in 2-3 hits, missile troops need about twice the
	## blows hand to hand.
	var d := _data()
	var hp := float(d.units["spear_warrior"]["hp"])
	var armor := float(d.units["spear_warrior"].get("armor", 0))
	var blows := func(dmg: float) -> float:
		return hp / maxf(1.0, dmg - armor)
	var spear: float = blows.call(float(d.units["spear_warrior"]["damage"]))
	check(spear >= 2.8 and spear <= 4.0, "spear kills a spear in 3-4 blows (%.1f)" % spear)
	var hunter: float = blows.call(float(d.units["hunter"]["damage"]))  # (the Bronze hunter shares the id)
	check(hunter >= 2.0 and hunter <= 3.0, "hunter kills in 2-3 hits (%.1f)" % hunter)
	var melee: float = blows.call(float(d.units["slinger"]["melee_damage"]))
	check(melee >= spear * 1.7, "a slinger hand to hand needs about twice the blows (%.1f)" % melee)


func test_groups_cross_without_shaking() -> void:
	## Two friendly groups swap places through each other; both must arrive in reasonable time.
	var sim := _duel_sim()
	var d := _data()
	var a := sim.add_group(BattleSim.PLAYER, d.units["spear_warrior"], Vector2(-12, 24), 6)
	var b := sim.add_group(BattleSim.PLAYER, d.units["slinger"], Vector2(12, 24), 6)
	sim.order_move(a, Vector2(12, 24))
	sim.order_move(b, Vector2(-12, 24))
	sim.run(30)
	check(a.anchor.distance_to(Vector2(12, 24)) < 1.0 and b.anchor.distance_to(Vector2(-12, 24)) < 1.0, "both arrived (%s, %s)" % [a.anchor, b.anchor])
	var spread := 0.0
	for s in a.soldiers:
		spread = maxf(spread, s.pos.distance_to(a.slots.get(s, a.anchor)))
	check(spread < 1.5, "soldiers are back in formation (%.1f m off)" % spread)


func test_setup_builder_places_armies() -> void:
	var d := _data()
	var base: Dictionary = GameData.read_json(GameData.DATA_DIR + "/common/test_battle.json")
	var armies := [
		[{"unit": "spear_warrior", "groups": 3, "size": 10}, {"unit": "slinger", "groups": 2, "size": 8}],
		[{"unit": "hunter", "groups": 4, "size": 6, "rank": "veteran"}],
	]
	var setup := BattleSetup.build(base, d.units, armies)
	var sim := BattleSim.create(d, setup)
	check_eq(sim.groups.size(), 9, "3 + 2 player groups and 4 enemy groups")
	check_eq(BattleSetup.count_men(armies[0]), 46, "men counted")
	var ok := true
	for g in sim.groups:
		if (g.team == BattleSim.PLAYER) != (g.anchor.y > 0.0):
			ok = false
	check(ok, "each army on its own side")
	check_eq(sim.groups[8].rank, "veteran", "rank chosen per entry")


func test_deploy_phase_keeps_troops_home() -> void:
	var d := _data()
	var setup: Dictionary = GameData.read_json(GameData.DATA_DIR + "/common/test_battle.json")
	var sim := BattleSim.create(d, setup)
	check_eq(sim.phase, "deploy", "battle starts in deployment")
	var g := sim.groups[0]
	var foe := sim.groups[2]
	sim.order_move(g, Vector2(0, -30))
	check(g.waypoints.back().y >= sim.deploy_line, "cannot cross to the enemy side")
	sim.order_attack(g, foe)
	check(g.order != "attack", "no attacks while deploying")
	sim.run(10)
	check(foe.anchor.y < -30.0, "enemy waits")
	check_eq(sim.result, "", "no result while deploying")
	sim.start_battle()
	check_eq(sim.phase, "battle", "Start battle")
	check_eq(sim.time, 0.0, "clock restarts")


func test_new_abilities() -> void:
	var sim := _duel_sim()
	var d := _data()
	var spear := sim.add_group(BattleSim.PLAYER, d.units["spear_warrior"], Vector2(0, 24), 6)
	var sl := sim.add_group(BattleSim.PLAYER, d.units["slinger"], Vector2(10, 10), 6)
	var foe := sim.add_group(BattleSim.ENEMY, d.units["spear_warrior"], Vector2(10, 0), 6)
	sim.set_rank(spear, "veteran")
	spear.morale = 5.0
	check(sim.use_ability(spear, "rally"), "rally")
	check(spear.morale >= 35.0, "rally gives morale back")
	var before := sl.anchor.distance_to(foe.anchor)
	check(sim.use_ability(sl, "fall_back"), "fall back")
	check(sl.waypoints.back().distance_to(foe.anchor) > before + 8.0, "falls back away from the enemy")
	sim.set_rank(sl, "veteran")
	check(sim.use_ability(sl, "rapid_fire"), "rapid fire")
	var hunter: Dictionary = {}
	for u: Dictionary in d.rosters["tribal"]:
		if u["id"] == "hunter":
			hunter = u
	var h := sim.add_group(BattleSim.PLAYER, hunter, Vector2(-40, 40), 6)
	sim.set_rank(h, "veteran")
	check_eq(sim.can_use(h, "hide"), "Only in a forest", "hide needs a forest")


func test_few_can_strike_one_man() -> void:
	var sim := _duel_sim()
	var d := _data()
	var lone := sim.add_group(BattleSim.PLAYER, d.units["spear_warrior"], Vector2(0, 30), 1)
	var mob := sim.add_group(BattleSim.ENEMY, d.units["spear_warrior"], Vector2(0, 24), 12)
	sim.order_hold(lone)
	sim.order_attack(mob, lone)
	var most := 0
	for i in 150:
		sim.step(sim.tick)
		for n: int in sim._engaged.values():
			most = maxi(most, n)
	check(most > 0, "the mob reaches him")
	check(most <= 3, "at most 3 strike him at once (%d)" % most)


func test_holding_line_is_not_shoved() -> void:
	var sim := _duel_sim()
	var d := _data()
	var line := sim.add_group(BattleSim.PLAYER, d.units["spear_warrior"], Vector2(0, 30), 8)
	var mob := sim.add_group(BattleSim.ENEMY, d.units["spear_warrior"], Vector2(0, 18), 12)
	sim.order_defend(line)
	sim.run(1)
	var start := line.centroid()
	sim.order_attack(mob, line)
	sim.run(8)
	check(line.centroid().distance_to(start) < 1.5, "a defending line holds its ground (moved %.1f m)" % line.centroid().distance_to(start))


func test_covered_ends_and_flanking() -> void:
	var sim := _duel_sim()
	var d := _data()
	var left := sim.add_group(BattleSim.PLAYER, d.units["spear_warrior"], Vector2(-10, 30), 6)
	var mid := sim.add_group(BattleSim.PLAYER, d.units["spear_warrior"], Vector2(0, 30), 6)
	var right := sim.add_group(BattleSim.PLAYER, d.units["spear_warrior"], Vector2(10, 30), 6)
	sim.step(sim.tick)
	check(sim.is_planted(mid), "a guarding group stands its ground")
	check_eq(mid.anchored, 2, "both ends covered by friends")
	check(left.anchored == 1 and right.anchored == 1, "outer groups have one end open")


func test_flank_order_goes_round_and_surrounds() -> void:
	var sim := _duel_sim()
	var d := _data()
	var foe := sim.add_group(BattleSim.ENEMY, d.units["spear_warrior"], Vector2(0, 22), 6)
	var pin := sim.add_group(BattleSim.PLAYER, d.units["spear_warrior"], Vector2(0, 26), 6)
	var flanker := sim.add_group(BattleSim.PLAYER, d.units["spear_warrior"], Vector2(-14, 32), 6)
	sim.order_hold(foe)
	sim.order_attack(pin, foe)
	sim.order_flank(flanker, foe)
	check_eq(flanker.order, "flank", "flank order")
	var seen := false
	var start_morale := foe.morale
	for i in 30 * 25:
		sim.step(sim.tick)
		if sim.is_surrounded(foe):
			seen = true
			break
	check(seen, "the enemy ends up attacked from two sides")
	check(foe.morale < start_morale, "and loses morale")


func test_bronze_troops_on_the_setup_screen() -> void:
	var d := _data()
	var base: Dictionary = GameData.read_json(GameData.DATA_DIR + "/common/test_battle.json")
	var units := {}
	for u: Dictionary in d.rosters["bronze"]:
		units[u["id"]] = u
	var armies := [[{"unit": "chariot", "groups": 1, "size": 4, "era": "bronze"}], [{"unit": "bronze_spearman", "groups": 1, "size": 6, "era": "bronze"}]]
	var sim := BattleSim.create(d, BattleSetup.build(base, units, armies))
	check_eq(String(sim.groups[0].unit["role"]), "cavalry", "chariots come in")
	check_eq(sim.abilities_of(sim.groups[1]).size(), 2, "bronze spearmen have Charge and Shield Wall")
	sim.start_battle()
	sim.ai = null
	sim.order_attack(sim.groups[0], sim.groups[1])
	sim.run(40)
	check(sim.losses[BattleSim.PLAYER] > 0 or sim.losses[BattleSim.ENEMY] > 0, "they fight")


func test_battle_maps_load_and_connect() -> void:
	var d := _data()
	var units := {}
	for u: Dictionary in d.rosters["tribal"]:
		units[u["id"]] = u
	for m: Dictionary in GameData.read_json(GameData.DATA_DIR + "/common/battle_maps.json")["maps"]:
		var base := GameData.read_json(GameData.DATA_DIR + "/" + String(m["file"]))
		var sim := BattleSim.create(d, BattleSetup.build(base, units, base["armies"]))
		var ok := true
		for g in sim.groups:
			ok = ok and sim.terrain.walkable(g.anchor)
		check(ok, "%s: every group starts on open ground" % m["name"])
		var a := sim.groups_of(BattleSim.PLAYER)[0].anchor
		var b := sim.groups_of(BattleSim.ENEMY)[0].anchor
		var path := sim.terrain.route(a, b)
		var clear := true
		var prev := a
		for p in path:
			clear = clear and sim.terrain.clear_line(prev, p)
			prev = p
		if not sim.terrain.gates.is_empty():
			# Siege: the gate starts shut; nobody walks in until it is opened or broken.
			check(not sim.terrain.reachable(a, b), "%s: the shut fort can't be walked into" % m["name"])
		else:
			check(clear and path.back().distance_to(b) < 3.0, "%s: a clear way from one army to the other" % m["name"])
		check_eq(sim.ai.posture, "defend" if m["mode"] == "attack" else "attack", "%s: enemy posture" % m["name"])


func test_valley_shape() -> void:
	## The valley is deep, its walls are cliffs (zé, 2026-12-08: no climbing them), wide in the south.
	var sim := BattleSim.create(_data(), GameData.read_json(GameData.DATA_DIR + "/common/maps/valley.json"))
	var t := sim.terrain
	check(t.height(Vector2(36, -15)) - t.height(Vector2(3, -15)) > 10.0, "the valley is deep")
	var cliff := false
	for x in range(5, 30):
		cliff = cliff or t.is_cliff(Vector2(x, -15))
	check(cliff, "the wall is a cliff")
	var widths: Array[int] = []
	for z in [70.0, -75.0]:
		var lo := INF
		for x in range(-70, 71):
			lo = minf(lo, t.height(Vector2(x, z)))
		var n := 0
		for x in range(-70, 71):
			if t.height(Vector2(x, z)) < lo + 3.0:
				n += 1
		widths.append(n)
	var floor_w := widths[0]
	var floor_e := widths[1]
	check(floor_w > floor_e, "wider at the south than at the north (%d vs %d m)" % [floor_w, floor_e])


func test_defending_ai_holds_its_post() -> void:
	## zé (2026-12-08): the defender holds its ground: its men stay on the hill while the enemy comes,
	## standing on the way in instead of running out to meet him.
	var d := _data()
	var units := {}
	for u: Dictionary in d.rosters["tribal"]:
		units[u["id"]] = u
	var base := GameData.read_json(GameData.DATA_DIR + "/common/maps/hill_fort.json")
	var sim := BattleSim.create(d, BattleSetup.build(base, units, base["armies"]))
	sim.start_battle()
	sim.run(40)
	var top := sim.terrain.height(Vector2(0, -38))
	var on_hill := true
	var at_gate := false
	for g in sim.groups_of(BattleSim.ENEMY):
		on_hill = on_hill and sim.terrain.height(g.anchor) > top - 2.0
		# The causeway climbs to the south gate (0.1.18: rim at about z -12, gate at z -15): someone stands across it.
		if not g.is_ranged() and absf(g.anchor.x) < 4.0 and g.anchor.y > -18.0 and g.anchor.y < -5.0:
			at_gate = true
	check(on_hill, "defenders stay up on the hill while the enemy comes")
	check(at_gate, "a melee group closes the top of the causeway")
	check(not sim.ai.entrances.is_empty(), "it knows where the enemy will come in")


func test_defence_holds_the_fords_on_its_bank() -> void:
	## River Crossing: the melee groups stand square across the ford mouths on their own bank.
	var d := _data()
	var units := {}
	for u: Dictionary in d.rosters["tribal"]:
		units[u["id"]] = u
	var base := GameData.read_json(GameData.DATA_DIR + "/common/maps/river_crossing.json")
	var sim := BattleSim.create(d, BattleSetup.build(base, units, base["armies"]))
	sim.start_battle()
	sim.run(40)
	var t := sim.terrain
	var held := 0
	for f: Dictionary in t.fords:
		for g in sim.groups_of(BattleSim.ENEMY):
			if not g.is_ranged() and absf(g.anchor.x - float(f["x"])) < 4.0 and absf(g.anchor.y - t.river_z) < t.river_hw + 6.0 \
					and t.bank_side(g.anchor) == t.bank_side(Vector2(0, -60)):
				held += 1
				break
	check_eq(held, t.fords.size(), "every ford is held on the defender's bank")


func test_defence_holds_the_main_way_in_when_short() -> void:
	## Too few men for every entrance: hold the busiest one; an enemy inside gets plugged.
	var sim := _duel_sim()
	var d := _data()
	sim.ai = BattleAI.new(BattleSim.ENEMY)
	sim.ai.posture = "defend"
	var g := sim.add_group(BattleSim.ENEMY, d.units["spear_warrior"], Vector2(0, -30), 12)
	var big := sim.add_group(BattleSim.PLAYER, d.units["spear_warrior"], Vector2(-40, 30), 20)
	sim.add_group(BattleSim.PLAYER, d.units["slinger"], Vector2(40, 30), 4)
	sim.start_battle()
	sim.ai.think(sim)
	check_eq(g.ai_role, "hold", "the group holds an entrance")
	var main: Vector2 = sim.ai.entrances[0]["at"]
	check(g.ai_post.distance_to(main) < 8.0, "the one where most enemies come (%s, post %s)" % [main, g.ai_post])
	check(big.alive_count() == 20, "sanity")


func test_starting_formations() -> void:
	var d := _data()
	var base := GameData.read_json(GameData.DATA_DIR + "/common/test_battle.json")
	var units := {}
	for u: Dictionary in d.rosters["tribal"]:
		units[u["id"]] = u
	var army := [{"unit": "spear_warrior", "groups": 4, "size": 6}]
	var spread := {}
	for layout: String in BattleSetup.LAYOUTS:
		var sim := BattleSim.create(d, BattleSetup.build(base, units, [army, army], [layout, "line"]))
		var xs: Array[float] = []
		var zs: Array[float] = []
		for g in sim.groups_of(BattleSim.PLAYER):
			xs.append(g.anchor.x)
			zs.append(g.anchor.y)
		spread[layout] = Vector2(xs.max() - xs.min(), zs.max() - zs.min())
	check(spread["wide"].x > spread["line"].x, "wide is wider than line")
	check(spread["deep"].x < 1.0 and spread["deep"].y > 15.0, "deep is one behind the other")
	check(spread["wings"].x > spread["line"].x, "wings leave the centre open")


func test_enemy_can_be_placed_while_deploying() -> void:
	var sim := BattleSim.create(_data(), GameData.read_json("res://data/common/test_battle.json"))
	var foe := sim.groups_of(BattleSim.ENEMY)[0]
	sim.order_move(foe, Vector2(-30, 20))
	check(foe.waypoints.back().y <= sim.enemy_deploy_line(), "the enemy stays on its own side while deploying")
	sim.order_move(foe, Vector2(-30, -20))
	sim.run(30)
	check(foe.anchor.distance_to(Vector2(-30, -20)) < 2.0, "and goes where it is placed")
	sim.start_battle()
	sim.run(1.5)
	check(foe.ai_post.distance_to(Vector2(-30, -20)) < 3.0 or sim.ai.posture == "attack", "the AI starts from there")


func test_general_advance_keeps_the_line() -> void:
	var sim := _duel_sim()
	var d := _data()
	var a := sim.add_group(BattleSim.PLAYER, d.units["spear_warrior"], Vector2(-12, 40), 6)
	var b := sim.add_group(BattleSim.PLAYER, d.units["spear_warrior"], Vector2(0, 40), 6)
	var c := sim.add_group(BattleSim.PLAYER, d.units["slinger"], Vector2(12, 40), 6)
	sim.add_group(BattleSim.ENEMY, d.units["spear_warrior"], Vector2(0, -60), 6)
	var all: Array[BattleSoldier] = []
	for g in [a, b, c]:
		all.append_array(g.soldiers)
	var gs := sim.regroup(all)
	check_eq(gs.size(), 3, "selecting everything keeps the groups as they are (zé, 2026-12-08)")
	sim.order_advance(gs, Vector2(0, -40))
	check_eq(a.order, "advance", "advance order")
	sim.run(6)
	check(a.anchor.y < 36.0, "they walk forward")
	# Each group takes its own way round the river, but all at the same pace.
	var gone_a := a.anchor.distance_to(Vector2(-12, 40))
	var gone_c := c.anchor.distance_to(Vector2(12, 40))
	check(absf(gone_a - gone_c) < 0.6, "together, at one pace (%.1f vs %.1f m)" % [gone_a, gone_c])
	check(a.anchor.distance_to(Vector2(-12, 40)) < sim.pace(a) * 6.0 * 0.8, "slower than a normal walk")
	sim.order_stop(gs)
	var y := a.anchor.y
	sim.run(2)
	check_eq(a.order, "guard", "stop halts them")
	check(absf(a.anchor.y - y) < 0.2, "and they stay put")


func test_ai_sends_a_party_at_archers_on_high_ground() -> void:
	## José (2026-12-08): the main body goes up the middle, a small party goes for missile troops up the walls.
	var d := _data()
	var units := {}
	for u: Dictionary in d.rosters["tribal"]:
		units[u["id"]] = u
	var base := GameData.read_json(GameData.DATA_DIR + "/common/maps/valley.json")
	var armies := [[{"unit": "spear_warrior", "groups": 2, "size": 10}, {"unit": "slinger", "groups": 1, "size": 8}],
		[{"unit": "spear_warrior", "groups": 4, "size": 10}]]
	var setup := BattleSetup.build(base, units, armies)
	setup["ai_style"] = "aggressive"
	var sim := BattleSim.create(d, setup)
	var sl := sim.groups_of(BattleSim.PLAYER)[2]
	var rim := Vector2(40, 0)
	check(sim.terrain.height(rim) - sim.terrain.height(Vector2(0, 0)) > 6.0, "test spot is up on the rim")
	sim.order_move(sl, rim)
	sim.run(60)
	sim.start_battle()
	sim.run(3)
	var parties := 0
	var main_on_slingers := 0
	for g in sim.groups_of(BattleSim.ENEMY):
		if g.ai_role == "detach":
			parties += 1
			check_eq(g.ai_target_id, sl.id, "the party goes for the slingers")
		elif g.target_group == sl:
			main_on_slingers += 1
	# zé (2026-12-08): the valley walls can't be climbed, so slingers on the rim are out of reach.
	check(not sim.terrain.reachable(Vector2(2, 0), rim), "the rim can't be reached from the floor")
	check_eq(parties, 0, "no party is sent at slingers it can't reach")
	check_eq(main_on_slingers, 0, "the main body does not chase the slingers up the wall")
	check(sl.anchor.distance_to(rim) < 3.0, "but the slingers could be placed up there before the battle")


func test_slopes_have_no_snags() -> void:
	## zé (2026-12-08): men got stuck on little steps on the slopes. Every map: no stray cliff specks,
	## no small ledges shut in by cliffs, and a group climbing the valley wall gets to the top.
	var d := _data()
	for m: Dictionary in GameData.read_json(GameData.DATA_DIR + "/common/battle_maps.json")["maps"]:
		var t := BattleSim.create(d, GameData.read_json(GameData.DATA_DIR + "/" + String(m["file"]))).terrain
		var specks := 0
		for comp: PackedInt32Array in t._components(1):
			if comp.size() < 80:
				specks += 1
		check_eq(specks, 0, "%s: no cliff specks" % m["name"])
		var open := t._components(0)
		var pockets := 0
		for comp: PackedInt32Array in open:
			if comp.size() < 400:
				pockets += 1
		check_eq(pockets, 0, "%s: no shut-in ledges" % m["name"])
	var t2 := BattleSim.create(d, GameData.read_json(GameData.DATA_DIR + "/common/maps/valley.json")).terrain
	check(not t2.reachable(Vector2(3, -15), Vector2(36, -15)), "the valley walls can't be climbed (zé, 2026-12-08)")


func test_line_at_a_cliff_edge_stays_on_top() -> void:
	## zé (2026-12-08): men in a line at the edge of the Hill Fort got stuck at the rim. Slots past the
	## edge are pulled back onto the hilltop, and every man reaches his place.
	var d := _data()
	var base := GameData.read_json(GameData.DATA_DIR + "/common/maps/hill_fort.json")
	base["teams"] = []
	base.erase("deploy_line")
	var sim := BattleSim.create(d, base)
	sim.ai = null
	var t := sim.terrain
	var top := t.height(Vector2(0, -38))
	for spot: Vector2 in [Vector2(18, -38), Vector2(0, -56), Vector2(-16, -30)]:
		var g := sim.add_group(BattleSim.PLAYER, d.units["spear_warrior"], Vector2(0, -38), 12)
		sim.order_move(g, spot)
		sim.run(40)
		var ok := 0
		for s in g.soldiers:
			if s.alive and t.height(s.pos) > top - 1.5 and s.pos.distance_to(g.slots[s]) < 1.0:
				ok += 1
		check_eq(ok, 12, "line at the edge near %s: every man on top and in place" % spot)
		sim.groups.erase(g)


func test_routes_keep_to_the_flat() -> void:
	## zé (2026-12-08): in the valley the AI walked up the steep wall; routes go round on the flat.
	var sim := BattleSim.create(_data(), GameData.read_json(GameData.DATA_DIR + "/common/maps/valley.json"))
	var t := sim.terrain
	var worst := 0.0
	for a: Vector2 in [Vector2(-13, -60), Vector2(1, -26)]:
		var b := Vector2(7.8, 57)
		var prev := a
		for p in t.route(a, b):
			for i in 20:
				worst = maxf(worst, t.slope_at(prev.lerp(p, i / 20.0)))
			prev = p
	check(worst < 1.0, "a route along the valley floor stays off the steep walls (worst slope %.2f)" % worst)


func test_scenarios_start_in_good_order() -> void:
	## 0.1.18: every ready-made scenario loads, on a map from the list, with both armies on open
	## ground and every man where his formation puts him.
	var d := _data()
	var maps := {}
	for m: Dictionary in GameData.read_json(GameData.DATA_DIR + "/common/battle_maps.json")["maps"]:
		maps[m["id"]] = m["file"]
	var list: Array = GameData.read_json(GameData.DATA_DIR + "/common/scenarios.json")["scenarios"]
	check(list.size() >= 5, "several scenarios to try")
	for sc: Dictionary in list:
		check(maps.has(sc["map"]), "%s: its map is on the list" % sc["name"])
		var setup := GameData.read_json(GameData.DATA_DIR + "/" + String(maps[sc["map"]]))
		if sc.get("turned", false):
			setup = BattleSetup.turned(setup)
		setup["teams"] = [{"groups": sc["teams"][0]}, {"groups": sc["teams"][1]}]
		if sc.has("deploy_line"):
			setup["deploy_line"] = sc["deploy_line"]
		var sim := BattleSim.create(d, setup)
		check_eq(sim.groups.size(), sc["teams"][0].size() + sc["teams"][1].size(), "%s: every group is made" % sc["name"])
		var bad: Array[String] = []
		for g in sim.groups:
			var off := 0
			for s in g.soldiers:
				if not sim.terrain.walkable(s.pos) or s.pos.distance_to(g.slots[s]) > 1.5:
					off += 1
			if off > 0 or not sim.terrain.walkable(g.anchor):
				bad.append("%s at %s (%d men off)" % [g.unit["id"], g.anchor, off])
			if g.team == BattleSim.PLAYER:
				check(g.anchor.y >= sim.deploy_line - 0.5, "%s: %s starts behind the deploy line" % [sc["name"], g.unit["id"]])
		check(bad.is_empty(), "%s: all in good order %s" % [sc["name"], bad])


func test_bridge_is_walked_dry() -> void:
	## 0.1.18: a bridge is a narrow deck over deep water, walked at full speed, not waded.
	var sim := BattleSim.create(_data(), GameData.read_json(GameData.DATA_DIR + "/common/maps/old_bridge.json"))
	var t := sim.terrain
	var mid := Vector2(-4, t.river_z)
	check(t.walkable(mid) and t.is_bridge(mid), "the middle of the bridge can be walked")
	check(not t.is_ford(mid) and t.speed_mult(mid) > 0.95 * t.climb_mult(mid), "no wading on the bridge")
	check(t.height(mid) > BattleTerrain.WATER_LEVEL + 0.3, "the deck is above the water")
	check(not t.walkable(mid + Vector2(5, 0)), "beside the bridge is deep water")
	var path := t.route(Vector2(-4, 12), Vector2(-4, -22))
	var prev := Vector2(-4, 12)
	var ok := true
	for p in path:
		ok = ok and t.clear_line(prev, p)
		prev = p
	check(ok and path.back().distance_to(Vector2(-4, -22)) < 1.0, "the route goes straight over the bridge")
	var hut_at := Vector2(38, 14)
	check(not t.walkable(hut_at) and t.is_blocked(hut_at), "huts are solid")


func test_no_standing_in_water_beside_a_bridge() -> void:
	## zé (2026-12-09): men stood in the water next to the end of the bridge. Wherever the water is
	## over the ground, away from a bridge or a ford, nobody can stand.
	var sim := BattleSim.create(_data(), GameData.read_json(GameData.DATA_DIR + "/common/maps/old_bridge.json"))
	var t := sim.terrain
	var wet := 0
	var z := t.river_z - t.river_hw - BattleTerrain.BANK
	while z <= t.river_z + t.river_hw + BattleTerrain.BANK:
		var x := -20.0
		while x <= 12.0:
			var p := Vector2(x, z)
			if t.walkable(p) and not t.is_bridge(p) and t.ground_height(p) < BattleTerrain.WATER_LEVEL - 0.05:
				wet += 1
			x += 0.5
		z += 0.5
	check_eq(wet, 0, "no walkable ground under the water beside the bridge")


func test_attacking_army_marches_toward_the_enemy() -> void:
	## zé (2026-12-09): the attacking AI walked off to its own map corner (a column was placed behind
	## the army's middle, which pulled the middle back each time). It must close in, all together.
	var d := _data()
	var sc: Dictionary = GameData.read_json(GameData.DATA_DIR + "/common/scenarios.json")["scenarios"][0]
	var setup := GameData.read_json(GameData.DATA_DIR + "/common/maps/old_bridge.json")
	setup["teams"] = [{"groups": sc["teams"][0]}, {"groups": sc["teams"][1]}]
	var sim := BattleSim.create(d, setup)
	var start := INF
	for g in sim.groups_of(BattleSim.ENEMY):
		start = minf(start, absf(g.anchor.y - 8.0))
	sim.start_battle()
	sim.run(20)
	var worst := 0.0
	for g in sim.groups_of(BattleSim.ENEMY):
		worst = maxf(worst, absf(g.anchor.y - 8.0))
		check(g.anchor.y > -70.0, "%s stays off the back edge (%s)" % [g.unit["id"], g.anchor])
	check(worst < start + 10.0, "every group has come closer to the enemy (farthest %.0f m, front started %.0f m away)" % [worst, start])


func _bridge_sim() -> BattleSim:
	var setup := GameData.read_json(GameData.DATA_DIR + "/common/maps/old_bridge.json")
	setup["teams"] = []
	setup.erase("deploy_line")
	var sim := BattleSim.create(_data(), setup)
	sim.ai = null
	return sim


func test_line_narrows_over_a_bridge_and_opens_out_after() -> void:
	## 0.1.22 (zé: crowd control like Total War): a wide line squeezes onto the bridge, deeper and
	## narrower, nobody steps in the water, and it opens out to its own width on the far bank.
	var sim := _bridge_sim()
	var d := _data()
	var g := sim.add_group(BattleSim.PLAYER, d.units["spear_warrior"], Vector2(2, 16), 10)
	check_eq(g.files_now(10, 8, 2), 8, "starts eight wide")
	sim.order_move(g, Vector2(-4, -24), Vector2(0, -1))
	var narrowest := 99
	var wet := 0
	for i in 1500:
		sim.step(sim.tick)
		narrowest = mini(narrowest, g.files_now(g.alive_count(), 8, 2))
		for s in g.soldiers:
			if sim.terrain.is_deep(s.pos):
				wet += 1
	check(narrowest <= 3, "narrowed to the bridge (%d wide)" % narrowest)
	check_eq(wet, 0, "nobody in the water")
	check(g.anchor.distance_to(Vector2(-4, -24)) < 1.5, "crossed (at %s)" % g.anchor)
	check_eq(g.squeeze, 0, "opened out again on the far bank")
	for s in g.soldiers:
		check(s.pos.y < -10.5, "every man crossed (%s)" % s.pos)


func test_standing_line_turns_about_on_the_spot() -> void:
	## 0.1.22: told to face the other way, a standing line doesn't wheel round its middle (men running
	## across, the old spin); each man turns where he stands and the back rank is the new front.
	var sim := _duel_sim()
	var g := sim.add_group(BattleSim.PLAYER, _data().units["spear_warrior"], Vector2(-30, 30), 16)
	sim.run(1)
	var before: Dictionary = {}
	for s in g.soldiers:
		before[s] = s.pos
	g.desired_facing = Vector2(0, 1)
	sim.run(3)
	check(g.facing.dot(Vector2(0, 1)) > 0.99, "faces about")
	var far := 0.0
	for s in g.soldiers:
		far = maxf(far, s.pos.distance_to(before[s]))
	check(far < 3.0, "nobody walked across the block (farthest %.1f m)" % far)


func test_group_closes_ranks_after_a_fight() -> void:
	## 0.1.22: once a fight is over the group re-forms where its men stand, facing the nearest foe,
	## instead of walking back to where its line was before.
	var sim := _duel_sim()
	var d := _data()
	var g := sim.add_group(BattleSim.PLAYER, d.units["spear_warrior"], Vector2(-30, 30), 8)
	# Pretend a fight just shoved every man 5 m to the east and ended 3 s ago.
	for s in g.soldiers:
		s.pos += Vector2(5, 0)
	g.last_contact = 0.1
	g.last_hit = 0.1
	sim.time = 3.0
	sim.step(sim.tick)
	check(g.reformed_at > 0.0, "re-formed")
	check(g.anchor.distance_to(Vector2(-25, 30)) < 1.5, "around its men (%s)" % g.anchor)


func test_friendly_groups_sent_to_one_spot_slide_apart() -> void:
	## 0.1.22: two groups ordered to the same place don't stand inside each other.
	var sim := _duel_sim()
	var d := _data()
	var a := sim.add_group(BattleSim.PLAYER, d.units["spear_warrior"], Vector2(-36, 30), 8)
	var b := sim.add_group(BattleSim.PLAYER, d.units["spear_warrior"], Vector2(-24, 30), 8)
	sim.order_move(a, Vector2(-30, 30), Vector2(0, -1))
	sim.order_move(b, Vector2(-30, 30), Vector2(0, -1))
	sim.run(14)
	var mixed := 0
	for s in a.soldiers:
		for o in b.soldiers:
			if s.pos.distance_to(o.pos) < 0.8:
				mixed += 1
	check(a.anchor.distance_to(b.anchor) > 8.0, "the two lines stand apart (%.1f m)" % a.anchor.distance_to(b.anchor))
	check_eq(mixed, 0, "no man stands inside another group")


func test_encircle_surrounds_the_enemy() -> void:
	## zé 0.1.23: Encircle spreads the men round the enemy group, close, and strikes it from all sides.
	var sim := _duel_sim()
	sim.phase = "battle"
	var d := _data()
	var g := sim.add_group(BattleSim.PLAYER, d.units["spear_warrior"], Vector2(0, 26), 16)
	var foe := sim.add_group(BattleSim.ENEMY, d.units["spear_warrior"], Vector2(0, 10), 6)
	foe.facing = Vector2(0, 1)
	sim.order_hold(foe)
	foe.morale = 100000.0
	sim.order_encircle(g, foe)
	var hit_side := false
	var sides := 0
	for i in int(20.0 / sim.tick):
		sim.step(sim.tick)
		if not foe.can_fight():
			break
		hit_side = hit_side or sim.is_flanked(foe)
		var c := foe.centroid()
		var quadrants := {}
		for s in g.soldiers:
			if s.on_field() and s.pos.distance_to(c) < 7.0:
				quadrants[int(floor(((s.pos - c).angle() + PI) / (PI / 2.0))) % 4] = true
		sides = maxi(sides, quadrants.size())
	check(hit_side, "the enemy was struck from the side or behind")
	check(sides >= 3, "men stand round it on at least three sides (%d)" % sides)


func test_fall_back_runs_twelve_metres() -> void:
	var sim := _duel_sim()
	sim.phase = "battle"
	var d := _data()
	var g := sim.add_group(BattleSim.PLAYER, d.units["spear_warrior"], Vector2(0, 20), 8)
	sim.add_group(BattleSim.ENEMY, d.units["spear_warrior"], Vector2(0, -10), 8)
	var start := g.anchor
	sim.order_fall_back(g)
	sim.run(8)
	check(absf(g.anchor.distance_to(start) - 12.0) < 1.5, "12 m back (%.1f)" % g.anchor.distance_to(start))
	check(g.anchor.y > start.y, "away from the enemy")


func test_idle_melee_waits_until_three_metres() -> void:
	## zé 0.1.23: with no orders, melee men go only for enemies within 3 m.
	var sim := _duel_sim()
	sim.phase = "battle"
	var d := _data()
	var g := sim.add_group(BattleSim.PLAYER, d.units["spear_warrior"], Vector2(0, 20), 6)
	sim.order_guard(g)
	var foe := sim.add_group(BattleSim.ENEMY, d.units["spear_warrior"], Vector2(0, 12), 6)
	sim.order_hold(foe)
	sim.run(3)
	check_eq(g.order, "guard", "an enemy 8 m away is left alone")
	sim.order_move(foe, Vector2(0, 17.5))
	sim.run(6)
	check(g.order == "attack" or g.last_contact > 0.0, "an enemy within 3 m is fought (%s)" % g.order)


func test_winding_river_and_out_of_reach_rims() -> void:
	## 0.1.24 (zé's simulator maps): a river can bend and its bridge follows it; on Vale Defense the
	## high ground above the cliffs can't be reached, not even by placing troops while deploying.
	var d := _data()
	var t := BattleSim.create(d, GameData.read_json(GameData.DATA_DIR + "/common/maps/first_blood.json")).terrain
	check(absf(t.river_center(-60) - (-4.0)) < 0.01 and absf(t.river_center(32) - 6.0) < 0.01, "the river passes through its points")
	var deck := Vector2(30, t.river_center(30))
	check(t.is_bridge(deck) and t.walkable(deck), "the bridge sits on the bent river")
	check(t.is_deep(Vector2(-40, t.river_center(-40))) and not t.walkable(Vector2(-40, t.river_center(-40))), "the water is deep where it bends away")
	check(t.walkable(Vector2(-40, t.river_center(-40) + 8)), "dry ground beside the bend")
	var base := GameData.read_json(GameData.DATA_DIR + "/common/maps/vale_defense.json")
	base["teams"] = []
	var sim := BattleSim.create(d, base)
	sim.ai = null
	check(not sim.rim_deploy, "Vale Defense forbids placing troops on the rim")
	var g := sim.add_group(BattleSim.PLAYER, d.units["slinger"], Vector2(-8, 30), 8)
	var rim := Vector2(30, 30)
	check(sim.terrain.walkable(rim) and not sim.terrain.reachable(g.anchor, rim), "the rim is ground nobody can walk to")
	sim.order_move(g, rim)
	check(g.anchor.distance_to(rim) > 10.0, "a group sent to the rim while deploying is not put there")


func test_shield_wall_fights_in_place() -> void:
	## 0.1.26 fix (zé: charges against a shield wall): an enemy reaching a shield wall no longer
	## sends it to attack, which broke the wall on the first contact.
	var sim := _duel_sim()
	sim.phase = "battle"
	var d := _data()
	var wall := sim.add_group(BattleSim.PLAYER, d.units["spear_warrior"], Vector2(0, 20), 8)
	sim.use_ability(wall, "shield_wall")
	var foe := sim.add_group(BattleSim.ENEMY, d.units["spear_warrior"], Vector2(0, 14), 8)
	sim.order_attack(foe, wall)
	sim.run(7)
	check(wall.last_contact > 0.0, "the groups met")
	check(wall.shield_wall, "the wall still stands after the enemy reached it (order %s)" % wall.order)


func test_melee_breaks_up_then_reforms() -> void:
	## 0.1.26 (zé, Bad North): after contact a melee group fights loose, man against man, and goes
	## back to its places once no foe is near. Hold keeps the line.
	var sim := _duel_sim()
	sim.phase = "battle"
	var d := _data()
	var g := sim.add_group(BattleSim.PLAYER, d.units["spear_warrior"], Vector2(0, 20), 6)
	var foe := sim.add_group(BattleSim.ENEMY, d.units["spear_warrior"], Vector2(0, 10), 6)
	sim.order_attack(g, foe)
	var loose := false
	for i in 300:
		sim.step(sim.tick)
		loose = loose or sim.is_brawling(g)
	check(loose, "the group fights loose after contact")
	sim.order_defend(g)
	check(not sim.is_brawling(g), "Hold calls the men back to the line")
	var held := sim.add_group(BattleSim.PLAYER, d.units["spear_warrior"], Vector2(20, 20), 6)
	sim.use_ability(held, "shield_wall")
	held.last_contact = sim.time
	check(not sim.is_brawling(held), "a shield wall never fights loose")


func test_ai_does_not_flee_at_the_start() -> void:
	## 0.1.26 fix (zé): a much bigger enemy army made the AI leave the field as the battle began.
	var sim := _duel_sim()
	sim.phase = "battle"
	var d := _data()
	for i in 4:
		sim.add_group(BattleSim.PLAYER, d.units["slinger"], Vector2(-15 + i * 10, 30), 10)
	sim.add_group(BattleSim.ENEMY, d.units["spear_warrior"], Vector2(0, -20), 6)
	var ai := BattleAI.new(BattleSim.ENEMY)
	ai.think(sim)
	check(not ai.fleeing, "6 men against 40 still fight")
	for g in sim.groups_of(BattleSim.ENEMY):
		check(g.order != "retreat", "no group runs off")


func test_difficulty_weakens_the_enemy() -> void:
	var setup := _empty_setup()
	setup["difficulty"] = "easier"
	var sim := BattleSim.create(_data(), setup)
	check(absf(sim.team_strength[BattleSim.ENEMY] - 0.8) < 0.001, "AI a bit weaker: 80%% (%.2f)" % sim.team_strength[BattleSim.ENEMY])
	check_eq(sim.team_strength[BattleSim.PLAYER], 1.0, "your army as its stats say")
