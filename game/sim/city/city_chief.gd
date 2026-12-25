class_name CityChief
extends CityLore
## The Chieftain of the tribe: whether he goes along to battles and what he does there, and the edicts he
## gives at home, one at a time (data/<age>/edicts.json). Who falls in battle is gone for good; the elders
## speak for him then, so the edicts stay.


func set_ability(id: String) -> void:
	## What he does in a battle: "war_cry" or "chiefs_charge" (José, 2026-12-25: the player chooses).
	chief["ability"] = id


func set_goes(on: bool) -> void:
	chief["goes"] = on


func edict_problem(id: String) -> String:
	if edict == id:
		return "It is in force"
	if edict != "":
		return "One at a time: %s holds" % edicts[edict]["name"]
	if edict_rest > 0.0:
		return "The people need a rest from orders: %d s" % ceili(edict_rest)
	return missing(edicts[id]["cost"])


func give_edict(id: String) -> String:
	var why := edict_problem(id)
	if why == "":
		_pay(edicts[id]["cost"])
		edict = id
		edict_left = _r("edict_time")
		events.append({"type": "edict", "id": id})
		refresh()
	return why


func _rule(dt: float) -> bool:
	## The edict runs out. True when it does.
	if edict == "":
		edict_rest = maxf(0.0, edict_rest - dt)
		return false
	edict_left -= dt
	if edict_left > 0.0:
		return false
	events.append({"type": "edict_over", "id": edict})
	edict = ""
	edict_left = 0.0
	edict_rest = _r("edict_rest")
	return true
