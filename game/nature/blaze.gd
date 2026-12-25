class_name Blaze
extends Node3D
## A house on fire: flames over its roof that grow with the fire, their light, sparks and black smoke.

const FLAMES := 90

var _flames: CPUParticles3D
var _smoke: CPUParticles3D
var _light: Hearth
var _power := 0.0


func spread(size: Vector2, top: float) -> void:
	## Over a house of this size whose roof ends at top. Call it once, before it is added.
	_flames = Hearth.flames(Vector3(0, top * 0.5, 0), Vector3(size.x * 0.32, top * 0.3, size.y * 0.32), FLAMES)
	add_child(_flames)
	_smoke = Hearth.smoke(Vector3(0, top * 0.9, 0), 4.5)
	_smoke.amount = 34
	_smoke.color = Color(0.1, 0.09, 0.085, 1.6)
	add_child(_smoke)
	for x: float in [-0.25, 0.25]:
		add_child(Hearth.sparks(Vector3(size.x * x, top * 0.9, 0)))
	_light = Hearth.make("fire", Vector3(0, top + 1.0, 0), 2.6)
	_light.omni_range = 20.0
	_light.by_day = 0.7
	_power = _light.power
	add_child(_light)


func set_share(share: float) -> void:
	## 0 (just begun, or nearly out) .. 1.
	var big := clampf(0.35 + share, 0.35, 1.2)
	_flames.scale_amount_min = 0.8 * big
	_flames.scale_amount_max = 1.7 * big
	_light.power = _power * big


func die() -> void:
	## Out: the last flames and the smoke drift away.
	_flames.emitting = false
	_smoke.emitting = false
	_light.power = 0.0
	if not is_inside_tree():
		return
	get_tree().create_timer(6.0).timeout.connect(queue_free)
