class_name BattleEngines
extends Node3D
## The moving parts of a siege (0.2.4): the leaves of the gates, and the battering rams their crews push.

const DIR := "battle/"
const OPEN_TURN := 1.75

var sim: BattleSim
## One for each gate: {"leaves": [left, right], "open": 0..1, "jolt": s left, "fallen": 0..1}
var _gates: Array[Dictionary] = []
## Group -> {"root", "beam", "at", "turn"}
var _rams: Dictionary = {}


func setup(battle: BattleSim) -> void:
	sim = battle
	for g in sim.terrain.gates:
		var mid: Vector2 = g["mid"]
		var along: Vector2 = g["b"] - g["a"]
		var root := Node3D.new()
		root.position = Vector3(mid.x, sim.terrain.ground_height(mid), mid.y)
		# The model's length runs along z, its outer side towards -x.
		var out: Vector2 = g["out"]
		root.basis = Basis(Vector3(-out.x, 0, -out.y), Vector3.UP, Vector3(-out.x, 0, -out.y).cross(Vector3.UP))
		add_child(root)
		root.add_child(_piece("gate_frame", along.length() / 5.0))
		Hearth.light_up(root, DIR + "gate_frame")
		var leaves: Array = []
		for side: float in [-1.0, 1.0]:
			var hinge := Node3D.new()
			hinge.position.z = side * 2.4 * along.length() / 5.0
			hinge.rotation.y = 0.0 if side < 0.0 else PI
			hinge.add_child(_piece("gate_leaf", along.length() / 5.0))
			root.add_child(hinge)
			leaves.append(hinge)
		_gates.append({"leaves": leaves, "open": 0.0, "jolt": 0.0, "fallen": 0.0})


static func _piece(what: String, stretch := 1.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = Painted.mesh(DIR + what)
	mi.scale.z = stretch
	return mi


func add_group(g: BattleGroup, army: Color) -> void:
	if not sim.is_ram(g) or _rams.has(g):
		return
	var root := Node3D.new()
	root.add_child(_piece("ram"))
	var beam := _piece("ram_beam")
	root.add_child(beam)
	# The army's colour along the ridge, so nobody shoots at his own.
	var strip := MeshInstance3D.new()
	var prism := PrismMesh.new()
	prism.size = Vector3(0.9, 0.36, 3.2)
	strip.mesh = prism
	strip.material_override = TroopModels.mat(army)
	strip.position = Vector3(0, 2.72, 0.1)
	root.add_child(strip)
	add_child(root)
	_rams[g] = {"root": root, "beam": beam, "at": g.centroid(), "turn": atan2(-g.facing.x, -g.facing.y)}


func strike(e: Dictionary) -> void:
	## A "gate_hit" event.
	_gates[e["gate"]]["jolt"] = 0.35 if e["ram"] else 0.1
	if e["ram"]:
		_puff(e["gate"], 14)


func fell(gate: int) -> void:
	## A "gate_broken" event.
	_puff(gate, 60)


func _puff(gate: int, amount: int) -> void:
	var g := sim.terrain.gates[gate]
	var p := CPUParticles3D.new()
	p.amount = amount
	p.one_shot = true
	p.explosiveness = 0.9
	p.lifetime = 1.1
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(1.6, 1.4, 1.6)
	p.direction = Vector3.UP
	p.spread = 70.0
	p.gravity = Vector3(0, -1.5, 0)
	p.initial_velocity_min = 0.8
	p.initial_velocity_max = 2.6
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.4
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.72, 0.65, 0.53, 0.35)
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	var puff := SphereMesh.new()
	puff.radius = 0.35
	puff.height = 0.7
	puff.radial_segments = 8
	puff.rings = 4
	puff.material = m
	p.mesh = puff
	var mid: Vector2 = g["mid"]
	add_child(p)
	p.position = Vector3(mid.x, sim.terrain.ground_height(mid) + 1.5, mid.y)
	p.emitting = true
	p.finished.connect(p.queue_free)


func refresh(sim_dt: float) -> void:
	for i in _gates.size():
		var v := _gates[i]
		var broken := sim.gate_broken(i)
		v["open"] = move_toward(float(v["open"]), 0.0 if sim.gate_shut(i) or broken else 1.0, sim_dt / 0.9)
		v["fallen"] = move_toward(float(v["fallen"]), 1.0 if broken else 0.0, sim_dt * 2.2)
		v["jolt"] = maxf(0.0, float(v["jolt"]) - sim_dt)
		for k in 2:
			var hinge: Node3D = v["leaves"][k]
			var side := -1.0 if k == 0 else 1.0
			var turn := -side * -OPEN_TURN * ease(float(v["open"]), -1.8) + side * sin(float(v["jolt"]) * 60.0) * float(v["jolt"]) * 0.18
			var down := ease(float(v["fallen"]), 2.0)
			hinge.basis = Basis(Vector3.BACK, -down * (1.46 if k == 0 else 1.38)) * Basis(Vector3.UP, (0.0 if side < 0.0 else PI) + turn + down * side * 0.22)
			hinge.position.y = 0.12 * down * (1.0 + k)
	for g: BattleGroup in _rams:
		var v: Dictionary = _rams[g]
		if g.on_field() and g.alive_count() > 0:
			var k := clampf(sim_dt * 5.0, 0.0, 1.0) if sim.phase == "battle" else 1.0
			v["at"] = (v["at"] as Vector2).lerp(g.centroid(), k)
			v["turn"] = lerp_angle(float(v["turn"]), atan2(-g.facing.x, -g.facing.y), clampf(sim_dt * 3.0, 0.0, 1.0))
		var root: Node3D = v["root"]
		var at: Vector2 = v["at"]
		root.position = Vector3(at.x, sim.terrain.height(at), at.y)
		root.rotation.y = v["turn"]
		# Drawn back slowly, let go, and back to rest.
		var time := float(sim.rules.get("ram_time", 3.0))
		var z := 0.0
		if g.order == "breach" and g.ram_swing > 0.0:
			var part := g.ram_swing / time
			z = 0.95 * ease(clampf((part - 0.25) / 0.6, 0.0, 1.0), -1.6) if part < 0.88 else lerpf(0.95, -0.75, ease((part - 0.88) / 0.12, 2.2))
			if part < 0.25:
				z = -0.75 * (1.0 - part / 0.25)
		(v["beam"] as Node3D).position.z = z
