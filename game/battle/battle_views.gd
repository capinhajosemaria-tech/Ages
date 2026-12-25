class_name BattleViews
extends Node3D
## The men, their group's banner and range circle, and the missiles in flight, drawn from the battle's
## rules (BattleSim) every frame.

## How long (s) a blow is seen.
const BLOW := 0.42
const TEAM_COLORS := [Color(0.22, 0.4, 0.85), Color(0.78, 0.2, 0.14)]

var sim: BattleSim
## Soldier -> the nodes that draw him; group -> its banner, range circle and destination ring.
var soldiers: Dictionary = {}
var groups: Dictionary = {}
## The men whose troop has its own model (the others are nodes, TroopModels), and the rings of the chosen.
var _men: Men
var _rings: MultiMesh
var _engines: BattleEngines
var _missiles: Array[Dictionary] = []
var _scenery: BattleScenery
var _sel: TorusMesh
var _clock := 0.0
var _puffs: BattlePuffs
static var _standards: Dictionary = {}


func setup(battle: BattleSim, scenery: BattleScenery) -> void:
	sim = battle
	_scenery = scenery
	_men = Men.new()
	add_child(_men)
	_rings = MultiMesh.new()
	_rings.transform_format = MultiMesh.TRANSFORM_3D
	_rings.mesh = _sel_mesh()
	var rings := MultiMeshInstance3D.new()
	rings.multimesh = _rings
	rings.material_override = _scenery.mat_of("ring", Color(1.0, 0.9, 0.3), true)
	rings.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(rings)
	_puffs = BattlePuffs.new()
	add_child(_puffs)
	_engines = BattleEngines.new()
	add_child(_engines)
	_engines.setup(sim)
	for g in sim.groups:
		add_group(g)


func pos3(p: Vector2, lift := 0.0) -> Vector3:
	return Vector3(p.x, sim.terrain.height(p) + lift, p.y)


func hit(s: BattleSoldier) -> void:
	## The white blink of a man who is struck.
	if soldiers.has(s):
		soldiers[s]["flash"] = 0.12
		_puffs.puff(BattlePuffs.BLOW, pos3(s.pos, 1.15), 0.55)


func block(s: BattleSoldier) -> void:
	## A shield stops it.
	_puffs.puff(BattlePuffs.SPARK, pos3(s.pos + s.facing * 0.4, 1.1), 0.4)


func shoot(e: Dictionary) -> void:
	## A stone, arrow or javelin on its way (a "shot" event).
	var mi := MeshInstance3D.new()
	# Missiles easy to follow (0.1.26, zé, Bad North): bigger, light and unshaded, with a pale streak behind.
	if e["unit"] == "slinger":
		var sm := SphereMesh.new()
		sm.radius = 0.13
		sm.height = 0.26
		sm.radial_segments = 6
		sm.rings = 3
		mi.mesh = sm
		mi.material_override = _scenery.mat_of("stone2", Color(0.85, 0.82, 0.74), true)
	else:
		var bm := BoxMesh.new()
		bm.size = Vector3(0.06, 0.06, 1.0)
		mi.mesh = bm
		mi.material_override = _scenery.mat_of("arrow2", Color(0.95, 0.82, 0.55), true)
		var fl := MeshInstance3D.new()
		var fm := BoxMesh.new()
		fm.size = Vector3(0.2, 0.02, 0.22)
		fl.mesh = fm
		fl.material_override = _scenery.mat_of("fletch", Color(1, 1, 1), true)
		fl.position = Vector3(0, 0, 0.42)
		mi.add_child(fl)
	var trail := MeshInstance3D.new()
	var tm := BoxMesh.new()
	tm.size = Vector3(0.05, 0.05, 1.8)
	trail.mesh = tm
	trail.material_override = _scenery.mat_of("trail", Color(1, 1, 0.92), true, 0.35)
	trail.position = Vector3(0, 0, 1.4)
	trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.add_child(trail)
	add_child(mi)
	_missiles.append({"node": mi, "from": e["from"], "to": e["to"], "flight": maxf(float(e["flight"]), 0.05), "t": 0.0, "arrow": e["unit"] != "slinger"})


