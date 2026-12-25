class_name CityArmy
extends CityWork
## The warriors of the village and the raiders: training, the battle handed over and what comes home.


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


func _drill(dt: float) -> bool:
	## The groups in training. True when one is ready.
	var changed := false
	for b in buildings:
		if b.training > 0.0:
			b.training = maxf(0.0, b.training - dt * pace(b))
			if b.training == 0.0:
				_trained(b)
				changed = true
	return changed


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
				layout += 1
				break
	raid = "over"
	refresh()
	return raid_report
