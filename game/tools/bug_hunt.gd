extends SceneTree
## Bug hunt (zé, 2026-12-24): battles made up at random, watched for things that must never happen: men
## stuck, in walls or in deep water, through a shut gate, groups that never get where they are going,
## battles that stop, men miscounted. Each battle has a number and always plays out the same.
##
## godot --headless --path game -s res://tools/bug_hunt.gd -- <first> <count> [map] [log]
##   map: only this one; log: a line every 10 s with what every group does (to look into one battle).
## The player's side is the AI, or a restless player who gives random orders. One line per finding:
##   BUG <kind> #<battle> <map> <t> s: <what>

const MAPS := ["first_blood", "vale_defense", "over_the_river", "war", "siege", "siege", "siege", "river_crossing", "hill_fort", "valley", "farmstead", "old_bridge", "outskirts", "red_village"]
const TRIBAL := ["spear_warrior", "spear_warrior", "spear_warrior", "slinger", "hunter"]
const BRONZE := ["bronze_spearman", "axeman", "archer", "chariot"]
const MAX_S := 300.0

var data: GameData
var maps := {}
var log_on := false
var found := {}
var _said := {}


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var first := int(args[0]) if args.size() > 0 else 0
	var count := int(args[1]) if args.size() > 1 else 20
	var only := String(args[2]) if args.size() > 2 and args[2] != "all" else ""
	log_on = args.size() > 3
	data = GameData.load_all()
	var ends := {}
	var t0 := Time.get_ticks_msec()
	for i in range(first, first + count):
		var r := _battle(i, only)
		ends[r] = int(ends.get(r, 0)) + 1
	print("HUNT %d-%d %s: %s, found %s (%.0f s)" % [first, first + count - 1, only, str(ends), str(found), (Time.get_ticks_msec() - t0) / 1000.0])
	quit()


func _make(n: int, only: String, dice: RandomNumberGenerator) -> Dictionary:
	var id: String = only if only != "" else MAPS[dice.randi() % MAPS.size()]
	if not maps.has(id):
		maps[id] = GameData.read_json("res://data/common/maps/%s.json" % id)
	var setup: Dictionary = (maps[id] as Dictionary).duplicate(true)
	var fort := id == "siege"
	var enemy_attacks := dice.randf() < 0.5
	if fort and enemy_attacks:
		setup = BattleSetup.turned(setup)
	var armies: Array = [[], []]
	var bronze := dice.randf() < 0.25
	for team in 2:
		var melee := 0
		for k in dice.randi_range(1, 8):
			var pool: Array = BRONZE if bronze and dice.randf() < 0.7 else TRIBAL
			var unit: String = pool[dice.randi() % pool.size()]
			if not data.units.has(unit):
				unit = "spear_warrior"
			armies[team].append({"unit": unit, "groups": 1, "size": dice.randi_range(3, 14)})
			melee += 1
		if fort and dice.randf() < 0.8 and team == (1 if enemy_attacks else 0):
			armies[team].push_front({"unit": "battering_ram", "groups": 1, "size": 8})
	setup = BattleSetup.build(setup, data.units, armies, [["line", "column"][dice.randi() % 2], "line"])
	setup["map_id"] = id
	setup["seed"] = n + 1
	setup["enemy_posture"] = "attack" if enemy_attacks else "defend"
	setup["ai_style"] = ["balanced", "balanced", "aggressive", "cautious", "flanking"][dice.randi() % 5]
	setup.erase("deploy_line")
	return setup


