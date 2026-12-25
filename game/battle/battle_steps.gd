class_name BattleSteps
extends Node
## Footsteps per group, not per man: a group that moves gets a step every stride metres, shorter and
## faster at a charge. Quieter when the group is far from the camera and under the fighting.
## Pauses with the game (normal process mode). No sound in headless runs.

const MARCH_STRIDE := 1.4
const CHARGE_STRIDE := 0.9
const MAX_PER_FRAME := 6

var sim: BattleSim
var _views: BattleViews
var _last: Dictionary = {}
var _walked: Dictionary = {}


func setup(battle_sim: BattleSim, views: BattleViews) -> void:
	sim = battle_sim
	_views = views


func _process(delta: float) -> void:
	if sim == null or _views == null or delta <= 0.0 or DisplayServer.get_name() == "headless":
		return
	var sfx := get_node_or_null("/root/Sfx") as SfxPlayer
	if sfx == null:
		return
	var cam := get_viewport().get_camera_3d()
	var left := MAX_PER_FRAME
	for g: BattleGroup in sim.groups:
		if g.soldiers.is_empty():
			continue
		var at: Vector2 = g.anchor
		var id := g.id
		if not _last.has(id):
			_last[id] = at
			_walked[id] = 0.0
			continue
		_walked[id] = float(_walked[id]) + at.distance_to(_last[id])
		_last[id] = at
		var stride := CHARGE_STRIDE if g.charging else MARCH_STRIDE
		while float(_walked[id]) >= stride and left > 0:
			_walked[id] = float(_walked[id]) - stride
			left -= 1
			sfx.play_kind("step", _loudness(g, cam))
		_walked[id] = minf(float(_walked[id]), stride)


func _loudness(g: BattleGroup, cam: Camera3D) -> float:
	## Near the camera is loud, far is quiet; under the fighting it is held back.
	var db := 0.0
	if cam != null:
		var d := cam.global_position.distance_to(_views.pos3(g.anchor))
		db -= clampf(12.0 * (d - 15.0) / 85.0, 0.0, 12.0)
	if sim.time - g.last_contact < 3.0:
		db -= 8.0
	return db
