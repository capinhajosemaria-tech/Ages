class_name CityRaids
extends CityArmy
## The raiders: when they come, how many, the battle handed over and what it leaves behind
## (data/common/city/raids.json).


func plan() -> Dictionary:
	## The next raid: {id, rumour, warning, arrives (village time), groups, loot, plunder, burns}. The first
	## ones are written down; after them one comes every so often, each a little stronger.
	var list: Array = rules["raids"]["first"]
	if raids_past < list.size():
		return list[raids_past]
	var later: Dictionary = rules["raids"]["later"]
	var out := later.duplicate(true)
	out["arrives"] = raid_ended + float(later["every"])
	out["warning"] = out["arrives"] - float(later["warned"])
	out["rumour"] = out["warning"]
	var more := raids_past - list.size()
	for i in more:
		var g: Dictionary = out["groups"][i % (out["groups"] as Array).size()]
		g["size"] = mini(int(g["size"]) + 1, int(later["most"]))
	return out


func raiders() -> int:
	var n := 0
	for g: Dictionary in plan()["groups"]:
		n += int(g["size"])
	return n


func raid_in() -> float:
	## Seconds until the raiders are here.
	return maxf(0.0, float(plan()["arrives"]) - time)


func warned_at() -> float:
	## When their coming is known for certain: earlier with a Watch Tower.
	return float(plan()["warning"]) - (_r("tower_warns") if stands("watch_tower") else 0.0)


func stands(kind: String) -> bool:
	return buildings.any(func(b: CityBuilding) -> bool: return b.done() and b.kind["id"] == kind)


func _watch_for_raiders() -> void:
	var r := plan()
	var next := raid
	if raid == "quiet" and time >= float(r["rumour"]):
		next = "rumour"
	elif raid == "rumour" and time >= warned_at():
		next = "warning"
	elif raid == "warning" and time >= float(r["arrives"]):
		next = "arrived"
	if next != raid:
		raid = next
		events.append({"type": "raid", "stage": raid, "id": r["id"], "words": r.get(raid + "_words", "")})


func encounter() -> Dictionary:
	## What the battle needs to know: the ground, both armies where they start, and how the AI plays.
	var r := plan()
	return {"name": r["name"], "map_file": rules["raids"]["map_palisade" if stands("palisade") else "map"], "teams": [_our_groups(), _foes(r["groups"])], "attacker": "enemy",
		"ai_style": r["ai_style"], "difficulty": r["difficulty"]}


static func _foes(groups_there: Array) -> Array:
	var out: Array = []
	for g: Dictionary in groups_there:
		out.append({"unit": g["unit"], "size": int(g["size"]), "x": float(g["x"]), "z": float(g["z"]), "files": 4, "face": [0, 1], "rank": "recruit", "era": "tribal"})
	return out


func raid_over(won: bool, survivors: int, lived := {}, chief_fell := false) -> Dictionary:
	## The outcome comes home: the dead are gone from the people, the survivors close ranks, and the
	## stores gain the raiders' loot or lose what they carried off. Returns the report.
	if raid != "arrived":
		return raid_report
	var r := plan()
	var fell := _close_ranks(survivors, lived, chief_fell)
	raid_report = {"id": r["id"], "won": won, "dead": fell["dead"], "survivors": fell["survivors"], "goods": {}, "burned": "", "chief_fell": chief_fell}
	cheer = float(rules["morale"]["victory" if won else "defeat"]) + (float(rules["morale"]["chief_fell"]) if chief_fell else 0.0)
	if won:
		var had := stock.duplicate()
		gain(r["loot"])
		for g: String in r["loot"]:
			raid_report["goods"][g] = roundi(stock[g] - float(had[g]))
	else:
		for g: String in GOODS:
			var gone := floorf(stock[g] * float(r["plunder"]))
			stock[g] -= gone
			raid_report["goods"][g] = -int(gone)
		for i in range(buildings.size() - 1, 0, -1):
			if buildings[i].kind["id"] == "hut" and bool(r["burns"]):
				raid_report["burned"] = "Hut"
				buildings.remove_at(i)
				layout += 1
				break
	raid = "quiet"
	raids_past += 1
	raid_ended = time
	refresh()
	return raid_report
