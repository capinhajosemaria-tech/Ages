extends Node3D
## M1 combat prototype scene: draws a BattleSim (blockout art) and turns input into orders.
## Bad North style control: click a group (banner or soldier) or drag a box round several,
## then click the ground to move there or an enemy to attack it.

const SETUP_PATH := "res://data/common/test_battle.json"
const SPEEDS := {"pause": 0.0, "slow": 0.3, "normal": 1.0}
const GROUP_SPACING := 10.0
const DRAG_PIXELS := 10.0
const TEAM_COLORS := [Color(0.22, 0.4, 0.85), Color(0.78, 0.2, 0.14)]

var data: GameData
var sim: BattleSim
var selected: Array[BattleGroup] = []
## pause, slow or normal
var speed_mode := "normal"

var _before_pause := "normal"
var _acc := 0.0
var _world: Node3D
var _camera: BattleCamera
var _hud: BattleHud
var _views: Dictionary = {}
var _soldier_views: Dictionary = {}
var _projectiles: Array[Dictionary] = []
var _mats: Dictionary = {}
var _press_ground: Variant = null
var _press_screen := Vector2.ZERO
var _anim_time := 0.0


func _ready() -> void:
	data = GameData.load_all()
	_build_environment()
	_camera = BattleCamera.new()
	_camera.name = "CameraRig"
	add_child(_camera)
	_hud = BattleHud.new()
	_hud.name = "HUD"
	add_child(_hud)
	_hud.banner_pressed.connect(_on_banner)
	_hud.order_pressed.connect(_on_order)
	_hud.speed_pressed.connect(_on_speed)
	_hud.restart_pressed.connect(start_battle)
	start_battle()


func start_battle() -> void:
	if _world != null:
		_world.free()
	_views.clear()
	_soldier_views.clear()
	_projectiles.clear()
	selected.clear()
	speed_mode = "normal"
	sim = BattleSim.create(data, GameData.read_json(SETUP_PATH))
	_world = Node3D.new()
	_world.name = "World"
	add_child(_world)
	_build_terrain()
	_build_trees()
	for g in sim.groups:
		_build_group(g)
	_camera.bounds = sim.terrain.half()
	_camera.position = Vector3(0, 0, 14)
	_hud.setup(sim)


func _process(delta: float) -> void:
	if sim == null:
		return
	var sim_dt := delta * float(SPEEDS[speed_mode])
	_acc += sim_dt
	var steps := 0
	while _acc >= sim.tick and steps < 8:
		sim.step(sim.tick)
		_acc -= sim.tick
		steps += 1
	for e in sim.events:
		_on_event(e)
	sim.events.clear()
	selected.assign(selected.filter(func(g: BattleGroup) -> bool: return g.can_fight()))
	_anim_time += sim_dt
	_update_views(delta, sim_dt)
	_update_projectiles(sim_dt)
	_hud.refresh(sim, selected, speed_mode, _camera.camera)


# --- Input --------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var key := event as InputEventKey
		match key.keycode:
			KEY_SPACE:
				_on_speed("pause")
			KEY_T:
				_on_speed("normal" if speed_mode == "slow" else "slow")
			KEY_H:
				_on_order("hold")
			KEY_R:
				_on_order("retreat")
			KEY_L:
				_on_order("line")
			KEY_C:
				_on_order("column")
			KEY_X:
				_on_order("split")
			KEY_ESCAPE:
				selected.clear()
			KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8:
				var i := int(key.keycode - KEY_1)
				var mine := sim.groups_of(BattleSim.PLAYER)
				if i < mine.size():
					_select(mine[i], key.shift_pressed)
	elif event is InputEventMouseMotion and _press_ground != null:
		var mm := event as InputEventMouseMotion
		if mm.position.distance_to(_press_screen) > DRAG_PIXELS:
			_hud.set_box(Rect2(_press_screen, mm.position - _press_screen).abs())
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
			selected.clear()
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_press_screen = mb.position
				_press_ground = _camera.ground_point(mb.position, sim.terrain.height)
			else:
				_left_release(mb)


