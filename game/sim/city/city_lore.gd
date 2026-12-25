class_name CityLore
extends CityRaids
## What the elders learn at their fire (tech.json of the age): one thing at a time, for time alone. Each
## asks something of the village first; its words:
##  stone               a deposit is known where a quarry may stand
##  people:15           so many people
##  built:hut:6         so many finished buildings of a kind
##  works:quarry        one of them at work
##  won:hunting_camp    that camp has been beaten
##  all                 everything else is known


func meets(words: String) -> bool:
	var part := words.split(":")
	match part[0]:
		"stone":
			return not sites.deposits("stone").is_empty()
		"people":
			return people >= int(part[1])
		"built":
			return buildings.filter(func(b: CityBuilding) -> bool: return b.done() and b.kind["id"] == part[1]).size() >= int(part[2])
		"works":
			return buildings.any(func(b: CityBuilding) -> bool: return b.done() and b.kind["id"] == part[1] and b.workers > 0)
		"won":
			return bool(sites.get_site(part[1]).get("done", false))
		"all":
			return techs.values().all(func(t: Dictionary) -> bool: return t.get("key", false) or String(t["id"]) in known)
	push_error("CityLore: nothing is known of \"%s\"" % words)
	return false


func asks(id: String) -> Array:
	## What it asks of the village: [[words for the player, done], ...]. First comes what must be known before.
	var out: Array = []
	if not techs[id].get("key", false):
		for before: String in techs[id]["after"]:
			out.append([techs[before]["name"], before in known])
	for a: Array in techs[id]["asks"]:
		out.append([a[1], meets(a[0])])
	return out


func study_problem(id: String) -> String:
	if id in known:
		return "The elders know this"
	if not stands("elders_fire"):
		return "Build the Elders' Fire first"
	for a: Array in asks(id):
		if not a[1]:
			return "Needs: %s" % a[0]
	return ""


func study(id: String) -> String:
	## The elders turn to this; what they had given to another is not lost.
	var why := study_problem(id)
	if why == "":
		studying = id
		refresh()
	return why


func studied_share(id: String) -> float:
	return 1.0 if id in known else float(studied.get(id, 0.0)) / float(techs[id]["time"])


func can_study() -> Array:
	## What they could turn to now.
	return techs.keys().filter(func(id: String) -> bool: return study_problem(id) == "")


func _think(dt: float) -> bool:
	if studying == "":
		return false
	var share := 0.0
	for b in buildings:
		if b.kind.has("lore") and b.done():
			share = maxf(share, pace(b) * b.workers / float(b.kind["posts"]))
	studied[studying] = float(studied.get(studying, 0.0)) + dt * share
	if studied[studying] < float(techs[studying]["time"]):
		return false
	known.append(studying)
	events.append({"type": "learned", "id": studying})
	for s: Dictionary in sites.list:
		# Some places only matter once the elders know enough: then everybody knows where they are.
		if s.get("needs", "") == studying and not s["found"]:
			s["found"] = true
			fog.reveal(s["at"], 40.0)
			events.append({"type": "found", "kind": s["kind"], "name": s["name"], "id": s["id"], "loot": {}, "mission": true, "at": s["at"]})
	studying = ""
	return true
