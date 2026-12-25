class_name CityWork
extends CityBuild
## Who works where, what comes in and goes out, and families that come and leave.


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


func _work(dt: float) -> bool:
	## Every building goes up or brings in its goods. True when one of them has finished something.
	var changed := false
	for b in buildings:
		if not b.done():
			b.built += dt
			if b.done():
				events.append({"type": "built", "building": b})
				changed = true
			continue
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
	return changed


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


func _grow_back() -> void:
	## Felled trees whose time has come stand again.
	for i in map.trees.size():
		if map.tree_back[i] > 0.0 and map.tree_back[i] <= time:
			map.tree_back[i] = 0.0
			trees_changed = true
