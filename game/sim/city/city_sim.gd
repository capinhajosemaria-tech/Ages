class_name CitySim
extends RefCounted
## The village as pure rules, like BattleSim: step(dt) moves time on and the scene shows what is there.
## Whatever the player asks for is a function that returns "" when done, or the reason why not.
## A raid is handed to the battle as a description (encounter) and its outcome comes back (raid_over).

const GOODS := ["food", "wood"]
## Metres known round the village at the start, and round each building as it is raised.
const START_KNOWN := 130.0
const BUILDING_KNOWN := 70.0

var rules: Dictionary = {}
var kinds: Dictionary = {}
var map: CityMap
## What the player has seen of the map.
var fog: CityFog
## The scout, and the places he finds in the unknown land.
var scout := CityScout.new()
var sites := CitySites.new()
## The camp's id while our warriors are out fighting it ("" when none).
var attacking := ""
var roads := CityRoads.new()
var buildings: Array[CityBuilding] = []
## Seconds of village life so far.
var time := 0.0
var people := 0
var stock := {"food": 0.0, "wood": 0.0}
## Groups of warriors: {"id", "unit", "size"}. They count among the people but do no other work.
var groups: Array[Dictionary] = []
## "quiet", "rumour", "warning", "arrived" (waiting for the battle) or "over".
var raid := "quiet"
## What the raid's end did, for the village to show: see raid_over.
var raid_report := {}
## Things that happened, for the scene: {type, ...}. The scene clears them.
var events: Array[Dictionary] = []
## Trees felled or grown, or roads and houses changed, since the scene last looked.
var trees_changed := false
var _next_id := 1
var _grow := 0.0
var _hunger := 0.0
var _slow := 0.0


static func create(city_map: Dictionary, city_rules: Dictionary, building_kinds: Array, site_data := {}) -> CitySim:
	var c := CitySim.new()
	c.rules = city_rules
	for k: Dictionary in building_kinds:
		c.kinds[k["id"]] = k
	c.map = CityMap.from_dict(city_map)
	c.fog = CityFog.new(c.map.size)
	c.fog.reveal(c.map.centre, START_KNOWN)
	var sc: Dictionary = city_rules.get("scout", {})
	c.scout.speed = float(sc.get("speed", 7.0))
	c.scout.see = float(sc.get("see", 35.0))
	c.scout.reach = float(sc.get("reach", 22.0))
	c.scout.at = c.map.centre
	c.sites = CitySites.from_data(site_data.get("ruins", []), site_data.get("camps", []))
	var start: Dictionary = c.rules["start"]
	c.people = int(start["people"])
	for g: String in GOODS:
		c.stock[g] = float(start.get(g, 0))
	for r: Array in c.map.first_roads:
		c.roads.add(Vector2(r[0][0], r[0][1]), Vector2(r[1][0], r[1][1]))
	c._raise("chief_hut", c.map.centre, c.map.centre_angle)
	c.refresh()
	return c


static func load_new() -> CitySim:
	## The village of the game's own data.
	return create(GameData.read_json("res://data/common/city/landing.json"), GameData.read_json("res://data/common/city/rules.json"),
		GameData.read_json("res://data/era1_tribal/buildings.json")["buildings"], GameData.read_json("res://data/common/city/sites.json"))


func _r(key: String) -> float:
	return float(rules[key])


# --- Roads --------------------------------------------------------------------

func road_problem(a: Vector2, b: Vector2) -> String:
	if a.distance_to(b) < _r("road_min"):
		return "Too short"
	var w := _r("road_width") * 0.5
	for i in int(a.distance_to(b) / 1.5) + 2:
		var p := a.move_toward(b, i * 1.5)
		if absf(p.x) > map.half() - 4.0 or absf(p.y) > map.half() - 4.0:
			return "Beyond the known land"
		if map.to_water(p) < w + 0.5:
			return "Roads can't cross water"
		for x in buildings:
			if x.holds(p):
				return "%s is in the way" % x.kind["name"]
	return ""


func build_road(a: Vector2, b: Vector2) -> String:
	var why := road_problem(a, b)
	if why != "":
		return why
	if not roads.add(a, b):
		return "There is a road already"
	_clear_trees_along(a, b)
	refresh()
	return ""