func _left_release(mb: InputEventMouseButton) -> void:
	var from: Variant = _press_ground
	_press_ground = null
	_hud.set_box(Rect2())
	if mb.position.distance_to(_press_screen) > DRAG_PIXELS:
		_box_select(Rect2(_press_screen, mb.position - _press_screen).abs(), mb.shift_pressed)
		return
	if from == null:
		return
	var g := _group_at(from)
	if g != null:
		_on_banner(g, mb.shift_pressed)
		return
	if not selected.is_empty():
		_give_move(from, null)


func _box_select(box: Rect2, add: bool) -> void:
	## Every group of yours with a soldier inside the box.
	if not add:
		selected.clear()
	for g in sim.groups_of(BattleSim.PLAYER):
		if not g.can_fight() or g in selected:
			continue
		for s in g.soldiers:
			if s.on_field():
				var world := _pos3(s.pos, 0.8)
				if not _camera.camera.is_position_behind(world) and box.has_point(_camera.camera.unproject_position(world)):
					selected.append(g)
					break


func _give_move(from: Vector2, to: Variant) -> void:
	var face := Vector2.ZERO
	if to != null and (to as Vector2).distance_to(from) > 2.0:
		face = ((to as Vector2) - from).normalized()
	var avg := Vector2.ZERO
	for g in selected:
		avg += g.anchor
	avg /= selected.size()
	var dir := face if face != Vector2.ZERO else (from - avg).normalized()
	if dir == Vector2.ZERO:
		dir = Vector2(0, -1)
	var right := Vector2(-dir.y, dir.x)
	var ordered := selected.duplicate()
	ordered.sort_custom(func(a: BattleGroup, b: BattleGroup) -> bool: return a.anchor.dot(right) < b.anchor.dot(right))
	for i in ordered.size():
		var offset := (i - (ordered.size() - 1) * 0.5) * GROUP_SPACING
		sim.order_move(ordered[i], from + right * offset, face)


func _group_at(p: Variant) -> BattleGroup:
	if p == null:
		return null
	var best: BattleGroup = null
	var best_d := 1.8
	for g in sim.groups:
		if not g.on_field():
			continue
		for s in g.soldiers:
			if s.on_field():
				var d := s.pos.distance_to(p)
				if d < best_d:
					best_d = d
					best = g
	return best


func _on_banner(g: BattleGroup, add: bool) -> void:
	## Own group: select it. Enemy group: the selected groups attack it.
	if g.team == BattleSim.PLAYER:
		_select(g, add)
	elif not selected.is_empty():
		for mine in selected:
			sim.order_attack(mine, g)


func _select(g: BattleGroup, add: bool) -> void:
	if not g.can_fight():
		return
	if not add:
		selected.clear()
	if g in selected:
		selected.erase(g)
	else:
		selected.append(g)


func _on_speed(mode: String) -> void:
	if mode == "pause":
		if speed_mode == "pause":
			speed_mode = _before_pause
		else:
			_before_pause = speed_mode
			speed_mode = "pause"
	else:
		speed_mode = mode


func _on_order(o: String) -> void:
	match o:
		"hold":
			for g in selected:
				sim.order_hold(g)
		"retreat":
			for g in selected:
				sim.order_retreat(g)
		"line", "column":
			for g in selected:
				sim.set_formation(g, o)
		"split":
			var added: Array[BattleGroup] = []
			for g in selected:
				var ng := sim.split_group(g)
				if ng != null:
					added.append(ng)
			selected.append_array(added)


# --- Building the scene ----------------------------------------------------------

func _mat(key: String, color: Color, unshaded := false, alpha := 1.0) -> StandardMaterial3D:
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(color, alpha)
	if unshaded:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if alpha < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mats[key] = m
	return m


func _build_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.38, 0.55, 0.78)
	sky_mat.sky_horizon_color = Color(0.72, 0.78, 0.82)
	sky_mat.ground_horizon_color = Color(0.55, 0.58, 0.5)
	sky.sky_material = sky_mat
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.6
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.rotation_degrees = Vector3(-50, -35, 0)
	sun.light_energy = 1.2
	sun.shadow_enabled = true
	add_child(sun)