func _battle(n: int, only: String) -> String:
	var dice := RandomNumberGenerator.new()
	dice.seed = 77003 * (n + 1)
	var setup := _make(n, only, dice)
	var restless := dice.randf() < 0.5
	var name := "#%d %s%s" % [n, setup["map_id"], " restless" if restless else ""]
	print("START %s %s %s" % [name, setup["enemy_posture"], setup["ai_style"]])
	_said.clear()
	var sim := BattleSim.create(data, setup)
	var mine := BattleAI.new(BattleSim.PLAYER)
	mine.posture = "attack" if setup["enemy_posture"] == "defend" else "defend"
	var men: Array[BattleSoldier] = []
	for g in sim.groups:
		men.append_array(g.soldiers)
	var watch := {}
	var quiet := 0.0
	var hurt := -1.0
	var next := 1.0
	var order_at := 2.0
	while sim.result == "" and sim.time < MAX_S:
		if not restless:
			mine.update(sim)
		elif sim.time > order_at:
			order_at = sim.time + dice.randf_range(0.5, 8.0)
			_random_order(sim, dice)
		sim.step(sim.tick)
		sim.events.clear()
		if sim.time >= next:
			next += 1.0
			var hp := 0.0
			for s in men:
				hp += s.hp
			for g in sim.terrain.gates:
				hp += float(g["hp"])
			quiet = 0.0 if hp != hurt else quiet + 1.0
			hurt = hp
			if quiet >= 90.0 and not restless:
				_bug("standoff", name, sim, "nobody hurt for 90 s: " + _who(sim))
				return "standoff"
			_check(sim, men, watch, name)
			if log_on and int(sim.time) % 10 == 0:
				print("  %3.0f s lost %s gate %s | %s" % [sim.time, str(sim.losses), str(sim.terrain.gates[0]["hp"]) if not sim.terrain.gates.is_empty() else "-", _who(sim)])
	if sim.result == "":
		# (a long battle still being fought at the time limit is no bug)
		if not restless and quiet >= 30.0:
			_bug("endless", name, sim, _who(sim))
		return "time"
	return sim.result


static func _who(sim: BattleSim) -> String:
	var line := ""
	for g in sim.groups:
		if g.on_field():
			var c := g.centroid()
			line += "%d:%d%s%d %s/%s %.0f,%.0f  " % [g.id, g.team, String(g.unit["id"]).left(3), g.alive_count(), g.order, g.ai_state, c.x, c.y]
	return line


func _bug(kind: String, name: String, sim: BattleSim, what: String) -> void:
	found[kind] = int(found.get(kind, 0)) + 1
	_said[kind] = int(_said.get(kind, 0)) + 1
	if _said[kind] <= 3 or log_on:
		print("BUG %s %s %.0f s: %s" % [kind, name, sim.time, what])


func _check(sim: BattleSim, men: Array[BattleSoldier], watch: Dictionary, name: String) -> void:
	var t := sim.terrain
	var alive := 0
	for s in men:
		if s.alive:
			alive += 1
		if not s.on_field():
			continue
		var g := s.group
		var w: Dictionary = watch.get_or_add(s, {"off": 0, "still": 0, "at": s.pos, "part": -1, "told": {}})
		if not s.pos.is_finite() or not s.vel.is_finite():
			_once(w, "nan", name, sim, _man(s))
			continue
		# In a wall, a cliff, a hut or deep water.
		w["off"] = 0 if t.walkable(s.pos) else int(w["off"]) + 1
		if w["off"] >= 4:
			_once(w, "off_ground", name, sim, _man(s) + (" deep" if t.is_deep(s.pos) else " cliff" if t.is_cliff(s.pos) else " wall"))
		# Through a wall or a shut gate.
		if not t.gates.is_empty() and t.gate_distance(0, s.pos) > 4.0:
			var part := 1 if t.is_inside(s.pos) else 0
			if w["part"] >= 0 and part != w["part"] and not w.get("open", false) and sim.gate_shut(0):
				_once(w, "through_wall", name, sim, _man(s) + (" now inside" if part == 1 else " now outside"))
			w["part"] = part
			w["open"] = not sim.gate_shut(0)
		# Wants to be elsewhere, is not fighting and gets nowhere.
		var place: Vector2 = g.slots.get(s, s.pos)
		var busy := sim.time - g.last_contact < 6.0 or sim.time - g.last_hit < 6.0
		if s.pos.distance_to(w["at"]) > 1.0 or s.pos.distance_to(place) < 4.0 or busy:
			w["at"] = s.pos
			w["still"] = 0
		else:
			w["still"] = int(w["still"]) + 1
			if w["still"] == 15:
				_once(w, "stuck_man", name, sim, _man(s) + " place %.0f,%.0f" % [place.x, place.y])
	for g in sim.groups:
		if g.state != "ready":
			continue
		if not is_finite(g.morale) or g.morale > g.max_morale + 0.01:
			_once(watch.get_or_add(g, {"told": {}}), "morale", name, sim, str(g.morale))
		var w: Dictionary = watch.get_or_add(g, {"told": {}})
		var going: bool = g.order in ["move", "attack", "breach", "flank", "encircle", "advance", "form", "retreat"]
		var at := g.centroid()
		var shooting := g.is_ranged() and g.target_group != null and at.distance_to(g.target_group.centroid()) < float(g.unit.get("range", 20)) + 6.0
		var barred := g.target_group != null and (not t.reachable(g.anchor, g.target_group.centroid()) and (t.gates.is_empty() or t.is_inside(g.anchor)))
		if not going or shooting or barred or at.distance_to(w.get("at", Vector2.INF)) > 1.5 or sim.time - g.last_contact < 6.0 \
				or (g.order == "breach" and at.distance_to(sim.breach_spot(g, g.gate)) < 8.0 + sqrt(g.alive_count())) or w.get("order", "") != g.order:
			w["at"] = at
			w["order"] = g.order
			w["still"] = 0
		else:
			w["still"] = int(w["still"]) + 1
			if w["still"] == 20:
				_once(w, "stuck_group", name, sim, "%d %s%d %s/%s at %.0f,%.0f to %s" % [g.id, g.unit["id"], g.alive_count(), g.order, g.ai_state, at.x, at.y, str(g.waypoints.back()) if not g.waypoints.is_empty() else "-"])
	if alive + sim.losses[0] + sim.losses[1] != men.size():
		_bug("count", name, sim, "%d alive, lost %s of %d" % [alive, str(sim.losses), men.size()])