func siege_event(e: Dictionary) -> void:
	if e["type"] == "gate_hit":
		_engines.strike(e)
	elif e["type"] == "gate_broken":
		_engines.fell(e["gate"])


func add_group(g: BattleGroup) -> void:
	var team_col: Color = TEAM_COLORS[g.team]
	_engines.add_group(g, team_col)
	var kind := String(g.unit.get("model", g.unit["id"]))
	for s in g.soldiers:
		if soldiers.has(s):
			continue
		if Men.has(kind):
			soldiers[s] = {"men": kind, "big": randf_range(0.96, 1.07), "turn": atan2(-s.facing.x, -s.facing.y), "step": randf(),
				"walk": 0.0, "wall": 0.0, "ready": 0.0, "flash": 0.0, "fall": 0.0}
			continue
		var root := Node3D.new()
		var m: Dictionary = TroopModels.build(g.unit, team_col)
		var pivot: Node3D = m["pivot"]
		root.add_child(pivot)
		var w: Node3D = m["weapon"]
		var shield: Variant = m["shield"]
		add_child(root)
		root.position = pos3(s.pos)
		root.rotation.y = atan2(-s.facing.x, -s.facing.y)
		soldiers[s] = {"root": root, "pivot": pivot, "body": m["body"], "parts": m["parts"], "weapon": w,
			"rest_z": w.position.z, "shield": shield, "shield_rest": m["shield_rest"],
			"shield_wall": m["shield_wall"], "flash": 0.0, "fall": -1.0, "phase": randf() * TAU, "body_mat": m["body_mat"]}
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.92
	torus.outer_radius = 1.0
	torus.rings = 24
	torus.ring_segments = 4
	ring.mesh = torus
	ring.material_override = _scenery.mat_of("ring", Color(1.0, 0.9, 0.3), true)
	ring.visible = false
	add_child(ring)
	var banner := MeshInstance3D.new()
	banner.mesh = _standard(g.team)
	banner.rotation.y = 0.35
	banner.scale = Vector3.ONE * 0.88
	add_child(banner)
	var dest := MeshInstance3D.new()
	var dest_mesh := TorusMesh.new()
	dest_mesh.inner_radius = 0.5
	dest_mesh.outer_radius = 0.65
	dest_mesh.rings = 16
	dest_mesh.ring_segments = 4
	dest.mesh = dest_mesh
	dest.material_override = _scenery.mat_of("dest", Color(0.5, 1.0, 0.5), true)
	dest.visible = false
	add_child(dest)
	var range_ring := MeshInstance3D.new()
	var range_mesh := TorusMesh.new()
	range_mesh.inner_radius = 0.985
	range_mesh.outer_radius = 1.0
	range_mesh.rings = 64
	range_mesh.ring_segments = 3
	range_ring.mesh = range_mesh
	range_ring.material_override = _scenery.mat_of("range", Color(1.0, 0.95, 0.6, 0.6), true, 0.6)
	range_ring.visible = false
	add_child(range_ring)
	groups[g] = {"ring": ring, "banner": banner, "dest": dest, "range": range_ring}


static func _standard(team: int) -> Mesh:
	## The banner a group stands by, its cloth in the colour of its army.
	if not _standards.has(team):
		var m := Painted.mesh("battle/standard").duplicate() as Mesh
		for i in m.get_surface_count():
			var paint: ShaderMaterial = m.surface_get_material(i)
			if paint.shader == preload("res://nature/banner.gdshader"):
				paint = paint.duplicate()
				var c := (TEAM_COLORS[team] as Color).srgb_to_linear()
				paint.set_shader_parameter("dye", Vector3(c.r, c.g, c.b))
				m.surface_set_material(i, paint)
		_standards[team] = m
	return _standards[team]


