class_name CityWork
extends CityBuild
## Who works where, and what comes in and goes out.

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
	# With food for more than two minutes put by, part of the hands may leave it for other work: a village
	# full of warriors would otherwise never cut another tree.
	var eaten := used("food")
	var spare := maxf(0.0, float(stock["food"]) - eaten * 2.0) / 4.0
	var hands := {"free": maxi(0, people - warriors() - bucket_men()), "hungry": maxf(0.0, eaten * 1.1 - spare), "builders": maxi(2, int(people * _r("builders_most")))}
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
		if b.kind.has("lore") and studying == "":
			most = 0
	while hands["free"] > 0 and b.workers < most and (b.done() or hands["builders"] > 0) and not (only_hungry and hands["hungry"] <= 0.0):
		b.workers += 1
		hands["free"] -= 1
		if not b.done():
			hands["builders"] -= 1
		elif _feeds(b):
			hands["hungry"] -= float(b.kind["makes"]["food"]) / float(b.kind["posts"]) * b.woods * pace(b)


func pace(b: CityBuilding) -> float:
	## 1, or less for a house without a road: everything has to be carried over the grass.
	return spirit() * (1.0 if b.linked else _r("no_road"))


func spirit() -> float:
	## How well people work at this morale: 1 at half.
	var r: Dictionary = rules["morale"]
	return lerpf(float(r["work_low"]), 1.0, morale / 50.0) if morale < 50.0 else lerpf(1.0, float(r["work_high"]), morale / 50.0 - 1.0)


func makes(b: CityBuilding) -> Dictionary:
	## Goods a minute as things stand.
	var out := {}
	if b.done() and b.kind.has("makes") and b.fire <= 0.0:
		for g: String in b.kind["makes"]:
			out[g] = float(b.kind["makes"][g]) * b.workers / float(b.kind["posts"]) * b.woods * pace(b) * (_r("tracking") if _feeds(b) and "tracking" in known else 1.0) * ruled("gathers" if _feeds(b) else "works")
	return out


func made(good: String) -> float:
	## All that is brought in, a minute.
	var n := 0.0
	for b in buildings:
		n += float(makes(b).get(good, 0.0))
	return n


func used(good: String) -> float:
	## What the people eat and wear out, a minute.
	match good:
		"food":
			return people * _r("food_per_person")
		"hides":
			return people * _r("hides_per_person") if stock["hides"] > 0.0 or made("hides") > 0.0 else 0.0
	return 0.0


func spoiled(good: String) -> float:
	## Food that goes bad in the stores, a minute.
	return stock["food"] * _r("spoils_a_year") / (_r("year") / 60.0) if good == "food" else 0.0


func balance(good: String) -> float:
	## What comes in less what goes out, a minute.
	return made(good) - used(good) - spoiled(good)


func is_full(good: String) -> bool:
	return stock[good] >= limit(good) - 0.5


func lost(good: String) -> float:
	## What nobody can store: with full stores people live on what was just brought in, and the rest is
	## lost (José, 2026-12-25).
	return maxf(0.0, balance(good)) if is_full(good) else 0.0


func problem(b: CityBuilding) -> String:
	## Why it is not working as it should, "" when all is well.
	if b.fire > 0.0:
		return "On fire!"
	if not b.done():
		return "" if b.workers > 0 or idle() > 0 else "Nobody free to build it"
	if not b.open:
		return "Work stopped"
	if b.kind.has("lore") and studying == "":
		return ""
	if b.kind.has("posts"):
		if b.woods <= 0.0:
			return "No trees left nearby"
		if b.workers == 0:
			return "Nobody free to work here"
	return ""


func hint(b: CityBuilding) -> String:
	## A smaller trouble: it works, but not at its best, or its turn has not come.
	if not b.done():
		return "Waits for the builders" if b.workers == 0 and idle() > 0 else ""
	if problem(b) == "" and b.done() and (b.kind.has("posts") or b.kind.has("trains")) and not b.linked:
		return "No road: half the work"
	if problem(b) == "" and b.done() and b.kind.has("lore"):
		return "The elders wait for a question" if studying == "" and known.size() < techs.size() else ""
	if problem(b) == "" and b.done() and b.kind.has("makes"):
		if b.woods < 0.6:
			return "Few trees left nearby"
		if b.workers < int(b.kind["posts"]):
			return "Short of workers"
		for g: String in b.kind["makes"]:
			if not is_full(g):
				return ""
		return "The stores are full"
	return ""


func _work(dt: float) -> bool:
	## Every building goes up or brings in its goods. True when one of them has finished something.
	var changed := false
	for b in buildings:
		if b.fire > 0.0:
			continue
		if not b.done():
			b.built += dt * b.workers / b.crew() * pace(b) * ruled("builds")
			if b.done():
				layout += 1
				fog.reveal(b.at, float(b.kind.get("sees", BUILDING_KNOWN)))
				events.append({"type": "built", "building": b})
				changed = true
			continue
		if b.kind.get("fells", false):
			b.felled += float(makes(b)["wood"]) * dt / 60.0
		if b.felled >= _r("tree_wood"):
			b.felled -= _r("tree_wood")
			var i := map.nearest_tree(b.at, float(b.kind["reach"]))
			if i >= 0:
				map.tree_back[i] = time + _r("tree_regrow")
				trees_changed = true
	for g: String in GOODS:
		# What is brought in is used first; only what is left over must find room.
		stock[g] = clampf(stock[g] + balance(g) * dt / 60.0, 0.0, maxf(limit(g), stock[g] - 1.0 * dt))
	return changed


func _grow_back() -> void:
	## Felled trees whose time has come stand again.
	for i in map.trees.size():
		if map.tree_back[i] > 0.0 and map.tree_back[i] <= time:
			map.tree_back[i] = 0.0
			trees_changed = true
