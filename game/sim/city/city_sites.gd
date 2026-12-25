class_name CitySites
extends RefCounted
## Places the scout can find in the unknown land: ruins with a treasure (taken at once), deposits of stone
## to dig, and bandit camps that guard one (beaten in a battle). A site is found when the scout comes within reach of it.
## Pure rules; the data is in data/common/city/sites.json.

var list: Array[Dictionary] = []


static func from_data(data: Dictionary) -> CitySites:
	var s := CitySites.new()
	for kind: Array in [["ruins", "ruins"], ["camps", "camp"], ["deposits", "deposit"]]:
		for d: Dictionary in data.get(kind[0], []):
			s.list.append(_entry(d, kind[1]))
	return s


static func _entry(d: Dictionary, kind: String) -> Dictionary:
	var e := d.duplicate(true)
	e["kind"] = kind
	e["at"] = Vector2(float(d["x"]), float(d["z"]))
	e["found"] = false
	e["done"] = false
	return e


func get_site(id: String) -> Dictionary:
	for s in list:
		if s["id"] == id:
			return s
	return {}


func newly_found(pos: Vector2, reach: float) -> Array[Dictionary]:
	## The sites the scout has just come upon.
	var out: Array[Dictionary] = []
	for s in list:
		if not s["found"] and not s.has("needs") and pos.distance_to(s["at"]) <= reach:
			s["found"] = true
			out.append(s)
	return out


func camp_at(p: Vector2, reach: float) -> Dictionary:
	## A found camp that is not cleared yet, within reach of p. Empty when there is none.
	for s in list:
		if s["kind"] == "camp" and s["found"] and not s["done"] and p.distance_to(s["at"]) <= reach:
			return s
	return {}


func deposits(what: String) -> Array[Dictionary]:
	## Where it can be dug: deposits found, and those whose camp is cleared.
	var out: Array[Dictionary] = []
	for s in list:
		if s.get("deposit", "") == what and (s["done"] if s["kind"] == "camp" else s["found"]):
			out.append(s)
	return out


func to_dict() -> Dictionary:
	var out := {}
	for s in list:
		out[s["id"]] = {"found": s["found"], "done": s["done"]}
	return out


func load_dict(d: Dictionary) -> void:
	for s in list:
		var saved: Dictionary = d.get(s["id"], {})
		s["found"] = bool(saved.get("found", false))
		s["done"] = bool(saved.get("done", false))