func refresh(delta: float, sim_dt: float, between: float, chosen: Dictionary, shown: Array[BattleGroup], both: bool) -> void:
	## between: how far (0..1) the clock is from the last rules step to the next.
	_clock += sim_dt
	_puffs.go_on(sim_dt)
	var dead_mat := _scenery.mat_of("dead", Color(0.3, 0.27, 0.25))
	var flash_mat := _scenery.mat_of("flash", Color(1, 0.95, 0.85), true)
	_men.begin()
	_draw_rings(chosen, between)
	for s: BattleSoldier in soldiers:
		var v: Dictionary = soldiers[s]
		if v.has("men"):
			_draw_man(s, v, delta, sim_dt, between)
			continue
		var root: Node3D = v["root"]
		var pivot: Node3D = v["pivot"]
		if s.left:
			root.visible = false
			continue
		if not s.alive:
			if float(v["fall"]) >= 1.0:
				continue
			# Fall over in about a third of a second, then stay as a grey body.
			if float(v["fall"]) < 0.0:
				v["fall"] = 0.0
				for part: MeshInstance3D in v["parts"]:
					part.material_override = dead_mat
			v["fall"] = minf(1.0, float(v["fall"]) + sim_dt * 3.0)
			var k := ease(float(v["fall"]), 0.4)
			pivot.rotation.x = deg_to_rad(-88.0) * k
			pivot.position = Vector3(0, 0.12 * k, 0)
			continue
		# Drawn between his last two sim positions: smooth at any game speed (zé, 2026-12-09:
		# men stuttered in slow motion when the view chased the sim in jumps).
		var from := s.pos if s.prev_pos == Vector2.INF or s.prev_pos.distance_squared_to(s.pos) > 4.0 else s.prev_pos
		var alpha := between
		var at := from.lerp(s.pos, alpha)
		root.position = pos3(at)
		root.rotation.y = lerp_angle(root.rotation.y, atan2(-s.facing.x, -s.facing.y), clampf(delta * 10.0, 0.0, 1.0))
		# Walk bob while moving, eased in and out so it does not flicker.
		var spd := from.distance_to(s.pos) / sim.tick
		v["walk"] = move_toward(float(v.get("walk", 0.0)), 1.0 if spd > 0.25 else 0.0, delta * 4.0)
		var bob := absf(sin(_clock * 11.0 + float(v["phase"]))) * 0.09 * float(v["walk"])
		# Lunge: the whole body steps into the blow, then back.
		var lunge := 0.0
		if s.swing < 0.3:
			lunge = sin(s.swing / 0.3 * PI) * (0.45 if not s.group.is_ranged() else 0.15)
		pivot.position = Vector3(0, bob, -lunge)
		pivot.rotation.x = -lunge * 0.35
		var w: Node3D = v["weapon"]
		w.position.z = float(v["rest_z"]) - lunge * 1.1
		var sh: Variant = v["shield"]
		if sh != null:
			(sh as Node3D).position = v["shield_wall"] if s.group.shield_wall else v["shield_rest"]
		# Hit flash.
		if float(v["flash"]) > 0.0:
			v["flash"] = float(v["flash"]) - sim_dt
			(v["body"] as MeshInstance3D).material_override = flash_mat if float(v["flash"]) > 0.0 else v["body_mat"]
	_men.show_all()
	for g: BattleGroup in groups:
		var gv: Dictionary = groups[g]
		var c := g.centroid()
		var banner: MeshInstance3D = gv["banner"]
		banner.visible = g.on_field()
		banner.position = pos3(c - g.facing * 1.6)
		var is_shown := g in shown and g.on_field()
		(gv["ring"] as MeshInstance3D).visible = false
		var range_ring: MeshInstance3D = gv["range"]
		range_ring.visible = is_shown and g.is_ranged()
		if range_ring.visible:
			var r := float(g.unit.get("range", 20))
			range_ring.position = pos3(c, 0.3)
			range_ring.scale = Vector3(r, 1, r)
		var dest: MeshInstance3D = gv["dest"]
		dest.visible = g.on_field() and (g.team == BattleSim.PLAYER or both) and (g.order == "form" or (not g.waypoints.is_empty() and g.order in ["move", "retreat"]))
		if dest.visible:
			dest.position = pos3(g.anchor if g.order == "form" else g.waypoints[-1], 0.15)
	_engines.refresh(sim_dt)
	_fly_missiles(sim_dt)