func remove_road(link: Vector2i) -> void:
	roads.remove(link)
	refresh()


func _clear_trees_along(a: Vector2, b: Vector2) -> void:
	for i in map.trees.size():
		if Geometry2D.get_closest_point_to_segment(map.trees[i], a, b).distance_to(map.trees[i]) < _r("road_width") * 0.5 + 1.0:
			map.tree_back[i] = INF
			trees_changed = true


# --- Buildings ----------------------------------------------------------------

func lot_at(id: String, p: Vector2) -> Dictionary:
	## Where a building would stand if placed at p: beside the nearest road, door to it.
	## {at, angle, why}; why is "" when it can be built there. No road near: it stays at p.
	var kind: Dictionary = kinds[id]
	var depth := float(kind["size"][1])
	var near := roads.nearest(p)
	if near.is_empty() or near["d"] > _r("lot_reach") + depth * 0.5:
		return {"at": p, "angle": 0.0, "why": "Build beside a road"}
	var side: Vector2 = (near["dir"] as Vector2).orthogonal()
	if side.dot(p - near["at"]) < 0.0:
		side = -side
	var at: Vector2 = near["at"] + side * (_r("road_width") * 0.5 + _r("lot_gap") + depth * 0.5)
	# The door looks back at the road: front() is (0, -1) turned by the angle.
	var out := {"at": at, "angle": Vector2(0, -1).angle_to(-side)}
	out["why"] = place_problem(id, at, out["angle"])
	return out


func place_problem(id: String, at: Vector2, angle: float) -> String:
	var b := CityBuilding.new()
	b.kind = kinds[id]
	b.at = at
	b.angle = angle
	var area := b.corners()
	for q in area:
		if not fog.seen(q):
			return "Beyond the known land"
		if not map.can_build(q):
			return "Too close to the water"
	for x in buildings:
		if not Geometry2D.intersect_polygons(area, x.corners(_r("lot_gap") * 0.5)).is_empty():
			return "%s is in the way" % x.kind["name"]
	var w := _r("road_width") * 0.5
	for l in roads.links:
		var a := roads.points[l.x]
		var side := (roads.points[l.y] - a).normalized()
		var n := side.orthogonal() * w
		var e := roads.points[l.y]
		if not Geometry2D.intersect_polygons(area, PackedVector2Array([a - n, a + n, e + n, e - n])).is_empty():
			return "A road is in the way"
	return missing(kinds[id]["cost"])


func missing(cost: Dictionary) -> String:
	## "" when the village can pay, else what it lacks.
	for g: String in cost:
		if stock[g] < float(cost[g]):
			return "Needs %d %s (you have %d)" % [int(cost[g]), g, int(stock[g])]
	return ""


func _pay(cost: Dictionary, times := 1.0) -> void:
	for g: String in cost:
		stock[g] -= float(cost[g]) * times


func place(id: String, p: Vector2) -> String:
	var lot := lot_at(id, p)
	if lot["why"] != "":
		return lot["why"]
	_pay(kinds[id]["cost"])
	_raise(id, lot["at"], lot["angle"])
	refresh()
	return ""


func _raise(id: String, at: Vector2, angle: float) -> CityBuilding:
	var b := CityBuilding.new()
	b.id = _next_id
	_next_id += 1
	b.kind = kinds[id]
	b.at = at
	b.angle = angle
	buildings.append(b)
	fog.reveal(at, BUILDING_KNOWN)
	var r := b.size().length() * 0.5 + 1.0
	for i in map.trees.size():
		if map.trees[i].distance_to(at) < r:
			map.tree_back[i] = INF
			trees_changed = true
	return b


func demolish(b: CityBuilding) -> String:
	if b.kind["id"] == "chief_hut":
		return "The Chieftain's Hut stays"
	if b.training > 0.0:
		return "Warriors are training here"
	_pay(b.kind["cost"], -_r("refund"))
	buildings.erase(b)
	refresh()
	return ""


func toggle_work(b: CityBuilding) -> void:
	b.open = not b.open
	refresh()


func at_point(p: Vector2) -> CityBuilding:
	for b in buildings:
		if b.holds(p):
			return b
	return null


# --- People and work ----------------------------------------------------------

func homes() -> int:
	var n := 0
	for b in buildings:
		if b.done():
			n += int(b.kind.get("houses", 0))
	return n


