class_name CitySim
extends CityFire
## The village as pure rules, like BattleSim: step(dt) moves time on and the scene shows what is there.
## Whatever the player asks for is a function that returns "" when done, or the reason why not.
## A raid is handed to the battle as a description (encounter) and its outcome comes back (raid_over).
## This is the front door of the layers (see CityState); here are also the scout and the places he finds.


static func create(city_map: Dictionary, city_rules: Dictionary, building_kinds: Array, site_data := {}, lore := {}, words := {}) -> CitySim:
	var c := CitySim.new()
	c.rules = city_rules
	for k: Dictionary in building_kinds:
		c.kinds[k["id"]] = k
	for t: Dictionary in lore.get("techs", []):
		c.techs[t["id"]] = t
		for what: String in t["gives"]:
			c._keys[what] = t["id"]
	c.edicts = words.get("edicts", {})
	c.map = CityMap.from_dict(city_map)
	c.fog = CityFog.new(c.map.size)
	c.fog.reveal(c.map.centre, START_KNOWN)
	var sc: Dictionary = city_rules.get("scout", {})
	c.scout.speed = float(sc.get("speed", 7.0))
	c.scout.see = float(sc.get("see", 35.0))
	c.scout.reach = float(sc.get("reach", 22.0))
	c.scout.at = c.map.centre
	c.sites = CitySites.from_data(site_data)
	var start: Dictionary = c.rules["start"]
	c.people = int(start["people"])
	c.morale = float(start["morale"])
	for g: String in GOODS:
		c.stock[g] = float(start.get(g, 0))
	for r: Array in c.map.first_roads:
		c.roads.add(Vector2(r[0][0], r[0][1]), Vector2(r[1][0], r[1][1]))
	c._raise("chief_hut", c.map.centre, c.map.centre_angle)
	c.refresh()
	return c


static func load_new() -> CitySim:
	## The village of the game's own data.
	var its_rules: Dictionary = GameData.read_json("res://data/common/city/rules.json").duplicate()
	its_rules["raids"] = GameData.read_json("res://data/common/city/raids.json")
	return create(GameData.read_json("res://data/common/city/landing.json"), its_rules,
		GameData.read_json("res://data/era1_tribal/buildings.json")["buildings"], GameData.read_json("res://data/common/city/sites.json"), GameData.read_json("res://data/era1_tribal/tech.json"),
		GameData.read_json("res://data/era1_tribal/edicts.json"))


func step(dt: float) -> void:
	if raid == "arrived":
		return  # the village holds its breath until the battle is fought
	time += dt
	_scout_step(dt)
	var changed := _work(dt)
	changed = _drill(dt) or changed
	changed = _live(dt) or changed
	changed = _think(dt) or changed
	changed = _rule(dt) or changed
	changed = _burn(dt) or changed
	_slow += dt
	if _slow >= 1.0:
		_slow = 0.0
		changed = true
		_grow_back()
	if changed:
		refresh()
	_watch_for_raiders()


func run(seconds: float) -> void:
	for i in int(ceil(seconds / _r("tick"))):
		step(_r("tick"))


func scout_to(p: Vector2) -> String:
	## Sends the scout on the way to p. "" when he goes, or the reason why not.
	if raid == "arrived":
		return "The raiders are at the gate"
	return scout.order(map, p)


func _scout_step(dt: float) -> void:
	scout.walk(dt, fog)
	for s: Dictionary in sites.newly_found(scout.at, scout.reach):
		if s["kind"] == "ruins":
			gain(s["loot"])
			s["done"] = true
		events.append({"type": "found", "kind": s["kind"], "name": s["name"], "loot": s.get("loot", {}), "mission": s.get("mission", false)})


func attack_problem(site: Dictionary) -> String:
	## "" when our warriors may go and fight the camp, or the reason why not.
	if raid == "arrived":
		return "The raiders are at the gate"
	if attacking != "":
		return "Your warriors are already out"
	if site.has("needs") and not String(site["needs"]) in known:
		return "The elders must learn %s first" % techs[site["needs"]]["name"]
	if groups.is_empty():
		return "Train warriors first: they must go with you"
	return ""


func site_encounter(site: Dictionary) -> Dictionary:
	## The camp's battle: our warriors attack, the camp's group holds the ground. Marks the camp as the one out.
	attacking = String(site["id"])
	return {"name": String(site["name"]), "map_file": site["map"], "teams": [_our_groups(), _foes(site["groups"])], "attacker": "player",
		"ai_style": site["ai_style"], "difficulty": site["difficulty"]}


func site_over(won: bool, survivors: int, lived := {}, chief_fell := false) -> Dictionary:
	## The camp's battle comes home: the warriors close ranks; a won camp gives its loot and is cleared.
	var site := sites.get_site(attacking)
	attacking = ""
	if site.is_empty():
		return {}
	var fell := _close_ranks(survivors, lived, chief_fell)
	var report := {"won": won, "dead": fell["dead"], "survivors": fell["survivors"], "goods": {}, "burned": "", "id": site["id"], "chief_fell": chief_fell, "ends_age": won and site.get("ends_age", false)}
	if site.has("after"):
		report["after"] = site["after"]
	cheer = float(rules["morale"]["victory" if won else "defeat"]) + (float(rules["morale"]["chief_fell"]) if chief_fell else 0.0)
	if won:
		site["done"] = true
		var had := stock.duplicate()
		gain(site["loot"])
		for g: String in site["loot"]:
			report["goods"][g] = roundi(stock[g] - float(had[g]))
	refresh()
	return report


func camp_at(p: Vector2) -> Dictionary:
	## The found bandit camp the player points at, or empty.
	return sites.camp_at(p, float(rules.get("scout", {}).get("camp_reach", 16.0)))
