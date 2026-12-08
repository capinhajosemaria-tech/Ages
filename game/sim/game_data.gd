class_name GameData
extends RefCounted
## All game numbers, read from res://data. One folder per age plus common/.
## Rules (sim/) read from here; nothing in sim/ hard-codes a number that belongs to balance.

const DATA_DIR := "res://data"

## Age id -> age record from data/common/eras.json.
var eras: Dictionary = {}
## Unit id -> unit record, merged from every data/<age>/units.json.
var units: Dictionary = {}


static func load_all() -> GameData:
	var d := GameData.new()
	var era_list: Array = _read_json(DATA_DIR + "/common/eras.json").get("eras", [])
	for era: Dictionary in era_list:
		d.eras[era["id"]] = era
		var units_path := "%s/%s/units.json" % [DATA_DIR, era["folder"]]
		if FileAccess.file_exists(units_path):
			for unit: Dictionary in _read_json(units_path).get("units", []):
				unit["era"] = era["id"]
				d.units[unit["id"]] = unit
	return d


func army_limit(era_id: String) -> Vector2i:
	## (groups, soldiers per group) allowed in battle in this age.
	var era: Dictionary = eras.get(era_id, {})
	return Vector2i(int(era.get("groups", 0)), int(era.get("group_size", 0)))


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