func _ground_color(p: Vector2, h: float) -> Color:
	var t := sim.terrain
	var c := Color(0.42, 0.55, 0.27).lerp(Color(0.58, 0.6, 0.33), clampf(h / 4.0, 0.0, 1.0))
	if t.in_forest(p):
		c = Color(0.27, 0.38, 0.18)
	if h < 0.05 and t.has_river and absf(p.y - t.river_z) < t.river_hw + BattleTerrain.BANK:
		c = Color(0.55, 0.48, 0.34)
	var n := fposmod(sin(p.x * 12.9898 + p.y * 78.233) * 43758.5453, 1.0)
	return c.darkened(n * 0.08)


func _build_terrain() -> void:
	var t := sim.terrain
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cell := 1.0
	var n := int(t.size / cell)
	var h0 := -t.half()
	for iz in n:
		for ix in n:
			var a := Vector2(h0 + ix * cell, h0 + iz * cell)
			var b := a + Vector2(cell, 0)
			var c := a + Vector2(0, cell)
			var d := a + Vector2(cell, cell)
			# Front faces are clockwise seen from above: a, b, c then b, d, c.
			for tri in [[a, b, c], [b, d, c]]:
				var centre: Vector2 = (tri[0] + tri[1] + tri[2]) / 3.0
				var col := _ground_color(centre, t.height(centre))
				for v: Vector2 in tri:
					st.set_color(col)
					st.add_vertex(Vector3(v.x, t.height(v), v.y))
	st.generate_normals()
	var mesh := st.commit()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.95
	var mi := MeshInstance3D.new()
	mi.name = "Terrain"
	mi.mesh = mesh
	mi.material_override = mat
	_world.add_child(mi)
	var skirt := MeshInstance3D.new()
	var skirt_mesh := PlaneMesh.new()
	skirt_mesh.size = Vector2(t.size * 6.0, t.size * 6.0)
	skirt.mesh = skirt_mesh
	skirt.material_override = _mat("skirt", Color(0.3, 0.38, 0.22))
	skirt.position.y = -0.4
	_world.add_child(skirt)
	if t.has_river:
		var water := MeshInstance3D.new()
		water.name = "Water"
		var pm := PlaneMesh.new()
		pm.size = Vector2(t.size, (t.river_hw + BattleTerrain.BANK) * 2.0)
		water.mesh = pm
		var wm := _mat("water", Color(0.16, 0.32, 0.42), false, 0.8)
		wm.roughness = 0.1
		water.material_override = wm
		water.position = Vector3(0, BattleTerrain.WATER_LEVEL, t.river_z)
		_world.add_child(water)


func _build_trees() -> void:
	var t := sim.terrain
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var spots: Array[Vector3] = []
	for f in t.forests:
		var r: float = f["r"]
		var x := -r
		while x <= r:
			var z := -r
			while z <= r:
				var p := Vector2(float(f["x"]) + x + rng.randf_range(-0.8, 0.8), float(f["z"]) + z + rng.randf_range(-0.8, 0.8))
				if p.distance_to(Vector2(f["x"], f["z"])) < r - 0.5 and t.walkable(p):
					spots.append(Vector3(p.x, t.height(p), p.y))
				z += 2.6
			x += 2.6
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.12
	trunk.bottom_radius = 0.18
	trunk.height = 1.6
	trunk.radial_segments = 5
	var crown := CylinderMesh.new()
	crown.top_radius = 0.0
	crown.bottom_radius = 1.2
	crown.height = 3.2
	crown.radial_segments = 6
	for part in [[trunk, Color(0.35, 0.25, 0.15), 0.8], [crown, Color(0.16, 0.32, 0.16), 3.0]]:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = part[0]
		mm.instance_count = spots.size()
		for i in spots.size():
			var s := 0.85 + fposmod(spots[i].x * 3.7 + spots[i].z, 0.4)
			var basis := Basis().scaled(Vector3(s, s, s))
			mm.set_instance_transform(i, Transform3D(basis, spots[i] + Vector3(0, float(part[2]) * s, 0)))
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = _mat("tree%s" % str(part[1]), part[1])
		_world.add_child(mmi)


