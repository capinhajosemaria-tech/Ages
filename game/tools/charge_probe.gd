extends SceneTree
## Charge probe (zé 0.1.25 bug: three spear groups charged one shield wall in turn and all died).
## One player spear group stands (shield wall or not); enemy spear groups charge it, in turn or all
## at once, with the Charge ability or a plain attack. Prints losses per case, many seeds.
## godot --headless --path game -s res://tools/charge_probe.gd -- [seeds] [size] [key=value,ability.key=value]

var data: GameData
var rules: Dictionary
var swap_teams := false


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var seeds := int(args[0]) if args.size() > 0 else 6
	var size := int(args[1]) if args.size() > 1 else 12
	data = GameData.load_all()
	rules = BattleSim.load_rules()
	if args.size() > 2 and String(args[2]) != "":
		for kv in String(args[2]).split(","):
			var p := kv.split("=")
			if p[0].contains("."):
				var ab := p[0].split(".")
				data.abilities[ab[0]][ab[1]] = float(p[1])
			else:
				rules[p[0]] = float(p[1])
	swap_teams = args.size() > 3 and args[3] == "swap"
	for wall in [true, false]:
		for charge in [true, false]:
			for together in [false, true]:
				var dl := 0.0
				var al := 0.0
				var t := 0.0
				var dwin := 0
				for i in seeds:
					var r := _fight(i + 1, size, wall, charge, together)
					dl += r[0]
					al += r[1]
					t += r[2]
					dwin += int(r[3])
				print("%-11s %-7s %-9s | defender lost %4.1f of %d  attackers lost %4.1f of %d  | def wins %d/%d  %.0fs" % [
					"shield wall" if wall else "guard", "charge" if charge else "attack", "together" if together else "in turn",
					dl / seeds, size, al / seeds, size * 3, dwin, seeds, t / seeds])
	quit()


func _fight(seed: int, size: int, wall: bool, charge: bool, together: bool) -> Array:
	var swap := swap_teams
	var setup := {"seed": seed, "map": {"size": 120}, "teams": []}
	var sim := BattleSim.create(data, setup, rules)
	sim.ai = null
	var unit := sim._unit_record(data, "tribal", "spear_warrior")
	var d := sim.add_group(BattleSim.ENEMY if swap else BattleSim.PLAYER, unit, Vector2(0, -10 if swap else 10), size)
	if wall:
		sim.use_ability(d, "shield_wall")
	var att: Array[BattleGroup] = []
	for k in 3:
		att.append(sim.add_group(BattleSim.PLAYER if swap else BattleSim.ENEMY, unit, Vector2((k - 1) * 22, 14 if swap else -14), size))
	var sent := {}
	while sim.result == "" and sim.time < 240.0:
		for k in att.size():
			var g := att[k]
			if sent.has(k) or not g.can_fight():
				continue
			# In turn: a group goes only once every group before it is dead.
			var go := together
			if not together:
				go = true
				for j in k:
					if att[j].alive_count() > 0:
						go = false
			if go:
				if charge:
					if sim.use_ability(g, "charge", d):
						sent[k] = true
					else:
						sim.order_attack(g, d)  # out of charge range: walk in, charge next step
				else:
					sim.order_attack(g, d)
					sent[k] = true
		sim.step(sim.tick)
	var lost_a := 0
	for g in att:
		lost_a += size - g.alive_count()
	return [size - d.alive_count(), lost_a, sim.time, sim.result == ("defeat" if swap else "victory")]