func warriors() -> int:
	var n := 0
	for g in groups:
		n += int(g["size"])
	for b in buildings:
		if b.training > 0.0:
			n += int(_r("group_size"))
	return n


func idle() -> int:
	var n := people - warriors()
	for b in buildings:
		n -= b.workers
	return maxi(0, n)


func refresh() -> void:
	## Who is joined by road, what woods are left, and who works where, in the order the buildings
	## were built. Called when something changes and once a second.
	var joined := roads.reached_from(buildings[0].door(), _r("road_reach"))
	var free := maxi(0, people - warriors())
	for b in buildings:
		b.linked = b == buildings[0]
		for l: Vector2i in joined:
			if Geometry2D.get_closest_point_to_segment(b.door(), roads.points[l.x], roads.points[l.y]).distance_to(b.door()) <= _r("road_reach"):
				b.linked = true
				break
		if b.kind.has("trees"):
			b.woods = minf(1.0, map.trees_near(b.at, float(b.kind["reach"])) / float(b.kind["trees"]))
		b.workers = 0
	# Enough gatherers to feed everyone, then the other work, then whoever is left gathers too.
	var hungry := people * _r("food_per_person") * 1.1
	for turn in 3:
		for b in buildings:
			if not (b.kind.has("posts") and b.open and b.done() and b.linked) or b.woods <= 0.0:
				continue
			if (b.kind["makes"] as Dictionary).has("food") == (turn == 1):
				continue
			while free > 0 and b.workers < int(b.kind["posts"]) and (turn > 0 or hungry > 0.0):
				b.workers += 1
				free -= 1
				hungry -= float(b.kind["makes"].get("food", 0.0)) / float(b.kind["posts"]) * b.woods


func makes(b: CityBuilding) -> Dictionary:
	## Goods a minute as things stand.
	var out := {}
	if b.kind.has("makes"):
		for g: String in b.kind["makes"]:
			out[g] = float(b.kind["makes"][g]) * b.workers / float(b.kind["posts"]) * b.woods
	return out


func balance(good: String) -> float:
	## What comes in less what is eaten, a minute.
	var n := -people * _r("food_per_person") if good == "food" else 0.0
	for b in buildings:
		n += float(makes(b).get(good, 0.0))
	return n


func problem(b: CityBuilding) -> String:
	## Why it is not working as it should, "" when all is well.
	if not b.done():
		return ""
	if not b.linked:
		return "No road to the Chieftain's Hut"
	if not b.open:
		return "Work stopped"
	if b.kind.has("posts"):
		if b.woods <= 0.0:
			return "No trees left nearby"
		if b.workers == 0:
			return "Nobody free to work here"
	return ""


func hint(b: CityBuilding) -> String:
	## A smaller trouble: it works, but not at its best.
	if problem(b) == "" and b.done() and b.kind.has("posts"):
		if b.woods < 0.6:
			return "Few trees left nearby"
		if b.workers < int(b.kind["posts"]):
			return "Short of workers"
	return ""


# --- Warriors -----------------------------------------------------------------

func train_problem(b: CityBuilding) -> String:
	var n := int(_r("group_size"))
	if not b.done():
		return "Still being built"
	if problem(b) != "":
		return problem(b)
	if b.training > 0.0:
		return "Already training"
	var lim := _army_limit()
	var held := groups.size()
	for x in buildings:
		held += int(x.training > 0.0)
	if held >= lim and not groups.any(func(g: Dictionary) -> bool: return int(g["size"]) < n):
		return "The tribe can keep %d groups" % lim
	if people - warriors() < _recruits():
		return "Needs %d people" % _recruits()
	return missing(rules["train_cost"])


func _army_limit() -> int:
	return int(rules.get("max_groups", 3))


func _recruits() -> int:
	return int(_r("group_size"))


func train(b: CityBuilding) -> String:
	## A new group; once the tribe has all it may keep, new men fill the gaps in the old groups.
	var why := train_problem(b)
	if why != "":
		return why
	_pay(rules["train_cost"])
	b.training = _r("train_time")
	refresh()
	return ""