static func between_steps(s: BattleSoldier, part: float) -> Vector2:
	## Drawn between his last two places in the rules: smooth at any game speed (a jump is not smoothed).
	return s.pos if s.prev_pos == Vector2.INF or s.prev_pos.distance_squared_to(s.pos) > 4.0 else s.prev_pos.lerp(s.pos, part)


func _draw_man(s: BattleSoldier, v: Dictionary, delta: float, sim_dt: float, between: float) -> void:
	if s.left:
		return
	var at := between_steps(s, between)
	v["flash"] = maxf(0.0, float(v["flash"]) - sim_dt)
	var blow := 0.0
	if s.alive:
		var speed := 0.0 if s.prev_pos == Vector2.INF else minf(s.prev_pos.distance_to(s.pos) / sim.tick, 8.0)
		v["turn"] = lerp_angle(float(v["turn"]), atan2(-s.facing.x, -s.facing.y), clampf(delta * 10.0, 0.0, 1.0))
		v["walk"] = move_toward(float(v["walk"]), clampf((speed - 0.15) / 1.0, 0.0, 1.0), sim_dt * 4.0)
		v["wall"] = move_toward(float(v["wall"]), 1.0 if s.group.shield_wall else 0.0, sim_dt * 4.0)
		var fights := s.swing < 2.5 or s.planted or s.foe() != null
		v["ready"] = move_toward(float(v["ready"]), 1.0 if fights else 0.0, sim_dt * 3.5)
		# A pace is about 1.5 m; standing men breathe and look about, slingers whirl.
		v["step"] = fposmod(float(v["step"]) + sim_dt * (maxf(speed / 1.5, 0.0) if float(v["walk"]) > 0.05 else (0.9 if v["men"] == "slinger" and fights else 0.12)), 1.0)
		_puffs.feet(pos3(at), speed, sim.terrain.in_river(at), sim_dt)
		blow = clampf(s.swing / BLOW, 0.0, 1.0) if s.swing < BLOW else 0.0
	else:
		v["fall"] = minf(1.0, float(v["fall"]) + sim_dt * 3.0)
	_men.place(v["men"], TEAM_COLORS[s.team], pos3(at), v["turn"], v["big"],
		Men.doing(v["step"], v["walk"], v["wall"], blow, ease(float(v["fall"]), 0.4) if not s.alive else 0.0, v["ready"], float(v["flash"]) > 0.0))


func _draw_rings(chosen: Dictionary, between: float) -> void:
	if _rings.instance_count < chosen.size():
		_rings.instance_count = chosen.size() + 32
	var n := 0
	for s: BattleSoldier in chosen:
		if s.alive and not s.left:
			_rings.set_instance_transform(n, Transform3D(Basis(), pos3(between_steps(s, between), 0.08)))
			n += 1
	_rings.visible_instance_count = n


func _sel_mesh() -> TorusMesh:
	if _sel == null:
		var t := TorusMesh.new()
		t.inner_radius = 0.38
		t.outer_radius = 0.48
		t.rings = 12
		t.ring_segments = 3
		_sel = t
	return _sel


func _fly_missiles(dt: float) -> void:
	var keep: Array[Dictionary] = []
	for p in _missiles:
		p["t"] = float(p["t"]) + dt
		var k := float(p["t"]) / float(p["flight"])
		var node: MeshInstance3D = p["node"]
		if k >= 1.0:
			node.queue_free()
			var down: Vector3 = p["to"]
			var spot := Vector2(down.x, down.z)
			_puffs.land(pos3(spot), down - (p["from"] as Vector3), p["arrow"], sim.terrain.in_river(spot))
			continue
		var a: Vector3 = p["from"]
		var b: Vector3 = p["to"]
		var arc := a.distance_to(b) * 0.12
		var pos := a.lerp(b, k) + Vector3(0, 4.0 * arc * k * (1.0 - k), 0)
		var next := a.lerp(b, minf(k + 0.05, 1.0)) + Vector3(0, 4.0 * arc * (k + 0.05) * (0.95 - k), 0)
		node.position = pos
		if next.distance_to(pos) > 0.001:
			node.look_at_from_position(pos, next, Vector3.UP)
		keep.append(p)
	_missiles = keep
