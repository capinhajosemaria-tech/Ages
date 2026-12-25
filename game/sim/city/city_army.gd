class_name CityArmy
extends CityLife
## The warriors of the village: training, how they stand in a battle and who comes home.


func train_problem(b: CityBuilding) -> String:
	if not b.done():
		return "Still being built"
	if problem(b) != "":
		return problem(b)
	if b.training > 0.0:
		return "Already training"
	if warriors() + _recruits() > _army_limit() * band_size():
		return "The tribe can keep %d bands of %d" % [_army_limit(), band_size()]
	if people - warriors() < _recruits():
		return "Needs %d people" % _recruits()
	if warriors() + _recruits() > people * _r("under_arms"):
		return "Too few would be left to work"
	return missing(rules["train_cost"])


func _army_limit() -> int:
	return int(rules.get("max_groups", 3))


func band_size() -> int:
	## The most men in a band.
	return int(_r("group_size"))


func _recruits() -> int:
	## How many are trained at a time.
	return int(_r("recruits"))


func train(b: CityBuilding) -> String:
	## A new band; once the tribe has as many as it may keep, new men join the smallest.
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
	if groups.size() < _army_limit():
		groups.append({"id": _next_id, "unit": String(b.kind["trains"]), "size": men})
		_next_id += 1
		men = 0
	while men > 0:
		var least := groups[0]
		for g in groups:
			if int(g["size"]) < int(least["size"]):
				least = g
		least["size"] = int(least["size"]) + 1
		men -= 1
	events.append({"type": "trained"})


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
		g["size"] = mini(left, band_size())
		left -= int(g["size"])
	groups.assign(groups.filter(func(g: Dictionary) -> bool: return int(g["size"]) > 0))
	people -= before - survivors
	return {"dead": before - survivors, "survivors": survivors}
