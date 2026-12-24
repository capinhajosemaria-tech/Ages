class_name GameData
extends RefCounted
## All game numbers, read from res://data. One folder per age plus common/.
## Rules (sim/) read from here; nothing in sim/ hard-codes a number that belongs to balance.

const DATA_DIR := "res://data"

## Age ids in order, oldest first.
var era_order: Array[String] = []
## Age id -> age record from data/common/eras.json.
var eras: Dictionary = {}
## Age id -> Array of unit records from data/<age>/units.json (the roster of that age).
var rosters: Dictionary = {}
## Unit id -> newest unit record with that id (a unit kept across ages is upgraded).
var units: Dictionary = {}
## Siege engines (data/common/siege_units.json): troops of no single age.
var engines: Array[Dictionary] = []
## Resource id -> resource record from data/common/resources.json.
var resources: Dictionary = {}
## Age id -> mission record from data/common/missions.json.
var missions: Dictionary = {}
## Ability id -> ability record from data/common/abilities.json.
var abilities: Dictionary = {}
## Game minutes per in-game year at 1x speed.
var minutes_per_year: float = 5.0

## zé's own numbers from the Unit stats screen (0.1.26 test mode): {"units": {id: {key: value}},
## "abilities": {id: {key: value}}, "rules": {key: value}}. Only the game applies them
## (use_user_stats); tests and tools read the data as it is.
const USER_STATS := "user://stats.json"
const STATS_FORMAT := 2
static var use_user_stats := false


static func load_all() -> GameData:
	var d := GameData.new()
	var common := _read_json(DATA_DIR + "/common/eras.json")
	d.minutes_per_year = float(common.get("game_minutes_per_year", 5))
	for era: Dictionary in common.get("eras", []):
		var id: String = era["id"]
		d.era_order.append(id)
		d.eras[id] = era
		d.rosters[id] = []
		var units_path := "%s/%s/units.json" % [DATA_DIR, era["folder"]]
		if FileAccess.file_exists(units_path):
			for unit: Dictionary in _read_json(units_path).get("units", []):
				unit["era"] = id
				d.rosters[id].append(unit)
				d.units[unit["id"]] = unit
	# Siege engines belong to no single age.
	for unit: Dictionary in _read_json(DATA_DIR + "/common/siege_units.json").get("units", []):
		d.engines.append(unit)
		d.units[unit["id"]] = unit
	for res: Dictionary in _read_json(DATA_DIR + "/common/resources.json").get("resources", []):
		d.resources[res["id"]] = res
	for a: Dictionary in _read_json(DATA_DIR + "/common/abilities.json").get("abilities", []):
		d.abilities[a["id"]] = a
	for m: Dictionary in _read_json(DATA_DIR + "/common/missions.json").get("missions", []):
		d.missions[m["era"]] = m
	if use_user_stats:
		d.apply_stats(user_stats())
	return d


static func user_stats(path := USER_STATS) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(parsed) != TYPE_DICTIONARY:
		return {}
	if int(parsed.get("format", 1)) < STATS_FORMAT:
		# Numbers saved before 0.1.28: zé's became the game's own then, and these would put back the
		# ones he changed since (fight_min, critical shots). Kept beside it, no longer used.
		DirAccess.rename_absolute(path, path.get_basename() + "-before-0.1.28.json")
		return {}
	return parsed


func apply_stats(stats: Dictionary) -> void:
	## Puts zé's numbers over the data's: units in every age's roster, and abilities.
	var u: Dictionary = stats.get("units", {})
	for id: String in u:
		for rec in engines:
			if rec["id"] == id:
				rec.merge(u[id], true)
		for era: String in rosters:
			for rec: Dictionary in rosters[era]:
				if rec["id"] == id:
					rec.merge(u[id], true)
	var a: Dictionary = stats.get("abilities", {})
	for id: String in a:
		if abilities.has(id):
			(abilities[id] as Dictionary).merge(a[id], true)


func era_index(era_id: String) -> int:
	return era_order.find(era_id)


func army_limit(era_id: String) -> Vector2i:
	## (groups on the field at once, soldiers per group) in a battle of this age.
	var era: Dictionary = eras.get(era_id, {})
	return Vector2i(int(era.get("groups", 0)), int(era.get("group_size", 0)))


func is_active(res_id: String, era_id: String) -> bool:
	## True if the resource exists in the economy during this age.
	var r: Dictionary = resources.get(res_id, {})
	if r.is_empty():
		return false
	var i := era_index(era_id)
	var last := era_index(r["until"]) if r.has("until") else era_order.size() - 1
	return i >= era_index(r["from"]) and i <= last


func is_bought_only(res_id: String, era_id: String) -> bool:
	## True if the city cannot produce it in this age (only trade brings it).
	if not is_active(res_id, era_id):
		return false
	var b: String = resources[res_id].get("bought_until", "")
	return b == "all" or (b != "" and era_index(era_id) <= era_index(b))


func active_resources(era_id: String) -> Array[String]:
	var out: Array[String] = []
	for id: String in resources:
		if is_active(id, era_id):
			out.append(id)
	return out


func bought_only_resources(era_id: String) -> Array[String]:
	var out: Array[String] = []
	for id: String in resources:
		if is_bought_only(id, era_id):
			out.append(id)
	return out


static func read_json(path: String) -> Dictionary:
	return _read_json(path)


static func _read_json(path: String) -> Dictionary:
	var text := FileAccess.get_file_as_string(path)
	if text.is_empty():
		push_error("GameData: cannot read %s" % path)
		return {}
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("GameData: %s is not a JSON object" % path)
		return {}
	return parsed
