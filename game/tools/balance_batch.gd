extends SceneTree
## Balance batch (zé asked for it, 2026-12-09): AI against AI, headless, many seeds.
## Both armies are run by BattleAI, one attacking and one defending, so the numbers show how the
## rules treat an attacker and a defender, not how well someone plays.
##
## godot --headless --path game -s res://tools/balance_batch.gd -- <suite> <seeds> [max_seconds] [filter]
##   suite: open (mirror armies on open ground, roles swapped every other seed), scenarios (the
##   built-in scenarios as they are), maps (mirror armies on every sandbox map), all.
##   maps: every map twice, the south attacking and then the north.
## Prints one line per case: attacker wins / defender wins / draws, mean length, losses, and the
## crowd numbers (men overlapping, men far from their place while not fighting, men ever in deep water).

const ARMIES := {
	"spears": [{"unit": "spear_warrior", "groups": 3, "size": 10}],
	"mixed": [{"unit": "spear_warrior", "groups": 3, "size": 10}, {"unit": "slinger", "groups": 1, "size": 8},
		{"unit": "hunter", "groups": 1, "size": 8}],
	"bronze": [{"unit": "bronze_spearman", "groups": 2, "size": 10, "era": "bronze"},
		{"unit": "axeman", "groups": 1, "size": 10, "era": "bronze"}, {"unit": "archer", "groups": 1, "size": 8, "era": "bronze"}],
}

var data: GameData
var max_seconds := 300.0
## Rules tried without editing the data: "key=value,ability.key=value" (5th argument).
var rules: Dictionary = {}


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var suite := String(args[0]) if args.size() > 0 else "open"
	var seeds := int(args[1]) if args.size() > 1 else 10
	if args.size() > 2:
		max_seconds = float(args[2])
	var filter := String(args[3]) if args.size() > 3 else ""
	data = GameData.load_all()
	rules = BattleSim.load_rules()
	if args.size() > 4 and String(args[4]) != "":
		for kv in String(args[4]).split(","):
			var parts := kv.split("=")
			var key := parts[0]
			if key.contains("."):
				var ab := key.split(".")
				data.abilities[ab[0]][ab[1]] = float(parts[1])
			else:
				rules[key] = float(parts[1])
		print("overrides: ", args[4])
	print("== balance batch: %s, %d seeds ==" % [suite, seeds])
	if suite in ["open", "all"]:
		var flat := {"map": {"size": 120}, "spawn": {"player": {"x": 0, "z": 40, "width": 40}, "enemy": {"x": 0, "z": -40, "width": 40}}}
		for army: String in ARMIES:
			if filter == "" or army.contains(filter):
				_case("flat/" + army, flat, [ARMIES[army], ARMIES[army]], seeds, -1)
	if suite in ["duel", "all"]:
		# The rules alone: one army stands where it was put (guard, as the player's groups do after a
		# move), the AI army walks in and attacks it. No defending AI decisions involved.
		var flat := {"map": {"size": 120}, "spawn": {"player": {"x": 0, "z": 30, "width": 40}, "enemy": {"x": 0, "z": -30, "width": 40}}}
		for army: String in ARMIES:
			if filter == "" or army.contains(filter) or filter.begins_with("duel"):
				_case("duel/" + army, flat, [ARMIES[army], ARMIES[army]], seeds, -1, "guard")
				_case("duel-H/" + army, flat, [ARMIES[army], ARMIES[army]], seeds, -1, "defend")
	if suite in ["maps", "all"]:
		var maps: Dictionary = GameData.read_json(GameData.DATA_DIR + "/common/battle_maps.json")
		for m: Dictionary in maps["maps"]:
			if filter != "" and not String(m["id"]).contains(filter):
				continue
			var base := GameData.read_json(GameData.DATA_DIR + "/" + String(m["file"]))
			# Each side attacks in turn: the player's (south), then the enemy's. The attackers of a fort
			# bring a battering ram, and the fort is always the defender's (0.2.4).
			for att in 2:
				var ground := base
				var armies: Array = [ARMIES["mixed"], ARMIES["mixed"]]
				if base["map"].has("ramparts"):
					if att == 1:
						ground = BattleSetup.turned(base)
					armies[att] = [{"unit": "battering_ram", "groups": 1, "size": 8}] + ARMIES["mixed"]
				_case("map/%s/%s attacks" % [m["id"], "south" if att == 0 else "north"], ground, armies, seeds, att)
	if suite in ["scenarios", "all"]:
		var sc: Dictionary = GameData.read_json(GameData.DATA_DIR + "/common/scenarios.json")
		var maps: Dictionary = GameData.read_json(GameData.DATA_DIR + "/common/battle_maps.json")
		for s: Dictionary in sc["scenarios"]:
			if filter != "" and not String(s["id"]).contains(filter):
				continue
			var file := ""
			for m: Dictionary in maps["maps"]:
				if m["id"] == s["map"]:
					file = String(m["file"])
			var base := GameData.read_json(GameData.DATA_DIR + "/" + file)
			if s.get("turned", false):
				base = BattleSetup.turned(base)
			base["teams"] = [{"groups": s["teams"][0]}, {"groups": s["teams"][1]}]
			var att := 1 if String(s.get("attacker", "enemy")) == "enemy" else 0
			_case("scenario/" + String(s["id"]), base, [], seeds, att)
	quit(0)


