class_name BattleSetup
extends RefCounted
## Builds a battle setup from army lists chosen on the setup screen.
## An army is an Array of {"unit": id, "groups": n, "size": men, "rank": "recruit"}.
## Melee troops form the front row, ranged troops the row behind; the enemy is mirrored.

const FRONT_Z := 38.0
const BACK_Z := 45.0
const SPACING := 12.0


static func build(base: Dictionary, units: Dictionary, armies: Array) -> Dictionary:
	var setup := base.duplicate(true)
	var teams: Array = setup.get("teams", [{}, {}])
	while teams.size() < 2:
		teams.append({})
	for team in 2:
		var side := 1.0 if team == 0 else -1.0
		var front: Array = []
		var back: Array = []
		for entry: Dictionary in armies[team]:
			var unit: Dictionary = units.get(entry.get("unit", ""), {})
			if unit.is_empty():
				continue
			for i in int(entry.get("groups", 1)):
				var g := {"unit": entry["unit"], "size": int(entry.get("size", 6)), "rank": String(entry.get("rank", "recruit"))}
				if entry.has("era"):
					g["era"] = entry["era"]
				elif unit.has("_era"):
					g["era"] = unit["_era"]
				if float(unit.get("range", 0)) > 0.0:
					back.append(g)
				else:
					front.append(g)
		var placed: Array = []
		for row in [[front, FRONT_Z], [back, BACK_Z]]:
			var list: Array = row[0]
			for i in list.size():
				var g: Dictionary = list[i]
				g["x"] = (float(i) - (list.size() - 1) * 0.5) * SPACING
				g["z"] = side * float(row[1])
				placed.append(g)
		var t: Dictionary = teams[team]
		t["groups"] = placed
		teams[team] = t
	setup["teams"] = teams
	return setup


static func count_men(army: Array) -> int:
	var n := 0
	for e: Dictionary in army:
		n += int(e.get("groups", 1)) * int(e.get("size", 6))
	return n
