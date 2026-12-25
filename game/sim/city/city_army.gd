class_name CityArmy
extends CityLife
## The warriors of the village: training, how they stand in a battle and who comes home.


func trainable() -> Array:
	## The troops of the War Camp the village knows how to train.
	return (kinds["war_camp"]["trains"] as Array).filter(func(u: String) -> bool: return opened(u))


func train_problem(b: CityBuilding, unit := "spear_warrior") -> String:
	if not b.done():
		return "Still being built"
	if problem(b) != "":
		return problem(b)
	if b.training > 0.0:
		return "Already training"
	if not opened(unit):
		return "The elders must learn %s first" % techs[_keys[unit]]["name"]
	if _bands_with(unit) > band_limit():
		return "The tribe can keep %d bands of %d" % [band_limit(), band_size()]
	if people - warriors() < _recruits():
		return "Needs %d people" % _recruits()
	if warriors() + _recruits() > people * _r("under_arms") * ruled("bear_arms"):
		return "Too few would be left to work"
	return missing(train_cost(unit))


func train_cost(unit: String) -> Dictionary:
	var out: Dictionary = rules["train_cost"][unit]
	if ruled("arms") != 1.0:
		out = out.duplicate()
		for g: String in out:
			out[g] = ceilf(float(out[g]) * ruled("arms"))
	return out


func men_of(unit: String) -> int:
	## Of this troop, those in training too.
	var n := 0
	for g in groups:
		n += int(g["size"]) if g["unit"] == unit else 0
	for b in buildings:
		n += _recruits() if b.training > 0.0 and b.trainee == unit else 0
	return n


func _bands_with(unit: String) -> int:
	## How many bands there would be with more of this troop: men of one kind fill a band before the next begins.
	var n := 0
	for u: String in kinds["war_camp"]["trains"]:
		n += ceili((men_of(u) + (_recruits() if u == unit else 0)) / float(band_size()))
	return n


func band_limit() -> int:
	return int(_r("max_groups"))


func band_size() -> int:
	## The most men in a band.
	return int(_r("group_size"))


func _recruits() -> int:
	## How many are trained at a time.
	return int(_r("recruits"))


func train(b: CityBuilding, unit := "spear_warrior") -> String:
	## Four more of a troop: they fill its band first, then begin another.
	var why := train_problem(b, unit)
	if why != "":
		return why
	_pay(train_cost(unit))
	b.training = _r("train_time") / ruled("drills")
	b.trainee = unit
	refresh()
	return ""


func _drill(dt: float) -> bool:
	## The groups in training. True when one is ready.
	var changed := false
	for b in buildings:
		if b.training > 0.0:
			b.training = maxf(0.0, b.training - dt * pace(b))
			if b.training == 0.0:
				_muster(b.trainee, _recruits())
				events.append({"type": "trained", "unit": b.trainee, "at": b.at})
				changed = true
	return changed


func _muster(unit: String, men: int) -> void:
	for g in groups:
		if g["unit"] == unit and men > 0:
			var more := mini(men, band_size() - int(g["size"]))
			g["size"] = int(g["size"]) + more
			men -= more
	while men > 0:
		groups.append({"id": _next_id, "unit": unit, "size": mini(men, band_size())})
		_next_id += 1
		men -= band_size()


func disband(id: int) -> void:
	## A band lays down its weapons: its men go back to work.
	if raid != "arrived":
		groups.assign(groups.filter(func(g: Dictionary) -> bool: return int(g["id"]) != id))
		refresh()


func _our_groups() -> Array:
	## Our warriors as a battle team, standing in a line on the village's side.
	var mine: Array = []
	var his := _chiefs_band()
	for i in groups.size():
		mine.append({"unit": groups[i]["unit"], "size": int(groups[i]["size"]), "x": (i - (groups.size() - 1) * 0.5) * 9.0, "z": 24.0,
			"files": 4, "face": [0, -1], "rank": "recruit", "era": "tribal"})
		if i == his:
			mine[-1]["chief"] = chief["ability"]
	return mine


func _chiefs_band() -> int:
	## The band he walks with: the first of spears, else the first there is; -1 when he stays at home.
	if not chief["alive"] or not chief["goes"]:
		return -1
	for i in groups.size():
		if groups[i]["unit"] == "spear_warrior":
			return i
	return -1 if groups.is_empty() else 0


func _close_ranks(survivors: int, lived := {}, chief_fell := false) -> Dictionary:
	## The survivors of a battle close ranks, and the dead leave the people. lived: how many of each troop,
	## when the battle tells. Returns {dead, survivors}.
	var before := {}
	var all := 0
	for g in groups:
		before[g["unit"]] = int(before.get(g["unit"], 0)) + int(g["size"])
		all += int(g["size"])
	survivors = clampi(survivors, 0, all)
	var left := survivors
	groups.clear()
	for unit: String in before:
		var n := mini(left, mini(before[unit], int(lived.get(unit, before[unit]))))
		_muster(unit, n)
		left -= n
	people -= all - survivors
	if chief_fell:
		chief["alive"] = false
	return {"dead": all - survivors, "survivors": survivors}
