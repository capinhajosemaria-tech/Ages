class_name BattleViews
extends Node3D
## The men, their group's banner and range circle, and the missiles in flight, drawn from the battle's
## rules (BattleSim) every frame.

const TEAM_COLORS := [Color(0.22, 0.4, 0.85), Color(0.78, 0.2, 0.14)]

## The Chieftain's own body.
const CHIEF := "chieftain"

var sim: BattleSim
## Soldier -> the nodes that draw him; group -> its banner, range circle and destination ring.
var soldiers: Dictionary = {}
var groups: Dictionary = {}
## The men whose troop has its own model (the others are nodes, TroopModels), and the rings of the chosen.
var _men: Men
## Those who lie on the field, drawn by themselves (see _draw_fallen).
var _fallen: Men
var _lying: Array[BattleSoldier] = []
var _look_again := 0.0
## The army that has won, or -1 while they fight.
var _won := -1
var _rings: MultiMesh
var _engines: BattleEngines
var _missiles: Missiles
var _scenery: BattleScenery
var _sel: TorusMesh
var _puffs: BattlePuffs
static var _standards: Dictionary = {}


func setup(battle: BattleSim, scenery: BattleScenery) -> void:
	sim = battle
	_scenery = scenery
	_men = Men.new()
	add_child(_men)
	_missiles = Missiles.new()
	add_child(_missiles)
	_fallen = Men.new()
	add_child(_fallen)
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


func hit(e: Dictionary) -> void:
	## A man struck, saved by his shield, or killed ("hit", "block" and "death" events).
	var s: BattleSoldier = e["soldier"]
	if not soldiers.has(s):
		return
	var body: ManMotion = soldiers[s]["motion"]
	if e["type"] == "block":
		_puffs.puff(BattlePuffs.SPARK, pos3(s.pos + s.facing * 0.4, 1.1), 0.4)
	else:
		_puffs.puff(BattlePuffs.BLOW, pos3(s.pos, 1.15), 0.55)
	if e["type"] == "hit":
		body.struck(s, e["from"])
	elif e["type"] == "block":
		body.guard()
	else:
		body.killed(s, e["from"])


func shoot(e: Dictionary) -> void:
	## A stone, arrow or javelin on its way (a "shot" event).
	_missiles.shoot(e)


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
			soldiers[s] = {"motion": ManMotion.new(CHIEF if s == sim.chief else kind, s.facing)}
			if s == sim.chief:
				(soldiers[s]["motion"] as ManMotion).big = 1.14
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
		soldiers[s] = {"motion": ManMotion.new(kind, s.facing), "root": root, "pivot": pivot, "body": m["body"], "parts": m["parts"], "weapon": w,
			"rest_z": w.position.z, "shield": shield, "shield_rest": m["shield_rest"],
			"shield_wall": m["shield_wall"], "dead": false}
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
	_puffs.go_on(sim_dt)
	var dead_mat := _scenery.mat_of("dead", Color(0.3, 0.27, 0.25))
	_won = -1 if sim.result == "" else 0 if sim.result == "victory" else 1
	_men.begin()
	_draw_rings(chosen, between)
	for s: BattleSoldier in soldiers:
		var v: Dictionary = soldiers[s]
		if not v.has("root"):
			_draw_man(s, v["motion"], delta, sim_dt, between)
			continue
		_move_figure(s, v, delta, sim_dt, between, dead_mat)
	_men.show_all()
	_draw_fallen(delta)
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
	for p in _missiles.fly(sim_dt):
		var down: Vector3 = p["to"]
		var spot := Vector2(down.x, down.z)
		_puffs.land(pos3(spot), down - (p["from"] as Vector3), not p["stone"], sim.terrain.in_river(spot))


static func between_steps(s: BattleSoldier, part: float) -> Vector2:
	## Drawn between his last two places in the rules: smooth at any game speed (a jump is not smoothed).
	return s.pos if s.prev_pos == Vector2.INF or s.prev_pos.distance_squared_to(s.pos) > 4.0 else s.prev_pos.lerp(s.pos, part)


func _draw_man(s: BattleSoldier, body: ManMotion, delta: float, sim_dt: float, between: float) -> void:
	if s.left or body.lies():
		return
	var at := between_steps(s, between)
	var on_ground := pos3(at)
	_men.place(body.kind, TEAM_COLORS[s.team], on_ground, body.turn, body.big, body.update(s, sim.tick, delta, sim_dt, s.team == _won))
	if s.alive and body.speed >= 1.0:
		_puffs.feet(on_ground, body.speed, sim.terrain.in_river(at), sim_dt)
	if body.lies():
		_puffs.puff(BattlePuffs.SPLASH if sim.terrain.in_river(at) else BattlePuffs.DUST, pos3(at, 0.2), 0.8)
		_lying.append(s)
		_look_again = 0.0


func _move_figure(s: BattleSoldier, v: Dictionary, delta: float, sim_dt: float, between: float, dead_mat: Material) -> void:
	## A man whose troop is still built of plain pieces (TroopModels): the same movements, by the whole body.
	var root: Node3D = v["root"]
	var body: ManMotion = v["motion"]
	root.visible = not s.left
	if s.left or body.lies():
		return
	body.update(s, sim.tick, delta, sim_dt, s.team == _won)
	root.rotation.y = body.turn
	var pivot: Node3D = v["pivot"]
	if not s.alive:
		if not v["dead"]:
			v["dead"] = true
			for part: MeshInstance3D in v["parts"]:
				part.material_override = dead_mat
		var over := deg_to_rad(88.0) * body.down
		pivot.rotation = [Vector3(over, 0, 0), Vector3(-over, 0, 0), Vector3(0, 0, over)][body.way_down]
		pivot.position = Vector3(0, 0.12 * body.down, 0)
		return
	var at := between_steps(s, between)
	root.position = pos3(at)
	if body.speed >= 1.0:
		_puffs.feet(root.position, body.speed, sim.terrain.in_river(at), sim_dt)
	var far := 0.45 if not s.group.is_ranged() else 0.15
	var lunge := body.thrust() * far
	pivot.position = Vector3(0, body.bob(), -lunge)
	# Leans into the blow and the run, and gives way when he is struck.
	pivot.rotation = Vector3(-lunge * 0.4 - 0.16 * body.running() + 0.35 * body.reel * body.reel * body.way, 0, 0)
	(v["weapon"] as Node3D).position.z = float(v["rest_z"]) - lunge * 1.1
	if v["shield"] != null:
		(v["shield"] as Node3D).position = (v["shield_rest"] as Vector3).lerp(v["shield_wall"], body.cover())


func _draw_fallen(delta: float) -> void:
	## The fallen never move, so they are only gone through again when one more falls, and now and then
	## because the camera comes nearer.
	_look_again -= delta
	if _look_again > 0.0 or _lying.is_empty():
		return
	_look_again = 0.4
	_fallen.begin()
	for s in _lying:
		var body: ManMotion = soldiers[s]["motion"]
		_fallen.place(body.kind, TEAM_COLORS[s.team], pos3(s.pos), body.turn, body.big, body.rest())
	_fallen.show_all()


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
