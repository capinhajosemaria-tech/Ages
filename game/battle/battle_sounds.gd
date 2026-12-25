class_name BattleSounds
extends Node
## What a battle sounds like: every blow, shot and fall, quieter the farther it is from the camera, and the
## air of the place (wind, birds before the fight, the river). It lives and ends with its battle.

const LOOK := 0.25

var sim: BattleSim
var _views: BattleViews
var _sfx: SfxPlayer
var _next := 0.0


func setup(battle_sim: BattleSim, views: BattleViews) -> void:
	sim = battle_sim
	_views = views


func _ready() -> void:
	_sfx = get_node_or_null("/root/Sfx") as SfxPlayer


static func name_of(e: Dictionary) -> String:
	## The sound (common/sfx.json, "events") of something that happened, "" for none.
	match String(e["type"]):
		"hit":
			return "hit" if not e.get("missile", false) else ("struck" if e.get("stone", false) else "pierced")
		"block":
			return "block" if not e.get("missile", false) else ("struck" if e.get("stone", false) else "arrow_blocked")
		"death", "charge", "gate_broken":
			return String(e["type"])
		"shot":
			return "sling_shot" if e["unit"] == "slinger" else "bow_shot"
		"gate_hit":
			return "gate_ram" if e["ram"] else "gate_hit"
		"ability":
			return "war_cry" if e["id"] == "war_cry" else ""
	return ""


func hear(e: Dictionary) -> void:
	var what := name_of(e)
	if what == "" or _sfx == null:
		return
	var at: Variant = null
	if e.has("soldier"):
		at = _views.pos3((e["soldier"] as BattleSoldier).pos)
	elif e["type"] == "shot":
		at = e["from"]
	elif e.has("group"):
		at = _views.pos3((e["group"] as BattleGroup).anchor)
	_sfx.play(what, _far(at))


func landed(at: Vector3, stone: bool) -> void:
	## A missile that hit nobody.
	if _sfx != null:
		_sfx.play("stone_down" if stone else "arrow_down", _far(at))


func _far(at: Variant) -> float:
	var cam := get_viewport().get_camera_3d()
	return SfxPlayer.far(cam.global_position.distance_to(at)) if cam != null and at != null else 0.0


func _process(delta: float) -> void:
	_next -= delta
	if _next > 0.0 or _sfx == null or sim == null:
		return
	_next = LOOK
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var at := Vector2(cam.global_position.x, cam.global_position.z)
	_sfx.hold("wind", 0.6)
	_sfx.hold("birds", (1.0 - Hearth.lamp) * (0.8 if sim.phase == "deploy" else 0.25))
	_sfx.hold("river", CitySounds.water_round(at, 22.0, func(p: Vector2) -> float: return -1.0 if sim.terrain.in_river(p) else 1.0))