func _build_group(g: BattleGroup) -> void:
	var team_col: Color = TEAM_COLORS[g.team]
	var body_mat := _mat("body%d" % g.team, team_col)
	var skin := _mat("skin", Color(0.8, 0.62, 0.48))
	var wood := _mat("wood", Color(0.45, 0.32, 0.2))
	var body := CapsuleMesh.new()
	body.radius = 0.26
	body.height = 1.3
	body.radial_segments = 6
	body.rings = 2
	var head := SphereMesh.new()
	head.radius = 0.17
	head.height = 0.34
	head.radial_segments = 6
	head.rings = 3
	var weapon := BoxMesh.new()
	weapon.size = Vector3(0.05, 0.05, 2.2) if not g.is_ranged() else Vector3(0.04, 0.04, 0.7)
	for s in g.soldiers:
		if _soldier_views.has(s):
			continue
		var root := Node3D.new()
		var pivot := Node3D.new()
		root.add_child(pivot)
		var b := MeshInstance3D.new()
		b.mesh = body
		b.material_override = body_mat
		b.position.y = 0.65
		pivot.add_child(b)
		var h := MeshInstance3D.new()
		h.mesh = head
		h.material_override = skin
		h.position.y = 1.45
		pivot.add_child(h)
		var w := MeshInstance3D.new()
		w.mesh = weapon
		w.material_override = wood
		w.position = Vector3(0.3, 0.95, -0.4 if not g.is_ranged() else -0.1)
		pivot.add_child(w)
		_world.add_child(root)
		root.position = _pos3(s.pos)
		root.rotation.y = atan2(-s.facing.x, -s.facing.y)
		_soldier_views[s] = {"root": root, "pivot": pivot, "body": b, "parts": [b, h, w], "weapon": w,
			"rest_z": w.position.z, "flash": 0.0, "fall": -1.0, "phase": randf() * TAU, "body_mat": body_mat}
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.92
	torus.outer_radius = 1.0
	torus.rings = 24
	torus.ring_segments = 4
	ring.mesh = torus
	ring.material_override = _mat("ring", Color(1.0, 0.9, 0.3), true)
	ring.visible = false
	_world.add_child(ring)
	var banner := Node3D.new()
	var pole := MeshInstance3D.new()
	var pole_mesh := CylinderMesh.new()
	pole_mesh.top_radius = 0.04
	pole_mesh.bottom_radius = 0.04
	pole_mesh.height = 3.0
	pole.mesh = pole_mesh
	pole.material_override = wood
	pole.position.y = 1.5
	banner.add_child(pole)
	var flag := MeshInstance3D.new()
	var flag_mesh := BoxMesh.new()
	flag_mesh.size = Vector3(0.8, 0.55, 0.04)
	flag.mesh = flag_mesh
	flag.material_override = _mat("flag%d" % g.team, team_col.lightened(0.15))
	flag.position = Vector3(0.4, 2.7, 0)
	banner.add_child(flag)
	_world.add_child(banner)
	var dest := MeshInstance3D.new()
	var dest_mesh := TorusMesh.new()
	dest_mesh.inner_radius = 0.5
	dest_mesh.outer_radius = 0.65
	dest_mesh.rings = 16
	dest_mesh.ring_segments = 4
	dest.mesh = dest_mesh
	dest.material_override = _mat("dest", Color(0.5, 1.0, 0.5), true)
	dest.visible = false
	_world.add_child(dest)
	_views[g] = {"ring": ring, "banner": banner, "dest": dest}


# --- Updating the scene ---------------------------------------------------------

func _pos3(p: Vector2, lift := 0.0) -> Vector3:
	return Vector3(p.x, sim.terrain.height(p) + lift, p.y)


