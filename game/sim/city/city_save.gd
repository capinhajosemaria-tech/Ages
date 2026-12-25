class_name CitySave
extends RefCounted
## The village as JSON and back. The map, the rules and the kinds of building come from the game's
## data, so a save holds only what the player did. Another format is not read (FORMAT goes up when it changes).

const FORMAT := 5
const DIR := "user://villages"
const MANUAL := "user://villages/village.json"
const AUTO := "user://villages/autosave.json"


static func to_dict(c: CitySim) -> Dictionary:
	var b: Array = []
	for x in c.buildings:
		b.append({"id": x.id, "kind": x.kind["id"], "x": x.at.x, "z": x.at.y, "angle": x.angle, "built": x.built, "open": x.open, "first": x.first, "fire": x.fire,
			"felled": x.felled, "training": x.training, "trainee": x.trainee})
	# Trees not standing: index -> when it is back (-1: never, something was built there).
	var trees := {}
	for i in c.map.trees.size():
		if c.map.tree_back[i] != 0.0:
			trees[str(i)] = -1.0 if is_inf(c.map.tree_back[i]) else c.map.tree_back[i]
	return {"format": FORMAT, "version": String(ProjectSettings.get_setting("application/config/version", "")),
		"saved": Time.get_datetime_string_from_system(false, true), "time": c.time, "people": c.people, "stock": c.stock.duplicate(),
		"groups": c.groups.duplicate(true), "raid": c.raid, "raid_report": c.raid_report.duplicate(true), "raids_past": c.raids_past, "raid_ended": c.raid_ended,
		"morale": c.morale, "cheer": c.cheer, "gloom": c._gloom, "next_id": c._next_id,
		"grow": c._grow, "hunger": c._hunger, "slow": c._slow, "buildings": b, "trees": trees,
		"points": c.roads.points.map(func(p: Vector2) -> Array: return [p.x, p.y]),
		"links": c.roads.links.map(func(l: Vector2i) -> Array: return [l.x, l.y]),
		"scout": {"at": [c.scout.at.x, c.scout.at.y], "to": [c.scout.to.x, c.scout.to.y], "moving": c.scout.moving},
		"sites": c.sites.to_dict(), "attacking": c.attacking, "chief": c.chief.duplicate(), "edict": c.edict, "edict_left": c.edict_left, "edict_rest": c.edict_rest, "all_hands": c.all_hands, "fire_due": c.fire_due, "known": c.known.duplicate(), "studying": c.studying, "studied": c.studied.duplicate(), "fog": c.fog.to_text()}


static func from_dict(d: Dictionary) -> CitySim:
	## Null when it was saved in another format.
	if int(d.get("format", 0)) != FORMAT:
		return null
	var c := CitySim.load_new()
	c.time = float(d["time"])
	c.people = int(d["people"])
	for g: String in c.stock:
		c.stock[g] = float(d["stock"].get(g, 0))
	for g: Dictionary in d["groups"]:
		c.groups.append({"id": int(g["id"]), "unit": String(g["unit"]), "size": int(g["size"])})
	c.raid = String(d["raid"])
	c.raid_report = d["raid_report"]
	c.raids_past = int(d["raids_past"])
	c.raid_ended = float(d["raid_ended"])
	c.morale = float(d["morale"])
	c.cheer = float(d["cheer"])
	c._gloom = float(d["gloom"])
	c._grow = float(d["grow"])
	c._hunger = float(d["hunger"])
	c._slow = float(d.get("slow", 0.0))
	c.buildings.clear()
	for x: Dictionary in d["buildings"]:
		if not c.kinds.has(x["kind"]):
			return null
		var b := CityBuilding.new()
		b.id = int(x["id"])
		b.kind = c.kinds[x["kind"]]
		b.at = Vector2(float(x["x"]), float(x["z"]))
		b.angle = float(x["angle"])
		b.built = float(x["built"])
		b.open = bool(x["open"])
		b.first = bool(x.get("first", false))
		b.fire = float(x["fire"])
		b.felled = float(x["felled"])
		b.training = float(x["training"])
		b.trainee = String(x["trainee"])
		c.buildings.append(b)
		c.fog.reveal(b.at, float(b.kind.get("sees", CitySim.BUILDING_KNOWN)) if b.done() else CitySim.BUILDING_KNOWN)
	c.map.tree_back.fill(0.0)
	for i: String in d["trees"]:
		c.map.tree_back[int(i)] = INF if float(d["trees"][i]) < 0.0 else float(d["trees"][i])
	c.roads = CityRoads.new()
	for p: Array in d["points"]:
		c.roads.points.append(Vector2(float(p[0]), float(p[1])))
	for l: Array in d["links"]:
		c.roads.links.append(Vector2i(int(l[0]), int(l[1])))
	c._next_id = int(d["next_id"])
	c.known.assign(d["known"])
	c.chief = d["chief"]
	c.edict = String(d["edict"])
	c.edict_left = float(d["edict_left"])
	c.edict_rest = float(d["edict_rest"])
	c.all_hands = bool(d["all_hands"])
	c.fire_due = float(d["fire_due"])
	c.studying = String(d["studying"])
	c.studied = d["studied"]
	# Saves before the scout (0.2.5.4) have none of this: he starts at the village, and nothing is found yet.
	var sc: Dictionary = d.get("scout", {})
	if not sc.is_empty():
		c.scout.at = Vector2(float(sc["at"][0]), float(sc["at"][1]))
		c.scout.to = Vector2(float(sc["to"][0]), float(sc["to"][1]))
		c.scout.moving = bool(sc["moving"])
	c.sites.load_dict(d.get("sites", {}))
	c.attacking = String(d.get("attacking", ""))
	c.scout.walk(0.0, c.fog)
	# Until 0.2.5.9 a save forgot the land the scout had walked over.
	if d.has("fog"):
		c.fog.load_text(String(d["fog"]))
	c.trees_changed = true
	c.layout += 1
	c.refresh()
	return c


static func write(c: CitySim, path := MANUAL) -> String:
	## "" when saved, else what went wrong.
	DirAccess.make_dir_recursive_absolute(DIR)
	# Written beside and then swapped in, so a crash half way never costs the old save.
	var f := FileAccess.open(path + ".new", FileAccess.WRITE)
	if f == null:
		return "Could not write the save"
	f.store_string(JSON.stringify(to_dict(c), " ", true, true))
	f.close()
	return "" if DirAccess.rename_absolute(path + ".new", path) == OK else "Could not write the save"


static func read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return d if d is Dictionary else {}


static func newest() -> String:
	## The save to go on from: the later of the player's own and the automatic one, "" without any.
	var best := ""
	var at := 0
	for path in [MANUAL, AUTO]:
		if int(read(path).get("format", 0)) == FORMAT and FileAccess.get_modified_time(path) >= at:
			at = FileAccess.get_modified_time(path)
			best = path
	return best