func _trained(b: CityBuilding) -> void:
	var men := _recruits()
	if groups.size() >= _army_limit():
		for g in groups:
			var more := mini(men, _recruits() - int(g["size"]))
			g["size"] = int(g["size"]) + more
			men -= more
	else:
		groups.append({"id": _next_id, "unit": String(b.kind["trains"]), "size": men})
		_next_id += 1
	events.append({"type": "trained"})


# --- Time ---------------------------------------------------------------------

func step(dt: float) -> void:
	if raid == "arrived":
		return  # the village holds its breath until the battle is fought
	time += dt
	_scout_step(dt)
	var changed := false
	for b in buildings:
		if not b.done():
			b.built += dt
			if b.done():
				events.append({"type": "built", "building": b})
				changed = true
			continue
		if b.training > 0.0:
			b.training = maxf(0.0, b.training - dt)
			if b.training == 0.0:
				_trained(b)
				changed = true
		var made := makes(b)
		for g: String in made:
			stock[g] += made[g] * dt / 60.0
			if b.kind.get("fells", false):
				b.felled += made[g] * dt / 60.0
		if b.felled >= _r("tree_wood"):
			b.felled -= _r("tree_wood")
			var i := map.nearest_tree(b.at, float(b.kind["reach"]))
			if i >= 0:
				map.tree_back[i] = time + _r("tree_regrow")
				trees_changed = true
	changed = _live(dt) or changed
	_slow += dt
	if _slow >= 1.0:
		_slow = 0.0
		changed = true
		for i in map.trees.size():
			if map.tree_back[i] > 0.0 and map.tree_back[i] <= time:
				map.tree_back[i] = 0.0
				trees_changed = true
	if changed:
		refresh()
	_watch_for_raiders()


func run(seconds: float) -> void:
	for i in int(ceil(seconds / _r("tick"))):
		step(_r("tick"))


func _live(dt: float) -> bool:
	## Eating, families coming, and people leaving when there is nothing to eat. True if someone came or went.
	stock["food"] = float(stock["food"]) - people * _r("food_per_person") * dt / 60.0
	if stock["food"] <= 0.0:
		stock["food"] = 0.0
		_grow = 0.0
		if _hunger == 0.0:
			events.append({"type": "hunger"})
		_hunger += dt
		if _hunger >= _r("hunger_time") and people > warriors() and people > 2:
			_hunger = 0.001
			people -= 1
			events.append({"type": "left"})
			return true
		return false
	_hunger = 0.0
	if people < homes() and stock["food"] >= people * _r("food_per_person") * _r("grow_food_minutes"):
		_grow += dt
		if _grow >= _r("grow_time"):
			_grow = 0.0
			var n := mini(int(_r("family")), homes() - people)
			people += n
			events.append({"type": "arrived", "people": n})
			return true
	return false


# --- The raid -----------------------------------------------------------------

func raid_in() -> float:
	## Seconds until the raiders are here.
	return maxf(0.0, float(rules["raid"]["arrives"]) - time)


func _watch_for_raiders() -> void:
	var r: Dictionary = rules["raid"]
	var next := raid
	if raid == "quiet" and time >= float(r["rumour"]):
		next = "rumour"
	elif raid == "rumour" and time >= float(r["warning"]):
		next = "warning"
	elif raid == "warning" and time >= float(r["arrives"]):
		next = "arrived"
	if next != raid:
		raid = next
		events.append({"type": "raid", "stage": raid})


func encounter() -> Dictionary:
	## What the battle needs to know: the ground, both armies where they start, and how the AI plays.
	var r: Dictionary = rules["raid"]
	var mine := _our_groups()
	var foes: Array = []
	for g: Dictionary in r["groups"]:
		foes.append({"unit": g["unit"], "size": int(g["size"]), "x": float(g["x"]), "z": float(g["z"]), "files": 4, "face": [0, 1], "rank": "recruit", "era": "tribal"})
	return {"name": "Raid on the village", "map_file": r["map"], "teams": [mine, foes], "attacker": "enemy",
		"ai_style": r["ai_style"], "difficulty": r["difficulty"]}


func _our_groups() -> Array:
	## Our warriors as a battle team, standing in a line on the village's side.
	var mine: Array = []
	for i in groups.size():
		mine.append({"unit": groups[i]["unit"], "size": int(groups[i]["size"]), "x": (i - (groups.size() - 1) * 0.5) * 9.0, "z": 24.0,
			"files": 4, "face": [0, -1], "rank": "recruit", "era": "tribal"})
	return mine