func _update_views(delta: float, sim_dt: float) -> void:
	var dead_mat := _mat("dead", Color(0.3, 0.27, 0.25))
	var flash_mat := _mat("flash", Color(1, 0.95, 0.85), true)
	var follow := clampf(delta * 14.0, 0.0, 1.0)
	for s: BattleSoldier in _soldier_views:
		var v: Dictionary = _soldier_views[s]
		var root: Node3D = v["root"]
		var pivot: Node3D = v["pivot"]
		if s.left:
			root.visible = false
			continue
		if not s.alive:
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
		var target := _pos3(s.pos)
		var moved := Vector2(target.x - root.position.x, target.z - root.position.z).length()
		root.position = root.position.lerp(target, follow)
		root.rotation.y = lerp_angle(root.rotation.y, atan2(-s.facing.x, -s.facing.y), follow)
		# Walk bob while moving.
		var bob := 0.0
		if moved > 0.02 and sim_dt > 0.0:
			bob = absf(sin(_anim_time * 11.0 + float(v["phase"]))) * 0.09
		# Lunge: the whole body steps into the blow, then back.
		var lunge := 0.0
		if s.swing < 0.3:
			lunge = sin(s.swing / 0.3 * PI) * (0.45 if not s.group.is_ranged() else 0.15)
		pivot.position = Vector3(0, bob, -lunge)
		pivot.rotation.x = -lunge * 0.35
		var w: Node3D = v["weapon"]
		w.position.z = float(v["rest_z"]) - lunge * 1.1
		# Hit flash.
		if float(v["flash"]) > 0.0:
			v["flash"] = float(v["flash"]) - sim_dt
			(v["body"] as MeshInstance3D).material_override = flash_mat if float(v["flash"]) > 0.0 else v["body_mat"]
	for g: BattleGroup in _views:
		var gv: Dictionary = _views[g]
		var c := g.centroid()
		var banner: Node3D = gv["banner"]
		banner.visible = g.on_field()
		banner.position = _pos3(c - g.facing * 1.6)
		var ring: MeshInstance3D = gv["ring"]
		ring.visible = g in selected
		if ring.visible:
			var r := g.width_m(1.4, 8, 2) * 0.5 + 1.6
			ring.position = _pos3(c, 0.15)
			ring.scale = Vector3(r, 1, r)
		var dest: MeshInstance3D = gv["dest"]
		dest.visible = ring.visible and not g.waypoints.is_empty() and g.order in ["move", "retreat"]
		if dest.visible:
			dest.position = _pos3(g.waypoints[-1], 0.15)


func _on_event(e: Dictionary) -> void:
	if e["type"] == "split":
		var ng: BattleGroup = e["new"]
		_build_group(ng)
		_hud.add_group(ng)
		_hud.rebuild_group(e["group"])
		return
	if e["type"] == "hit":
		var v: Variant = _soldier_views.get(e["soldier"])
		if v != null:
			v["flash"] = 0.12
		return
	if e["type"] != "shot":
		return
	var mi := MeshInstance3D.new()
	if e["unit"] == "slinger":
		var sm := SphereMesh.new()
		sm.radius = 0.08
		sm.height = 0.16
		sm.radial_segments = 4
		sm.rings = 2
		mi.mesh = sm
		mi.material_override = _mat("stone", Color(0.5, 0.48, 0.45))
	else:
		var bm := BoxMesh.new()
		bm.size = Vector3(0.03, 0.03, 0.8)
		mi.mesh = bm
		mi.material_override = _mat("arrow", Color(0.3, 0.22, 0.12))
	_world.add_child(mi)
	_projectiles.append({"node": mi, "from": e["from"], "to": e["to"], "flight": maxf(float(e["flight"]), 0.05), "t": 0.0})


func _update_projectiles(dt: float) -> void:
	var keep: Array[Dictionary] = []
	for p in _projectiles:
		p["t"] = float(p["t"]) + dt
		var k := float(p["t"]) / float(p["flight"])
		var node: MeshInstance3D = p["node"]
		if k >= 1.0:
			node.queue_free()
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
	_projectiles = keep
