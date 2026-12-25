class_name ManMotion
extends RefCounted
## What one soldier's body is doing, worked out from the rules every frame and handed to the shader that
## moves his limbs (nature/man.gdshaderinc). Only looks: the rules never read it.

## How long (s) a blow is seen, and how long before it he draws back for it.
const BLOW := 0.55
const DRAW_BACK := {"spear_warrior": 0.3, "slinger": 0.55, "hunter": 0.7}
## Seconds a man reels from a blow, keeps his shield up after stopping one, and takes to fall.
const REEL := 0.4
const GUARD := 0.4
const FALL := 0.55
## Metres in two paces, walking and running, and the speed (m/s) from which he runs.
const PACES := 1.6
const RUNNING_PACES := 2.7
const RUN_FROM := 2.3

var kind := ""
var big := 1.0
var turn := 0.0
## How fast he goes (m/s).
var speed := 0.0
var fall := 0.0
## 1 at the moment he is struck, going down to 0; the way he reels (1 back, -1 forward).
var reel := 0.0
var way := 1.0
var _guard := 0.0
var _step := 0.0
var _walk := 0.0
var _run := 0.0
var _wall := 0.0
var _ready := 0.0
var _back := 0.0
var _cheer := 0.0
## Waits this long before he cheers: a crowd never moves as one.
var _late := 0.0
var _blow := randi() % 3
## How far down (0..1), and how he falls: 0 on his back, 1 on his face, 2 on his side.
var down := 0.0
var way_down := 0
var _arm := 0.0
var _swing := 99.0


func _init(troop: String, facing: Vector2) -> void:
	kind = troop
	big = randf_range(0.96, 1.07)
	turn = atan2(-facing.x, -facing.y)
	_step = randf()
	_late = randf_range(0.1, 1.3)


func struck(s: BattleSoldier, from: Vector2) -> void:
	## A blow landed: he gives way before it (a "hit" event).
	reel = 1.0
	way = -1.0 if (from - s.pos).dot(s.facing) < 0.0 else 1.0


func guard() -> void:
	## His shield, or his weapon, stopped it (a "block" event).
	_guard = 1.0


func killed(s: BattleSoldier, from: Vector2) -> void:
	## Falls away from the blow: on his back, on his face or to the side.
	var ahead := (from - s.pos).normalized().dot(s.facing)
	if ahead > 0.5:
		way_down = 2 if randf() < 0.25 else 0
	elif ahead < -0.4:
		way_down = 2 if randf() < 0.2 else 1
	else:
		way_down = 2
	turn += randf_range(-0.35, 0.35)


func lies() -> bool:
	## Down for good: nothing about him changes any more.
	return fall >= 1.0


func rest() -> Color:
	## Lying where he fell.
	return Men.doing(_step, 0.0, 0.0, 0.0, 1.0, 0.0, way_down)


func cover() -> float:
	## How close he holds his shield (0..1).
	return maxf(_wall, 0.75 * _guard)


func running() -> float:
	return _walk * _run


func thrust() -> float:
	## For men made of plain pieces: 1 at the blow, below 0 while he draws back.
	if _arm > 0.0 and _arm < 1.0:
		return smoothstep(0.0, 0.07, _arm) * (1.0 - smoothstep(0.3, 1.0, _arm))
	return -0.4 * (_arm - 1.0) if _arm >= 1.0 and _arm < 2.0 else 0.0


func bob() -> float:
	return absf(cos(_step * TAU)) * 0.09 * _walk + absf(sin(_step * TAU * 2.0)) * 0.16 * _cheer


func update(s: BattleSoldier, tick: float, delta: float, sim_dt: float, won: bool) -> Color:
	if not s.alive:
		fall = minf(1.0, fall + sim_dt / FALL)
		# Slowly at first, then heavily, with a little bounce when he meets the ground.
		down = fall * fall * (2.2 - 1.2 * fall)
		if fall > 0.8:
			down -= sin((fall - 0.8) * 5.0 * PI) * 0.05
		return Men.doing(_step, _walk, 0.0, 0.0, clampf(down, 0.001, 1.0), 0.0, way_down)
	var moved := Vector2.ZERO if s.prev_pos == Vector2.INF else s.pos - s.prev_pos
	speed = minf(moved.length() / tick, 8.0)
	turn = lerp_angle(turn, atan2(-s.facing.x, -s.facing.y), clampf(delta * 10.0, 0.0, 1.0))
	var troop := s.group
	_walk = move_toward(_walk, clampf((speed - 0.15) / 1.0, 0.0, 1.0), sim_dt * 5.0)
	_run = move_toward(_run, clampf((speed - RUN_FROM) / 1.0, 0.0, 1.0), sim_dt * 3.5)
	_guard = maxf(0.0, _guard - sim_dt / GUARD)
	reel = maxf(0.0, reel - sim_dt / REEL)
	_wall = move_toward(_wall, 1.0 if troop.shield_wall else 0.0, sim_dt * 4.0)
	var foe := s.foe()
	var fights := s.swing < 2.5 or s.planted or foe != null or troop.charging
	_ready = move_toward(_ready, 1.0 if fights and not won else 0.0, sim_dt * 4.0)
	if won and sim_dt > 0.0:
		_late -= sim_dt
	_cheer = move_toward(_cheer, 1.0 if won and _late < 0.0 and _walk < 0.3 else 0.0, sim_dt * 3.0)
	# Draws back when his next blow is near and there is somebody to strike.
	var before := float(DRAW_BACK.get(kind, 0.3))
	if s.swing < _swing:
		_back = 0.0
	elif s.swing > BLOW:
		if s.cooldown < before and (foe != null or s.swing < 6.0 and (troop.is_ranged() or troop.order == "breach")):
			if _back <= 0.0:
				_blow = [0, 0, 1, 1, 2][randi() % 5]
			_back = minf(1.0, _back + sim_dt / before)
		else:
			_back = maxf(0.0, _back - sim_dt * 5.0)
	_swing = s.swing
	# His feet go with the ground: backwards when he gives way.
	if _walk > 0.05:
		var ahead := -1.0 if moved.dot(s.facing) < -0.3 * moved.length() else 1.0
		_step += ahead * sim_dt * speed / lerpf(PACES, RUNNING_PACES, _run)
	elif _cheer > 0.0:
		_step += sim_dt * 0.85
	else:
		# Standing men breathe and look about, slingers whirl, faster as the throw comes.
		_step += sim_dt * (0.9 + 0.7 * _back if kind == "slinger" and fights else 0.12)
	_step = fposmod(_step, 1.0)
	_arm = 0.0
	if _cheer > 0.0:
		_arm = 2.0 + _cheer
	elif s.swing < BLOW:
		_arm = clampf(s.swing / BLOW, 0.01, 0.99)
	elif _back > 0.0:
		_arm = 1.0 + minf(_back, 0.99)
	return Men.doing(_step, _walk, cover(), _arm, 0.0, _ready, _blow, _run, reel * reel * way)
