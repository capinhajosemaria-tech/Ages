class_name CityFire
extends CityChief
## Fire, the crisis of the wooden ages (DESIGN: it spreads between houses that stand close; space between them
## and wells keep it away). One breaks out now and then. Near a Well it is put out at once by itself. Elsewhere
## the player calls everybody to carry water: all other work stops until it is out. Left alone the house
## burns down, and what stands close catches fire. Numbers in rules.json, "fire".


func burning() -> Array[CityBuilding]:
	return buildings.filter(func(b: CityBuilding) -> bool: return b.fire > 0.0)


func has_water(b: CityBuilding) -> bool:
	## A Well stands near enough.
	return buildings.any(func(x: CityBuilding) -> bool: return x.done() and x.kind["id"] == "well" and x.at.distance_to(b.at) <= float(rules["fire"]["well_reach"]))


func call_hands(on := true) -> void:
	## Everybody to the fire, or back to work.
	all_hands = on
	refresh()


func gap(a: CityBuilding, b: CityBuilding) -> float:
	## Metres between two houses.
	var best := INF
	for p in a.corners():
		best = minf(best, _off(p, b))
	for p in b.corners():
		best = minf(best, _off(p, a))
	return best


static func _off(p: Vector2, b: CityBuilding) -> float:
	var l := (p - b.at).rotated(-b.angle).abs() - b.size() * 0.5
	return Vector2(maxf(l.x, 0.0), maxf(l.y, 0.0)).length()


func set_fire(b: CityBuilding) -> void:
	if b.fire <= 0.0:
		b.fire = float(rules["fire"]["begins"])
		events.append({"type": "fire", "building": b, "water": has_water(b)})


func _burn(dt: float) -> bool:
	## True when a fire began or ended.
	var f: Dictionary = rules["fire"]
	var now := burning()
	if now.is_empty():
		all_hands = false
		if fire_due == 0.0:
			fire_due = float(f["first"]) + hash([people, layout]) % int(f["spread_out"])
		if time < fire_due:
			return false
		# Never while raiders are near: one trouble at a time.
		var may := buildings.filter(func(b: CityBuilding) -> bool: return b.done() and not b.kind["id"] in ["chief_hut", "well", "quarry"])
		if raid == "warning" or (raids_past > 0 and time < raid_ended + float(f["after_raid"])) or may.size() < int(f["houses"]):
			fire_due = time + 60.0
			return false
		fire_due = time + float(f["every"]) + hash([int(time), people]) % int(f["spread_out"])
		set_fire(may[hash([int(time), may.size(), people]) % may.size()])
		return true
	var changed := false
	for b in now:
		var water := has_water(b)
		if water or bucket_men() > 0:
			var men := clampf(bucket_men() / float(f["men"]), 0.25, 1.0)
			b.fire -= dt / float(f["well_time"] if water else f["hands_time"]) * (1.0 if water else men)
			if b.fire <= 0.0:
				b.fire = 0.0
				changed = true
				events.append({"type": "fire_out", "building": b})
			continue
		var before := b.fire
		b.fire += dt / float(f["burns_down"])
		if before < float(f["leaps_at"]) and b.fire >= float(f["leaps_at"]):
			for x in buildings:
				if x.fire <= 0.0 and x.done() and x.kind["id"] != "chief_hut" and gap(b, x) <= float(f["spreads"]):
					set_fire(x)
		if b.fire >= 1.0:
			buildings.erase(b)
			layout += 1
			changed = true
			events.append({"type": "burned", "name": b.kind["name"]})
	return changed
