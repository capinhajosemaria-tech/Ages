class_name CityLife
extends CityWork
## How the people feel, and the families that come and leave because of it.


func moods() -> Array:
	## What lifts and lowers the morale now: [[words, points], ...]. Together with the 50 it starts from
	## they are where it is going.
	var r: Dictionary = rules["morale"]
	var out: Array = []
	if stock["food"] <= 0.0:
		out.append(["Nothing to eat", float(r["hungry"])])
	else:
		out.append(["Everybody eats", float(r["fed"])])
		if stock["food"] >= used("food") * float(r["plenty_minutes"]):
			out.append(["Food put by", float(r["plenty"])])
	out.append(["Warm hides to wear", float(r["warm"])] if stock["hides"] > 0.0 else ["No hides to wear", float(r["cold"])])
	if buildings.any(func(b: CityBuilding) -> bool: return b.done() and b.kind["id"] == "well"):
		out.append(["Clean water", float(r["water"])])
	var houses := buildings.filter(func(b: CityBuilding) -> bool: return b.done() and b.kind.has("houses"))
	var far := houses.filter(func(b: CityBuilding) -> bool: return not b.linked).size()
	if far > 0:
		out.append(["Homes without a road", float(r["no_road"]) * far / houses.size()])
	if people > homes():
		out.append(["Some have no home", float(r["homeless"])])
	if edict != "" and edicts[edict].has("morale"):
		out.append([edicts[edict]["name"], float(edicts[edict]["morale"])])
	if absf(cheer) >= 0.5:
		out.append(["Proud of a victory" if cheer > 0.0 else "Mourning a defeat", cheer])
	return out


func heading() -> float:
	## Where the morale is going.
	var n := 50.0
	for m: Array in moods():
		n += float(m[1])
	return clampf(n, 0.0, 100.0)


func content() -> bool:
	return morale >= float(rules["morale"]["welcome"])


func _feel(dt: float) -> void:
	var r: Dictionary = rules["morale"]
	morale = move_toward(morale, heading(), float(r["a_minute"]) * dt / 60.0)
	cheer = move_toward(cheer, 0.0, float(r["forgets"]) * dt / 60.0)


func _live(dt: float) -> bool:
	## Families that come, and people who leave when there is nothing to eat or nothing to hope for.
	## True if someone came or went.
	_feel(dt)
	var sad := morale < float(rules["morale"]["leaving"])
	if stock["food"] <= 0.0:
		_grow = 0.0
		if _hunger == 0.0:
			events.append({"type": "hunger"})
		_hunger += dt
		if _hunger >= _r("hunger_time"):
			_hunger = 0.001
			return _one_leaves("There is nothing to eat")
		return false
	_hunger = 0.0
	_gloom = _gloom + dt if sad else 0.0
	if _gloom >= _r("gloom_time"):
		_gloom = 0.001
		return _one_leaves("The village has lost heart")
	if people < homes() and content() and stock["food"] >= used("food") * _r("grow_food_minutes"):
		_grow += dt
		if _grow >= _r("grow_time"):
			_grow = 0.0
			var n := mini(int(_r("family")), homes() - people)
			people += n
			events.append({"type": "arrived", "people": n})
			return true
	return false


func _one_leaves(why: String) -> bool:
	if people <= warriors() or people <= 2:
		return false
	people -= 1
	events.append({"type": "left", "why": why})
	return true
