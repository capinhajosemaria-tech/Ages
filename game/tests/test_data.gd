extends TestCase
## Game data loads, every age is present, and army sizes follow DESIGN.md.


func test_seven_ages() -> void:
	var d := GameData.load_all()
	check_eq(d.eras.size(), 7, "number of ages")


func test_army_limits_grow() -> void:
	var d := GameData.load_all()
	check_eq(d.army_limit("tribal"), Vector2i(3, 4), "tribal army")
	check_eq(d.army_limit("1700s"), Vector2i(8, 12), "1700s army")
	var prev := 0
	for era_id: String in d.eras:
		var lim := d.army_limit(era_id)
		check(lim.x <= 8, "%s: at most 8 groups" % era_id)
		check(lim.x * lim.y >= prev, "%s: army never shrinks" % era_id)
		prev = lim.x * lim.y


func test_tribal_units_complete() -> void:
	var d := GameData.load_all()
	check(d.units.has("spear_warrior"), "spear_warrior exists")
	for id: String in d.units:
		var u: Dictionary = d.units[id]
		for key in ["name", "role", "hp", "damage", "range", "speed", "morale"]:
			check(u.has(key), "%s has %s" % [id, key])
		check(u["role"] in ["infantry", "ranged", "cavalry", "siege"], "%s has a known role" % id)
