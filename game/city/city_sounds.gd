class_name CitySounds
extends Node
## What the village sounds like: birds by day, wind up high, waves by the shore, rain, a fire; and hammers, axes
## and picks where people work near the middle of the view. News has a sound of its own.

const LOOK := 0.25
## Metres round the middle of the view where work and fires are heard.
const NEAR := 55.0
const NEWS := {"built": "built", "trained": "trained", "learned": "learned", "burned": "fell", "fire": "fire"}
const WORK := {"woodcutter": "chop", "quarry": "mine"}

var _city: CityScene
var _sfx: SfxPlayer
var _next := 0.0
var _blow := 0.6


static func of(city: CityScene) -> CitySounds:
	var s := CitySounds.new()
	s._city = city
	return s


func _ready() -> void:
	_sfx = get_node_or_null("/root/Sfx") as SfxPlayer


func hear(e: Dictionary) -> void:
	## Something happened in the village.
	if _sfx == null:
		return
	var type := String(e["type"])
	if type == "raid":
		if e["stage"] == "warning":
			_sfx.play("raid")
	elif NEWS.has(type):
		_sfx.play(NEWS[type])


func made(what: String) -> void:
	## The player set something down: "placed", "road", "fell".
	if _sfx != null:
		_sfx.play(what)


func _process(delta: float) -> void:
	if _sfx == null or _city.sim == null:
		return
	_next -= delta
	if _next <= 0.0:
		_next = LOOK
		_air()
	var goes_on := _city.speed > 0 and not _city.hud_waits()
	_blow -= delta
	if _blow <= 0.0 and goes_on:
		_blow = randf_range(0.35, 0.9)
		_work()


func _air() -> void:
	var cam := _city.view()
	var at := Vector2(cam.position.x, cam.position.z)
	var close := 1.0 - smoothstep(40.0, 170.0, cam.distance)
	var rain := _city.rain()
	var day := 1.0 - Hearth.lamp
	_sfx.hold("birds", day * (1.0 - rain) * lerpf(0.25, 1.0, close))
	_sfx.hold("wind", lerpf(0.9, 0.25, close))
	_sfx.hold("rain", rain * lerpf(0.6, 1.0, close))
	_sfx.hold("shore", water_round(at, 20.0 + cam.distance * 0.5, _city.sim.map.height) * lerpf(0.4, 1.0, close))
	var fire := 0.0
	var hearth := 0.0
	for b in _city.sim.buildings:
		var share := 1.0 - clampf(b.at.distance_to(at) / (NEAR + cam.distance * 0.3), 0.0, 1.0)
		if b.fire > 0.0:
			fire = maxf(fire, maxf(0.35, share))
		elif b.done() and b.kind["id"] in ["chief_hut", "elders_fire"]:
			hearth = maxf(hearth, share * close)
	_sfx.hold("fire", fire)
	_sfx.hold("hearth", hearth)


static func water_round(at: Vector2, r: float, height: Callable) -> float:
	## How much of what lies round this place is water, 0..1 (half of it is as loud as it gets).
	var wet := 0
	for i in 12:
		if float(height.call(at + Vector2.from_angle(i * TAU / 6.0) * r * (0.5 if i < 6 else 1.0))) < 0.0:
			wet += 1
	return minf(1.0, wet / 6.0)


func _work() -> void:
	## One blow of somebody at work near the middle of the view.
	var cam := _city.view()
	var at := Vector2(cam.position.x, cam.position.z)
	var heard: Array[CityBuilding] = []
	for b in _city.sim.buildings:
		if b.workers > 0 and b.at.distance_to(at) < NEAR and (not b.done() or (WORK.has(b.kind["id"]) and b.open)):
			heard.append(b)
	if heard.is_empty():
		return
	var b := heard[randi() % heard.size()]
	_sfx.play("hammer" if not b.done() else String(WORK[b.kind["id"]]), SfxPlayer.far(b.at.distance_to(at) + cam.distance, 25.0, 130.0, 24.0))