func _case(label: String, base: Dictionary, armies: Array, seeds: int, attacker: int, stand := "") -> void:
	var tally := {"att": 0, "def": 0, "draw": 0}
	var length := 0.0
	var lost := [0.0, 0.0]
	var overlap := 0.0
	var astray := 0.0
	var wet := 0
	var t0 := Time.get_ticks_msec()
	for i in seeds:
		var setup := base.duplicate(true)
		setup["seed"] = 1000 + i * 7919
		setup.erase("deploy_line")
		if not armies.is_empty():
			setup = BattleSetup.build(setup, data.units, armies, ["line", "line"])
		var att := attacker if attacker >= 0 else i % 2
		var r := _fight(setup, att, stand)
		tally[r["winner"]] += 1
		length += float(r["time"])
		lost[0] += float(r["lost_att"])
		lost[1] += float(r["lost_def"])
		overlap += float(r["overlap"])
		astray += float(r["astray"])
		wet += int(r["wet"])
	var n := float(seeds)
	print("%-34s att %3d%%  def %3d%%  draw %3d%%  | %4.0fs  lost att %4.1f def %4.1f | overlap %.2f astray %.2f wet %d  (%.0fs)" % [
		label, 100.0 * tally["att"] / n, 100.0 * tally["def"] / n, 100.0 * tally["draw"] / n, length / n,
		lost[0] / n, lost[1] / n, overlap / n, astray / n, wet, (Time.get_ticks_msec() - t0) / 1000.0])


func _fight(setup: Dictionary, att: int, stand := "") -> Dictionary:
	var def := 1 - att
	setup["enemy_posture"] = "attack" if att == 1 else "defend"
	setup["ai_style"] = "balanced"
	var sim := BattleSim.create(data, setup, rules)
	var other := BattleAI.new(0)
	other.posture = "attack" if att == 0 else "defend"
	other.style = "balanced"
	if stand != "":
		# The defender takes no decisions: its groups stand in guard (or H, defend) where they are.
		if att == 0:
			other.posture = "attack"
			sim.ai = null
		else:
			other = null
		for g in sim.groups:
			if g.team == def and stand == "defend" and not g.is_ranged():
				sim.order_defend(g)
	var start := [0, 0]
	for g in sim.groups:
		start[g.team] += g.alive_count()
	var samples := 0
	var overlap := 0.0
	var astray := 0.0
	var wet := {}
	var next_sample := 1.0
	while sim.result == "" and sim.time < max_seconds:
		if other != null:
			other.update(sim)
		sim.step(sim.tick)
		if sim.time >= next_sample:
			next_sample += 1.0
			samples += 1
			var m := _crowd(sim)
			overlap += m[0]
			astray += m[1]
			for s: BattleSoldier in m[2]:
				wet[s] = true
	var winner := "draw"
	if sim.result == "victory":
		winner = "att" if att == 0 else "def"
	elif sim.result == "defeat":
		winner = "att" if att == 1 else "def"
	elif sim.result == "":
		# Out of time: whoever kept more of his army.
		var left := [0, 0]
		for g in sim.groups:
			if g.can_fight():
				left[g.team] += g.alive_count()
		var share := [left[0] / maxf(1.0, start[0]), left[1] / maxf(1.0, start[1])]
		if absf(share[0] - share[1]) > 0.1:
			winner = "att" if (share[att] > share[def]) else "def"
	var now := [0, 0]
	for g in sim.groups:
		now[g.team] += g.survivors()
	return {"winner": winner, "time": sim.time, "lost_att": start[att] - now[att], "lost_def": start[def] - now[def],
		"overlap": overlap / maxf(1, samples), "astray": astray / maxf(1, samples), "wet": wet.size()}


func _crowd(sim: BattleSim) -> Array:
	## Per sample: pairs of friends standing inside each other (closer than 0.6 m) per 100 men; share of
	## men more than 4 m from their place in a group that is not fighting; men in deep water.
	var men: Array[BattleSoldier] = []
	var far := 0
	var calm := 0
	var deep: Array[BattleSoldier] = []
	for g in sim.groups:
		if not g.on_field():
			continue
		var quiet := sim.time - g.last_contact > 3.0 and sim.time - g.last_hit > 3.0
		for s in g.soldiers:
			if not s.on_field():
				continue
			men.append(s)
			if sim.terrain.is_deep(s.pos):
				deep.append(s)
			if quiet and g.slots.has(s):
				calm += 1
				if s.pos.distance_to(g.slots[s]) > 4.0:
					far += 1
	var pairs := 0
	for i in men.size():
		for j in range(i + 1, men.size()):
			if men[i].team == men[j].team and men[i].pos.distance_squared_to(men[j].pos) < 0.36:
				pairs += 1
	return [100.0 * pairs / maxf(1, men.size()), float(far) / maxf(1, calm), deep]
