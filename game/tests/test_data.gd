extends TestCase
## Game data loads and follows the decisions in DESIGN.md (2026-12-08).


func test_seven_ages() -> void:
	var d := GameData.load_all()
	check_eq(d.eras.size(), 7, "number of ages")
	check_eq(d.era_order[0], "tribal", "first age")
	check_eq(d.era_order[6], "1700s", "last age")


func test_army_limits_grow() -> void:
	var d := GameData.load_all()
	check_eq(d.army_limit("tribal"), Vector2i(3, 4), "tribal army")
	check_eq(d.army_limit("1700s"), Vector2i(8, 12), "1700s army")
	var prev := 0
	for era_id: String in d.era_order:
		var lim := d.army_limit(era_id)
		check(lim.x <= 8, "%s: at most 8 groups" % era_id)
		check(lim.x * lim.y >= prev, "%s: army never shrinks" % era_id)
		prev = lim.x * lim.y


func test_resource_curve() -> void:
	var d := GameData.load_all()
	var want := [4, 10, 11, 12, 15, 20, 24]
	var bought := [0, 1, 1, 1, 2, 3, 6]
	for i in d.era_order.size():
		var e: String = d.era_order[i]
		check_eq(d.active_resources(e).size(), want[i], "%s: active resources" % e)
		check_eq(d.bought_only_resources(e).size(), bought[i], "%s: bought-only resources" % e)
	check(d.is_bought_only("wine", "iron") and not d.is_bought_only("wine", "classical"), "wine produced from Classical")
	check(not d.is_active("bronze", "iron"), "bronze leaves with the Iron age")
	check(d.is_active("weapons", "renaissance") and not d.is_active("weapons", "1700s"), "weapons become muskets")


func test_rosters() -> void:
	var d := GameData.load_all()
	var sizes := [3, 5, 5, 6, 6, 6, 6]
	for i in d.era_order.size():
		var e: String = d.era_order[i]
		var roster: Array = d.rosters[e]
		check_eq(roster.size(), sizes[i], "%s: roster size" % e)
		var elites := 0
		for u: Dictionary in roster:
			for key in ["name", "role", "hp", "damage", "range", "speed", "morale", "gear"]:
				check(u.has(key), "%s/%s has %s" % [e, u["id"], key])
			check(u["role"] in ["infantry", "ranged", "cavalry", "siege"], "%s has a known role" % u["id"])
			for g: String in u["gear"]:
				check(d.is_active(g, e), "%s/%s gear %s exists in that age" % [e, u["id"], g])
			if u.get("gunpowder", false):
				check(d.is_active("gunpowder", e), "%s/%s needs gunpowder" % [e, u["id"]])
			if u["role"] == "ranged":
				check(UnitTable.shoots(u), "%s/%s ranged shoots" % [e, u["id"]])
			if u.get("elite", false):
				elites += 1
		check_eq(elites, 1 if i >= 3 else 0, "%s: elite units (only from Classical)" % e)


func test_missions() -> void:
	var d := GameData.load_all()
	for e: String in d.era_order:
		check(d.missions.has(e), "%s has missions" % e)
		var mid: Dictionary = d.missions[e]["mid"]
		check(mid["requires"].size() >= 1 and mid["unlocks"] != "", "%s mid mission links to the tree" % e)


func test_every_id_leads_somewhere() -> void:
	## A name written in one file and not in the other (a typo, something renamed) only showed when a
	## battle asked for it. Troops, abilities, gear, resources, missions, scenarios and maps, all ages.
	var d := GameData.load_all()
	var types := {}
	for e: String in d.era_order:
		var seen := {}
		for u: Dictionary in d.rosters[e]:
			check(not seen.has(u["id"]), "%s/%s is there once" % [e, u["id"]])
			seen[u["id"]] = true
			types[u["id"]] = true
			for a: Dictionary in u.get("abilities", []):
				check(d.abilities.has(a["id"]), "%s/%s ability %s exists" % [e, u["id"], a["id"]])
			for g: String in u["gear"]:
				check(d.resources.has(g), "%s/%s gear %s is a resource" % [e, u["id"], g])
	for u: String in types:
		check(d.units.has(u), "unit %s can be found by its name" % u)
	for id: String in d.resources:
		var r: Dictionary = d.resources[id]
		if r.has("replaced_by"):
			check(d.resources.has(r["replaced_by"]), "resource %s: %s exists" % [id, r["replaced_by"]])
		for key in ["from", "until"]:
			if r.has(key):
				check(r[key] in d.era_order, "resource %s: age %s exists" % [id, r[key]])
	for e: String in d.missions:
		check(e in d.era_order, "missions of a known age (%s)" % e)
	var maps := {}
	for m: Dictionary in GameData.read_json("res://data/common/battle_maps.json").get("maps", []):
		maps[m["id"]] = true
	for sc: Dictionary in GameData.read_json("res://data/common/scenarios.json").get("scenarios", []):
		check(maps.has(sc.get("map", "")), "scenario %s: map exists" % sc.get("id", "?"))
		var n := 0
		for team: Array in sc.get("teams", []):
			for g: Dictionary in team:
				n += 1
				if d.engines.any(func(u: Dictionary) -> bool: return u["id"] == g.get("unit", "")):
					continue  # (engines belong to no age)
				var where := "scenario %s: %s" % [sc.get("id", "?"), g.get("unit", "?")]
				check(d.rosters.has(g.get("era", "tribal")), where + " is of a known age")
				check(d.rosters.get(g.get("era", "tribal"), []).any(func(u: Dictionary) -> bool: return u["id"] == g.get("unit", "")), where + " is a troop of that age")
		check(n > 0, "scenario %s has troops" % sc.get("id", "?"))
