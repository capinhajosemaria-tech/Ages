class_name CityWork
extends CityBuild
## Who works where, what comes in and goes out, and families that come and leave.

var _joined_at := -1


func refresh() -> void:
	## Who is joined by road, what woods are left, and who works where. Called when something changes
	## and once a second.
	if _joined_at != layout:
		_joined_at = layout
		_follow_roads()
	for b in buildings:
		b.workers = 0
		if b.kind.has("trees"):
			b.woods = minf(1.0, _standing(b) / float(b.kind["trees"]))
	# First where the player wants them, then the builders, then enough gatherers to feed everyone, then
	# the other work; whoever is left gathers too.
	var hands := {"free": maxi(0, people - warriors()), "hungry": people * _r("food_per_person") * 1.1, "builders": maxi(2, int(people * _r("builders_most")))}
	for b in buildings:
		if b.first:
			_staff(b, hands)
	for b in buildings:
		if not b.done():
			_staff(b, hands)
	for b in buildings:
		if _feeds(b) and hands["hungry"] > 0.0:
			_staff(b, hands, true)
	for b in buildings:
		if b.done() and not _feeds(b):
			_staff(b, hands)
	for b in buildings:
		if _feeds(b):
			_staff(b, hands)


func _follow_roads() -> void:
	var joined := roads.reached_from(buildings[0].door(), _r("road_reach"))
	for b in buildings:
		b.linked = b == buildings[0]
		for l: Vector2i in joined:
			if not b.linked and b.to_road(roads.points[l.x], roads.points[l.y]) <= _r("road_reach"):
				b.linked = true


func _standing(b: CityBuilding) -> int:
	## Trees standing within its reach.
	if b.grove.is_empty():
		var r := float(b.kind["reach"])
		for i in map.trees.size():
			if map.trees[i].distance_squared_to(b.at) <= r * r:
				b.grove.append(i)
	var n := 0
	for i in b.grove:
		n += int(map.tree_back[i] == 0.0)
	return n


func _feeds(b: CityBuilding) -> bool:
	return b.done() and (b.kind.get("makes", {}) as Dictionary).has("food")


func _staff(b: CityBuilding, hands: Dictionary, only_hungry := false) -> void:
	## Fills its places of work from the free hands.
	var most := b.crew()
	if b.done():
		most = int(b.kind.get("posts", 0)) if b.open and b.woods > 0.0 else 0
	while hands["free"] > 0 and b.workers < most and (b.done() or hands["builders"] > 0) and not (only_hungry and hands["hungry"] <= 0.0):
		b.workers += 1
		hands["free"] -= 1
		if not b.done():
			hands["builders"] -= 1
		elif _feeds(b):
			hands["hungry"] -= float(b.kind["makes"]["food"]) / float(b.kind["posts"]) * b.woods * pace(b)


func pace(b: CityBuilding) -> float:
	## 1, or less for a house without a road: everything has to be carried over the grass.
	return 1.0 if b.linked else _r("no_road")


func makes(b: CityBuilding) -> Dictionary:
	## Goods a minute as things stand.
	var out := {}
	if b.done() and b.kind.has("makes"):
		for g: String in b.kind["makes"]:
			out[g] = float(b.kind["makes"][g]) * b.workers / float(b.kind["posts"]) * b.woods * pace(b)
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
		return "" if b.workers > 0 else "Nobody free to build it"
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
	if problem(b) == "" and b.done() and (b.kind.has("posts") or b.kind.has("trains")) and not b.linked:
		return "No road: half the work"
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
			b.built += dt * b.workers / b.crew() * pace(b)
			if b.done():
				layout += 1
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
