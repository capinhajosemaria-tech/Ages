class_name BattleSetup
extends RefCounted
## Builds a battle setup from army lists chosen on the setup screen.
## An army is an Array of {"unit": id, "groups": n, "size": men, "rank": "recruit"}.
## Melee troops form the front row, ranged troops the row behind; the enemy is mirrored.

const FRONT_Z := 38.0
const BACK_Z := 45.0
const SPACING := 12.0
const ROW_GAP := 7.0
## Between the two armies' deploy lines (battle_rules deploy_gap).
const DEPLOY_GAP := 12.0


const LAYOUTS := ["line", "wide", "deep", "wings", "left", "right", "scattered"]


static func build(base: Dictionary, units: Dictionary, armies: Array, layouts: Array = []) -> Dictionary:
	var setup := base.duplicate(true)
	var teams: Array = setup.get("teams", [{}, {}])
	while teams.size() < 2:
		teams.append({})
	for team in 2:
		var side := 1.0 if team == 0 else -1.0
		var front: Array = []
		var back: Array = []
		for entry: Dictionary in armies[team]:
			var unit: Dictionary = units.get(entry.get("unit", ""), {})
			if unit.is_empty():
				continue
			for i in int(entry.get("groups", 1)):
				var g := {"unit": entry["unit"], "size": int(entry.get("size", 6)), "rank": String(entry.get("rank", "recruit"))}
				if entry.has("era"):
					g["era"] = entry["era"]
				elif unit.has("_era"):
					g["era"] = unit["_era"]
				if float(unit.get("range", 0)) > 0.0:
					back.append(g)
				else:
					front.append(g)
		var placed: Array = []
		var spawns: Dictionary = base.get("spawn", {})
		var me: Dictionary = spawns.get("player" if team == 0 else "enemy", {})
		var other: Dictionary = spawns.get("enemy" if team == 0 else "player", {})
		var centre := Vector2(float(me.get("x", 0)), float(me.get("z", side * FRONT_Z)))
		var toward := Vector2(float(other.get("x", 0)), float(other.get("z", -side * FRONT_Z))) - centre
		var facing := toward.normalized() if toward.length() > 0.1 else Vector2(0, -side)
		var right := Vector2(-facing.y, facing.x)
		var layout := String(layouts[team]) if team < layouts.size() else "line"
		var width := float(me.get("width", 60))
		var half := float(base.get("map", {}).get("size", 120)) * 0.5 - 6.0
		match layout:
			"wide":
				width = minf(width * 2.2, half * 1.8)
			"deep":
				width = 0.0
			"left":
				centre -= right * width * 0.7
			"right":
				centre += right * width * 0.7
		var per_row := maxi(1, int(width / SPACING) + 1)
		var all: Array = front + back
		if layout == "wings":
			# Two wings with an open centre; missile troops behind each wing.
			for i in all.size():
				var g: Dictionary = all[i]
				var wing := -1.0 if i % 2 == 0 else 1.0
				var slot := i / 2
				var row := slot / 2
				var p := centre + right * wing * (width * 0.5 + 6.0 + float(slot % 2) * SPACING) - facing * ROW_GAP * row
				g["x"] = p.x
				g["z"] = p.y
				placed.append(g)
		elif layout == "scattered":
			# Spread over our part of the map, a different pattern each seed.
			var rng := RandomNumberGenerator.new()
			rng.seed = int(base.get("seed", 1)) * 7 + team
			for g: Dictionary in all:
				var p := centre + right * rng.randf_range(-half * 0.8, half * 0.8) - facing * rng.randf_range(-6.0, 26.0)
				g["x"] = clampf(p.x, -half, half)
				g["z"] = clampf(p.y, -half, half)
				placed.append(g)
		else:
			var row_i := 0
			for list: Array in [front, back]:
				var i := 0
				while i < list.size():
					var n := mini(per_row, list.size() - i)
					for k in n:
						var g: Dictionary = list[i + k]
						var gap := maxf(SPACING, width / maxf(1.0, n - 1)) if layout == "wide" else SPACING
						var p := centre + right * (float(k) - (n - 1) * 0.5) * gap - facing * ROW_GAP * row_i
						g["x"] = clampf(p.x, -half, half)
						g["z"] = clampf(p.y, -half, half)
						placed.append(g)
					i += n
					row_i += 1
		var t: Dictionary = teams[team]
		t["groups"] = placed
		teams[team] = t
	setup["teams"] = teams
	return setup


static func turned(setup: Dictionary) -> Dictionary:
	## The same battlefield turned half round (0.2.4): the player always fights from the south, so to
	## give him the fort that lies in the north the whole map turns, armies and all.
	var out: Dictionary = _turn(setup.duplicate(true))
	var spawn: Dictionary = out.get("spawn", {})
	if spawn.has("player") and spawn.has("enemy"):
		out["spawn"] = {"player": spawn["enemy"], "enemy": spawn["player"]}
	if out.has("deploy_line"):
		out["deploy_line"] = DEPLOY_GAP - float(out["deploy_line"])
	return out


static func _turn(v: Variant) -> Variant:
	if v is Dictionary:
		for key: String in v:
			if key in ["x", "z"]:
				v[key] = -float(v[key])
			elif key == "points" or key == "face":
				v[key] = _turn_points(v[key])
			else:
				v[key] = _turn(v[key])
	elif v is Array:
		for i in v.size():
			v[i] = _turn(v[i])
	return v


static func _turn_points(v: Array) -> Array:
	## [x, z, ...] or a list of them.
	if not v.is_empty() and v[0] is Array:
		return v.map(_turn_points)
	var out := v.duplicate()
	for i in 2:
		out[i] = -float(out[i])
	return out


static func count_men(army: Array) -> int:
	var n := 0
	for e: Dictionary in army:
		n += int(e.get("groups", 1)) * int(e.get("size", 6))
	return n