func _once(w: Dictionary, kind: String, name: String, sim: BattleSim, what: String) -> void:
	if not w["told"].has(kind):
		w["told"][kind] = true
		_bug(kind, name, sim, what)


static func _man(s: BattleSoldier) -> String:
	var g := s.group
	return "man of %d %s%d %s/%s at %.1f,%.1f" % [g.id, g.unit["id"], g.alive_count(), g.order, g.ai_state, s.pos.x, s.pos.y]


func _random_order(sim: BattleSim, dice: RandomNumberGenerator) -> void:
	## Whatever a player can click, in any order.
	var ours: Array[BattleGroup] = []
	var foes: Array[BattleGroup] = []
	for g in sim.groups:
		if g.can_fight():
			(ours if g.team == BattleSim.PLAYER else foes).append(g)
	if ours.is_empty() or foes.is_empty():
		return
	var g := ours[dice.randi() % ours.size()]
	var foe := foes[dice.randi() % foes.size()]
	var h := sim.terrain.half()
	var spot := Vector2(dice.randf_range(-h, h), dice.randf_range(-h, h))
	if dice.randf() < 0.5:
		spot = foe.centroid() + Vector2(dice.randf_range(-15, 15), dice.randf_range(-15, 15))
	var few: Array[BattleGroup] = []
	for x in ours:
		if x == g or dice.randf() < 0.3:
			few.append(x)
	match dice.randi() % 16:
		0, 1, 2:
			sim.order_move(g, spot)
		3, 4, 5:
			sim.order_attack(g, foe)
		6:
			sim.order_encircle(g, foe)
		7:
			sim.order_defend(g)
		8:
			sim.order_fall_back(g)
		9:
			sim.split_group(g)
		10:
			sim.join_groups(few)
		11:
			sim.order_formation(few, spot, spot + Vector2.from_angle(dice.randf() * TAU) * dice.randf_range(3, 25), ["line", "column"][dice.randi() % 2], foe.centroid())
		12:
			for a in sim.abilities_of(g):
				if sim.use_ability(g, a["id"], foe):
					break
		13:
			if not sim.terrain.gates.is_empty():
				if sim.work_gate(BattleSim.PLAYER, 0) != "":
					sim.order_breach(g, 0)
		14:
			sim.order_stop(few)
		15:
			var some: Array[BattleSoldier] = []
			for s in g.soldiers:
				if s.on_field() and dice.randf() < 0.5:
					some.append(s)
			sim.regroup(some)
