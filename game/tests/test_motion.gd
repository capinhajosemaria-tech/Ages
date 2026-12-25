extends TestCase
## How the men of a battle move (ManMotion, Missiles): only looks, but each movement must come at its moment.


func _soldier() -> Dictionary:
	## One man of a real battle, with his group.
	var sc: Dictionary = GameData.read_json("res://data/common/scenarios.json")["scenarios"][0]
	var sim := BattleSim.create(GameData.load_all(), GameData.read_json("res://data/common/test_battle.json"))
	check(not sc.is_empty(), "there are scenarios")
	var s: BattleSoldier = sim.groups[0].soldiers[0]
	s.prev_pos = s.pos
	return {"sim": sim, "s": s}


func _arm(c: Color) -> float:
	return c.b


func test_a_man_draws_back_before_he_strikes() -> void:
	var d := _soldier()
	var s: BattleSoldier = d["s"]
	var foe: BattleSoldier = d["sim"].groups_of(BattleSim.ENEMY)[0].soldiers[0]
	s.foe_ref = weakref(foe)
	var body := ManMotion.new("spear_warrior", s.facing)
	s.swing = 3.0
	s.cooldown = 1.0
	check_eq(_arm(body.update(s, 0.05, 0.05, 0.05, false)), 0.0, "far from the next blow his arm rests")
	s.cooldown = 0.2
	var arm := 0.0
	for i in 5:
		arm = _arm(body.update(s, 0.05, 0.05, 0.05, false))
	check(arm > 1.5 and arm < 2.0, "he has drawn back (%.2f)" % arm)
	s.swing = 0.0
	arm = _arm(body.update(s, 0.05, 0.05, 0.05, false))
	check(arm > 0.0 and arm < 0.1, "the blow is seen at the moment it lands (%.2f)" % arm)


func test_a_man_falls_away_from_the_blow() -> void:
	var d := _soldier()
	var s: BattleSoldier = d["s"]
	s.alive = false
	for i in 20:
		var front := ManMotion.new("spear_warrior", s.facing)
		front.killed(s, s.pos + s.facing)
		check(front.way_down != 1, "struck in front he never falls on his face")
		var behind := ManMotion.new("spear_warrior", s.facing)
		behind.killed(s, s.pos - s.facing)
		check(behind.way_down != 0, "struck from behind he never falls on his back")
	var body := ManMotion.new("spear_warrior", s.facing)
	for i in 40:
		body.update(s, 0.05, 0.05, 0.05, false)
	check(body.lies() and is_equal_approx(body.down, 1.0), "and lies still")


func test_the_winners_cheer_and_nobody_else() -> void:
	var d := _soldier()
	var s: BattleSoldier = d["s"]
	var winner := ManMotion.new("hunter", s.facing)
	var other := ManMotion.new("hunter", s.facing)
	for i in 60:
		winner.update(s, 0.05, 0.05, 0.05, true)
		other.update(s, 0.05, 0.05, 0.05, false)
	check(_arm(winner.update(s, 0.05, 0.05, 0.05, true)) > 2.5, "arms up")
	check(_arm(other.update(s, 0.05, 0.05, 0.05, false)) < 2.0, "arms down")


func test_a_paused_battle_stands_still() -> void:
	var d := _soldier()
	var s: BattleSoldier = d["s"]
	s.prev_pos = s.pos - Vector2(0.15, 0)
	var body := ManMotion.new("spear_warrior", s.facing)
	for i in 10:
		body.update(s, 0.05, 0.05, 0.05, false)
	body.turn = atan2(-s.facing.x, -s.facing.y)
	var was := body.update(s, 0.05, 0.05, 0.0, false)
	check_eq(body.update(s, 0.05, 0.05, 0.0, false), was, "nothing moves while the clock stands")


func test_missiles_fly_and_land() -> void:
	var m := Missiles.new()
	for i in 70:
		m.shoot({"unit": "slinger" if i % 2 == 0 else "hunter", "from": Vector3.ZERO, "to": Vector3(20, 0, 0), "flight": 1.0})
	# Straight up: it has no side to turn to, and must not break the drawing.
	m.shoot({"unit": "hunter", "from": Vector3.ZERO, "to": Vector3(0, 9, 0), "flight": 1.0})
	check_eq(m.fly(0.5).size(), 0, "all in the air")
	check_eq(m.flying.size(), 71, "none lost")
	check_eq(m.fly(0.6).size(), 71, "all come down")
	check_eq(m.flying.size(), 0, "and are gone")
	m.free()
