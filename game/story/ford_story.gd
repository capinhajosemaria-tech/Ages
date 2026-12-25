class_name FordStory
extends Node3D
## What only the battle that opens the story has: three rafts on the beach and the families loading them.
## One raft leaves each time a wave is beaten, so the player sees what he is holding the ford for.
## Only to look at: the rules know nothing of it.

const RAFTS := [-11.0, 1.0, 13.0]
## Where the rafts lie (z), and where the bundles wait that are carried to them.
const SHORE := 51.5
const PILE := 41.5
const WALK := 1.35
const RUN := 3.4
const SAIL := 2.3
const CLOTH := Color(0.22, 0.4, 0.85)
## Where people stand on a raft (x, z; its bow is at -z).
const DECK := [Vector2(-1.15, 0.6), Vector2(-0.45, 0.75), Vector2(0.4, 0.55), Vector2(1.15, 0.7), Vector2(-1.0, 1.95), Vector2(1.05, 1.9), Vector2(0.35, 2.75), Vector2(0.6, -2.75)]
const WORDS := [["The first raft is away", "Two more to go"], ["The second raft is away", "One more to go"], ["The last raft waits for you", ""]]

var gone := 0
var _battle: BattleScene
var _hud: BattleHud
var _men: Men
var _rafts: Array[Dictionary] = []
var _folk: Array[Dictionary] = []
var _time := 0.0


func setup(battle: BattleScene, hud: BattleHud) -> void:
	name = "Story"
	_battle = battle
	_hud = hud
	_men = Men.new()
	add_child(_men)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in RAFTS.size():
		var model := MeshInstance3D.new()
		model.mesh = Painted.mesh("story/raft")
		add_child(model)
		_rafts.append({"model": model, "at": Vector2(RAFTS[i], SHORE), "turn": PI + rng.randf_range(-0.12, 0.12), "since": -1.0, "speed": 0.0})
		for k in DECK.size():
			var aboard := k in [3, 6, 7]
			_folk.append({"raft": i, "spot": DECK[k], "aboard": aboard, "look": "villager_man" if k % 2 == 0 else "villager_woman", "big": rng.randf_range(0.78, 1.02),
				"at": Vector2(RAFTS[i] + rng.randf_range(-5.0, 5.0), rng.randf_range(PILE, SHORE - 4.0)), "turn": rng.randf() * TAU, "step": rng.randf(), "walk": 0.0,
				"to_raft": k % 2 == 0, "side": rng.randf_range(-3.5, 3.5), "rest": rng.randf_range(0.0, 3.0)})


func _process(delta: float) -> void:
	var sim := _battle.sim
	if sim == null:
		return
	# They hurry on while the battle stands still only if the player is still placing his men.
	var dt := delta * (float(BattleScene.SPEEDS[_battle.speed_mode]) if sim.phase == "battle" else 1.0)
	if _hud.battle_waits():
		dt = 0.0
	_time += dt
	var due := 0
	if sim.waves != null:
		due = (1 if sim.waves.beaten(sim, 1) else 0) + (1 if sim.waves.beaten(sim, 2) else 0)
	if sim.result == "victory":
		due = 3
	if due > gone:
		_rafts[gone]["since"] = 0.0
		if GameSettings.tips or gone == 2:
			_hud.announce(WORDS[gone][0], WORDS[gone][1])
		gone += 1
	for r in _rafts:
		_float(r, dt)
	_men.begin()
	for v in _folk:
		_live(v, _rafts[v["raft"]], dt)
	_men.show_all()


func _float(r: Dictionary, dt: float) -> void:
	var at: Vector2 = r["at"]
	if float(r["since"]) >= 0.0:
		r["since"] = float(r["since"]) + dt
		# A moment for the last of them to jump on; then it slides off the sand and picks up speed.
		if float(r["since"]) > 3.0:
			r["speed"] = move_toward(r["speed"], SAIL, dt * 0.55)
	var ahead := Vector2(-sin(r["turn"]), -cos(r["turn"]))
	at += ahead * float(r["speed"]) * dt
	r["at"] = at
	var t := _battle.sim.terrain
	var wet := smoothstep(SHORE + 1.0, SHORE + 7.0, at.y)
	var y := maxf(BattleScenery.land_height(t, at + ahead * 2.0) - 0.12, BattleTerrain.WATER_LEVEL - 0.08) + 0.07 * wet * sin(_time * 1.3 + at.x)
	var model: MeshInstance3D = r["model"]
	model.visible = at.y < 190.0
	var tilt := Basis(Vector3.RIGHT, 0.035 * wet * sin(_time * 1.1 + at.x * 0.7)) * Basis(Vector3.BACK, 0.045 * wet * sin(_time * 0.9 + at.x))
	model.transform = Transform3D(Basis(Vector3.UP, r["turn"]) * tilt, Vector3(at.x, y, at.y))


func _live(v: Dictionary, r: Dictionary, dt: float) -> void:
	var model: MeshInstance3D = r["model"]
	if v["aboard"]:
		if not model.visible:
			return
		var spot: Vector2 = v["spot"]
		v["step"] = fposmod(float(v["step"]) + dt * 0.12, 1.0)
		# They look back at the land they leave, but for the one at the bow.
		var look := float(r["turn"]) + (0.0 if spot.y < 0.0 else PI + spot.x * 0.25)
		_men.place(v["look"], CLOTH, model.transform * Vector3(spot.x, 0.33, spot.y), look, v["big"], Men.doing(v["step"], 0.0, 0.0, 0.0, 0.0, 0.0))
		return
	var leaving := float(r["since"]) >= 0.0
	var at: Vector2 = v["at"]
	var stern: Vector2 = r["at"] + Vector2(clampf(float(v["side"]) * 0.3, -1.2, 1.2), -3.4)
	var goal := stern if v["to_raft"] or leaving else Vector2(RAFTS[v["raft"]] + float(v["side"]), PILE)
	var resting := float(v["rest"]) > 0.0 and not leaving
	if resting:
		v["rest"] = float(v["rest"]) - dt
	elif at.distance_to(goal) < 0.4:
		if leaving:
			v["aboard"] = true
			return
		v["to_raft"] = not v["to_raft"]
		v["rest"] = 1.6
	else:
		var d := (goal - at).normalized()
		at += d * minf(at.distance_to(goal), (RUN if leaving else WALK) * dt)
		v["turn"] = lerp_angle(v["turn"], atan2(-d.x, -d.y), clampf(dt * 7.0, 0.0, 1.0))
	v["at"] = at
	v["walk"] = move_toward(v["walk"], 0.0 if resting else 1.0, dt * 5.0)
	v["step"] = fposmod(float(v["step"]) + dt * (0.12 if resting else RUN / ManMotion.RUNNING_PACES if leaving else WALK / ManMotion.PACES), 1.0)
	var look := "villager_load" if v["to_raft"] and v["look"] == "villager_man" and not leaving else String(v["look"])
	var bend := 0.6 * sin(clampf(float(v["rest"]) / 1.6, 0.0, 1.0) * PI) if resting else 0.0
	_men.place(look, CLOTH, Vector3(at.x, BattleScenery.land_height(_battle.sim.terrain, at), at.y), v["turn"], v["big"],
		Men.doing(v["step"], v["walk"], 0.0, bend, 0.0, 0.0, 0, 1.0 if leaving else 0.0))