func _close_ranks(survivors: int) -> Dictionary:
	## The survivors of a battle close ranks in new groups, and the dead leave the people. Returns {dead, survivors}.
	var before := 0
	for g in groups:
		before += int(g["size"])
	survivors = clampi(survivors, 0, before)
	var left := survivors
	for g in groups:
		g["size"] = mini(left, _recruits())
		left -= int(g["size"])
	groups.assign(groups.filter(func(g: Dictionary) -> bool: return int(g["size"]) > 0))
	people -= before - survivors
	return {"dead": before - survivors, "survivors": survivors}


func raid_over(won: bool, survivors: int) -> Dictionary:
	## The outcome comes home: the dead are gone from the people, the survivors close ranks, and the
	## stores gain the raiders' loot or lose what they carried off. Returns the report.
	if raid != "arrived":
		return raid_report
	var r: Dictionary = rules["raid"]
	var fell := _close_ranks(survivors)
	raid_report = {"won": won, "dead": fell["dead"], "survivors": fell["survivors"], "goods": {}, "burned": ""}
	if won:
		for g: String in r["loot"]:
			stock[g] += float(r["loot"][g])
			raid_report["goods"][g] = int(r["loot"][g])
	else:
		for g: String in GOODS:
			var lost := floorf(stock[g] * float(r["plunder"]))
			stock[g] -= lost
			raid_report["goods"][g] = -int(lost)
		for i in range(buildings.size() - 1, 0, -1):
			if buildings[i].kind["id"] == "hut":
				raid_report["burned"] = "Hut"
				buildings.remove_at(i)
				break
	raid = "over"
	refresh()
	return raid_report


# --- The scout and the places he finds ----------------------------------------

func scout_to(p: Vector2) -> String:
	## Sends the scout on the way to p. "" when he goes, or the reason why not.
	if raid == "arrived":
		return "The raiders are at the gate"
	return scout.order(map, p)


func _scout_step(dt: float) -> void:
	scout.walk(dt, fog)
	for s: Dictionary in sites.newly_found(scout.at, scout.reach):
		if s["kind"] == "ruins":
			for g: String in s["loot"]:
				stock[g] += float(s["loot"][g])
			s["done"] = true
		events.append({"type": "found", "kind": s["kind"], "name": s["name"], "loot": s.get("loot", {})})


func attack_problem(site: Dictionary) -> String:
	## "" when our warriors may go and fight the camp, or the reason why not.
	if raid == "arrived":
		return "The raiders are at the gate"
	if attacking != "":
		return "Your warriors are already out"
	if groups.is_empty():
		return "Train warriors first: they must go with you"
	return ""


func site_encounter(site: Dictionary) -> Dictionary:
	## The camp's battle: our warriors attack, the camp's group holds the ground. Marks the camp as the one out.
	var foes: Array = []
	for g: Dictionary in site["groups"]:
		foes.append({"unit": g["unit"], "size": int(g["size"]), "x": float(g["x"]), "z": float(g["z"]), "files": 4, "face": [0, 1], "rank": "recruit", "era": "tribal"})
	attacking = String(site["id"])
	return {"name": String(site["name"]), "map_file": site["map"], "teams": [_our_groups(), foes], "attacker": "player",
		"ai_style": site["ai_style"], "difficulty": site["difficulty"]}


func site_over(won: bool, survivors: int) -> Dictionary:
	## The camp's battle comes home: the warriors close ranks; a won camp gives its loot and is cleared.
	var site := sites.get_site(attacking)
	attacking = ""
	if site.is_empty():
		return {}
	var fell := _close_ranks(survivors)
	var report := {"won": won, "dead": fell["dead"], "survivors": fell["survivors"], "goods": {}, "burned": ""}
	if won:
		site["done"] = true
		for g: String in site["loot"]:
			stock[g] += float(site["loot"][g])
			report["goods"][g] = int(site["loot"][g])
	refresh()
	return report


func camp_at(p: Vector2) -> Dictionary:
	## The found bandit camp the player points at, or empty.
	return sites.camp_at(p, float(rules.get("scout", {}).get("camp_reach", 16.0)))
