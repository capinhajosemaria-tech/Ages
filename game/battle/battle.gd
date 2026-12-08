extends Node3D
## M1 combat prototype scene: draws a BattleSim (blockout art) and turns input into orders.
## Bad North style control: click a group (banner or soldier) or drag a box round several,
## then click the ground to move there or an enemy to attack it.

const SETUP_PATH := "res://data/common/test_battle.json"
const LOAD_TEST_PATH := "res://data/common/load_battle.json"
const RANKS := ["recruit", "veteran", "elite"]
const SPEEDS := {"pause": 0.0, "slow": 0.3, "normal": 1.0}
const GROUP_SPACING := 10.0
const DRAG_PIXELS := 10.0
const TEAM_COLORS := [Color(0.22, 0.4, 0.85), Color(0.78, 0.2, 0.14)]

var data: GameData
var sim: BattleSim
var selected_soldiers: Array[BattleSoldier] = []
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
var _mouse_ground: Variant = null
## "" or "line"/"column" while the player draws a formation with two clicks.
var _draw_mode := ""
var _draw_from: Variant = null
## Ability key ("F", "G") waiting for a click on an enemy, or "".
var _armed_key := ""
var _setup_path := SETUP_PATH
var _lines: MeshInstance3D
var _draw_ball: MeshInstance3D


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
	_hud.restart_pressed.connect(func() -> void: start_battle())
	_hud.load_test_pressed.connect(func() -> void: start_battle(LOAD_TEST_PATH if _setup_path == SETUP_PATH else SETUP_PATH))
	_hud.ability_pressed.connect(_on_ability_key)
	start_battle()


func start_battle(path := "") -> void:
	if path != "":
		_setup_path = path
	if _world != null:
		_world.free()
	_views.clear()
	_soldier_views.clear()
	_projectiles.clear()
	selected_soldiers.clear()
	_cancel_draw()
	speed_mode = "normal"
	sim = BattleSim.create(data, GameData.read_json(_setup_path))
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
	selected_soldiers.assign(selected_soldiers.filter(func(s: BattleSoldier) -> bool: return s.on_field() and s.group.can_fight()))
	_anim_time += sim_dt
	_update_views(delta, sim_dt)
	_update_projectiles(sim_dt)
	_draw_overlay()
	_hud.refresh(sim, selected_groups(), speed_mode, _camera.camera, _draw_mode, _draw_from != null, _armed_key)


# --- Input --------------------------------------------------------------------
# Selection is a set of soldiers. Clicking a soldier or banner picks its whole group; a box picks
# exactly the soldiers inside it. When an order is given, soldiers taken from several groups
# become a new group per unit type (sim.regroup), so morale and flanks stay per group.

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var key := event as InputEventKey
		match key.keycode:
			KEY_SPACE:
				_on_speed("pause")
			KEY_T:
				_on_speed("normal" if speed_mode == "slow" else "slow")
			KEY_H:
				_on_order("defend")
			KEY_R:
				_on_order("retreat")
			KEY_L:
				_on_order("line")
			KEY_C:
				_on_order("column")
			KEY_X:
				_on_order("split")
			KEY_I:
				_hud.toggle_stats()
			KEY_F:
				_on_ability_key("F")
			KEY_G:
				_on_ability_key("G")
			KEY_ESCAPE:
				if _draw_mode != "" or _armed_key != "":
					_cancel_draw()
				else:
					selected_soldiers.clear()
			KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8:
				var i := int(key.keycode - KEY_1)
				var mine := _player_groups()
				if i < mine.size():
					_select_group(mine[i], key.shift_pressed)
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		_mouse_ground = _camera.ground_point(mm.position, sim.terrain.height)
		if _press_ground != null and _draw_mode == "" and mm.position.distance_to(_press_screen) > DRAG_PIXELS:
			_hud.set_box(Rect2(_press_screen, mm.position - _press_screen).abs())
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
			if _draw_mode != "" or _armed_key != "":
				_cancel_draw()
			else:
				selected_soldiers.clear()
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			if _draw_mode != "":
				if mb.pressed:
					_draw_click(_camera.ground_point(mb.position, sim.terrain.height))
				return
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
	if not selected_soldiers.is_empty():
		_give_move(from)


func _box_select(box: Rect2, add: bool) -> void:
	## Exactly the soldiers of yours inside the box.
	if not add:
		selected_soldiers.clear()
	for g in _player_groups():
		for s in g.soldiers:
			if s.on_field() and not s in selected_soldiers:
				var world := _pos3(s.pos, 0.8)
				if not _camera.camera.is_position_behind(world) and box.has_point(_camera.camera.unproject_position(world)):
					selected_soldiers.append(s)


func _player_groups() -> Array[BattleGroup]:
	var out: Array[BattleGroup] = []
	for g in sim.groups_of(BattleSim.PLAYER):
		if g.can_fight():
			out.append(g)
	return out


func selected_groups() -> Array[BattleGroup]:
	## Groups that have at least one selected soldier (for display).
	var out: Array[BattleGroup] = []
	for s in selected_soldiers:
		if s.group != null and not s.group in out:
			out.append(s.group)
	return out


func _commit_selection() -> Array[BattleGroup]:
	## Turn the selected soldiers into whole groups, ready for an order.
	return sim.regroup(selected_soldiers)


func _give_move(to: Vector2) -> void:
	var gs := _commit_selection()
	if gs.is_empty():
		return
	var avg := Vector2.ZERO
	for g in gs:
		avg += g.anchor
	avg /= gs.size()
	var dir := (to - avg).normalized()
	if dir == Vector2.ZERO:
		dir = Vector2(0, -1)
	var right := Vector2(-dir.y, dir.x)
	gs.sort_custom(func(a: BattleGroup, b: BattleGroup) -> bool: return a.anchor.dot(right) < b.anchor.dot(right))
	for i in gs.size():
		var offset := (i - (gs.size() - 1) * 0.5) * GROUP_SPACING
		sim.order_move(gs[i], to + right * offset)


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
	## Own group: select it. Enemy group: the selection charges it and follows it.
	if g.team == BattleSim.PLAYER:
		_select_group(g, add)
		_armed_key = ""
	elif not selected_soldiers.is_empty():
		if _armed_key != "":
			_use_targeted(_armed_key, g)
			_armed_key = ""
			return
		for mine in _commit_selection():
			sim.order_attack(mine, g)


func _ability_for_key(g: BattleGroup, key: String) -> Dictionary:
	for a in sim.abilities_of(g):
		if String(a.get("key", "")) == key:
			return a
	return {}


func _on_ability_key(key: String) -> void:
	## F / G: each selected group uses its ability on that key. Targeted ones wait for a click on an enemy.
	if selected_soldiers.is_empty():
		return
	var targeted := false
	var reasons: Array[String] = []
	for g in _commit_selection():
		var a := _ability_for_key(g, key)
		if a.is_empty():
			continue
		if a.get("targeted", false):
			targeted = true
		else:
			var why := sim.can_use(g, a["id"])
			if why == "":
				sim.use_ability(g, a["id"])
			else:
				reasons.append("%s: %s" % [a["name"], why])
	if targeted:
		_armed_key = key
		_draw_mode = ""
		_draw_from = null
	if not reasons.is_empty():
		_hud.flash(reasons[0])


func _use_targeted(key: String, target: BattleGroup) -> void:
	var reasons: Array[String] = []
	for g in _commit_selection():
		var a := _ability_for_key(g, key)
		if a.is_empty() or not a.get("targeted", false):
			continue
		var why := sim.can_use(g, a["id"], target)
		if why == "":
			sim.use_ability(g, a["id"], target)
		else:
			reasons.append("%s: %s" % [a["name"], why])
	if not reasons.is_empty():
		_hud.flash(reasons[0])


func _select_group(g: BattleGroup, add: bool) -> void:
	if not g.can_fight():
		return
	var all_in := true
	for s in g.soldiers:
		if s.on_field() and not s in selected_soldiers:
			all_in = false
	if not add:
		selected_soldiers.clear()
	elif all_in:
		for s in g.soldiers:
			selected_soldiers.erase(s)
		return
	for s in g.soldiers:
		if s.on_field() and not s in selected_soldiers:
			selected_soldiers.append(s)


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
	if o == "stats":
		_hud.toggle_stats()
		return
	if selected_soldiers.is_empty():
		return
	match o:
		"defend":
			for g in _commit_selection():
				sim.order_defend(g)
		"retreat":
			for g in _commit_selection():
				sim.order_retreat(g)
		"line", "column":
			_draw_mode = o
			_draw_from = null
		"split":
			for g in _commit_selection():
				sim.split_group(g)
		"rank":
			for g in _commit_selection():
				sim.set_rank(g, RANKS[(RANKS.find(g.rank) + 1) % RANKS.size()])
				_hud.rebuild_group(g)


# --- Drawing a line or column: first click, guide line, second click ----------

func _draw_click(p: Variant) -> void:
	if p == null:
		return
	if _draw_from == null:
		_draw_from = p
		return
	var a: Vector2 = _draw_from
	var b: Vector2 = p
	if a.distance_to(b) < 1.0:
		_give_move(a)
	else:
		sim.order_formation(_commit_selection(), a, b, _draw_mode, _enemy_centre())
	_cancel_draw()


func _cancel_draw() -> void:
	_draw_mode = ""
	_draw_from = null
	_armed_key = ""


func _enemy_centre() -> Vector2:
	var c := Vector2.ZERO
	var n := 0
	for g in sim.groups_of(BattleSim.ENEMY):
		if g.on_field():
			c += g.centroid()
			n += 1
	return c / n if n > 0 else Vector2(0, -sim.terrain.half())


func _draw_preview() -> Array[Vector2]:
	## Where the selected soldiers would stand if the second click were at the mouse.
	var out: Array[Vector2] = []
	if _draw_from == null or _mouse_ground == null:
		return out
	var a: Vector2 = _draw_from
	var b: Vector2 = _mouse_ground
	var n := selected_soldiers.size()
	if n == 0 or a.distance_to(b) < 0.5:
		return out
	var dir := (b - a).normalized()
	if _draw_mode == "line":
		var face := Vector2(-dir.y, dir.x)
		if face.dot(_enemy_centre() - (a + b) * 0.5) < 0.0:
			face = -face
		var files := clampi(int(round(a.distance_to(b) / 1.4)) + 1, 1, n)
		for i in n:
			var rank := i / files
			var f := i % files
			var along := a.distance_to(b) * (f / float(maxi(files - 1, 1))) if files > 1 else a.distance_to(b) * 0.5
			out.append(a + dir * along - face * rank * 1.4)
	else:
		var right := Vector2(-dir.y, dir.x)
		for i in n:
			out.append(b - dir * (i / 2) * 1.4 + right * ((i % 2) - 0.5) * 1.4)
	return out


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
	## Grass gets lighter and drier with height, so high ground reads at a glance.
	var t := sim.terrain
	var c := Color(0.36, 0.52, 0.24).lerp(Color(0.62, 0.62, 0.36), clampf(h / 7.0, 0.0, 1.0))
	if t.in_forest(p):
		c = Color(0.25, 0.36, 0.17)
	if h < 0.05 and t.has_river and absf(p.y - t.river_z) < t.river_hw + BattleTerrain.BANK:
		c = Color(0.55, 0.48, 0.34)
	var n := fposmod(sin(p.x * 12.9898 + p.y * 78.233) * 43758.5453, 1.0)
	return c.darkened(n * 0.05)


func _build_terrain() -> void:
	var t := sim.terrain
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cell := 0.5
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
				var v3: Array[Vector3] = []
				var lo := INF
				var hi := -INF
				for v: Vector2 in tri:
					var hv := t.height(v)
					v3.append(Vector3(v.x, hv, v.y))
					lo = minf(lo, hv)
					hi = maxf(hi, hv)
				var centre: Vector2 = (tri[0] + tri[1] + tri[2]) / 3.0
				var col := _ground_color(centre, t.height(centre))
				# Slopes darker, and a contour line every metre of height.
				var normal := (v3[1] - v3[0]).cross(v3[2] - v3[0]).normalized()
				col = col.darkened(clampf((1.0 - absf(normal.y)) * 2.2, 0.0, 0.35))
				if lo > 0.3 and floorf(lo) != floorf(hi):
					col = col.darkened(0.22)
				for v in v3:
					st.set_color(col)
					st.add_vertex(v)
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
		var shield: MeshInstance3D = null
		if g.unit.get("shield", false):
			shield = MeshInstance3D.new()
			var sm := CylinderMesh.new()
			sm.top_radius = 0.36
			sm.bottom_radius = 0.36
			sm.height = 0.06
			sm.radial_segments = 8
			shield.mesh = sm
			shield.material_override = _mat("shield%d" % g.team, team_col.darkened(0.35))
			shield.rotation = Vector3(deg_to_rad(90), 0, 0)
			shield.position = Vector3(-0.32, 0.8, -0.18)
			pivot.add_child(shield)
		var sel := MeshInstance3D.new()
		sel.mesh = _sel_mesh()
		sel.material_override = _mat("ring", Color(1.0, 0.9, 0.3), true)
		sel.position.y = 0.08
		sel.visible = false
		root.add_child(sel)
		_world.add_child(root)
		root.position = _pos3(s.pos)
		root.rotation.y = atan2(-s.facing.x, -s.facing.y)
		_soldier_views[s] = {"root": root, "pivot": pivot, "body": b, "parts": [b, h, w], "weapon": w,
			"rest_z": w.position.z, "sel": sel, "shield": shield, "flash": 0.0, "fall": -1.0, "phase": randf() * TAU, "body_mat": body_mat}
		if shield != null:
			(_soldier_views[s]["parts"] as Array).append(shield)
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
	var range_ring := MeshInstance3D.new()
	var range_mesh := TorusMesh.new()
	range_mesh.inner_radius = 0.985
	range_mesh.outer_radius = 1.0
	range_mesh.rings = 64
	range_mesh.ring_segments = 3
	range_ring.mesh = range_mesh
	range_ring.material_override = _mat("range", Color(1.0, 0.95, 0.6, 0.6), true, 0.6)
	range_ring.visible = false
	_world.add_child(range_ring)
	_views[g] = {"ring": ring, "banner": banner, "dest": dest, "range": range_ring}


# --- Updating the scene ---------------------------------------------------------

func _pos3(p: Vector2, lift := 0.0) -> Vector3:
	return Vector3(p.x, sim.terrain.height(p) + lift, p.y)


func _update_views(delta: float, sim_dt: float) -> void:
	var dead_mat := _mat("dead", Color(0.3, 0.27, 0.25))
	var flash_mat := _mat("flash", Color(1, 0.95, 0.85), true)
	var follow := clampf(delta * 14.0, 0.0, 1.0)
	var chosen := {}
	for s in selected_soldiers:
		chosen[s] = true
	var shown := selected_groups()
	for s: BattleSoldier in _soldier_views:
		var v: Dictionary = _soldier_views[s]
		var root: Node3D = v["root"]
		var pivot: Node3D = v["pivot"]
		(v["sel"] as MeshInstance3D).visible = chosen.has(s)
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
		var sh: Variant = v["shield"]
		if sh != null:
			(sh as Node3D).position = Vector3(-0.05, 0.85, -0.38) if s.group.shield_wall else Vector3(-0.32, 0.8, -0.18)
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
		var is_shown := g in shown and g.on_field()
		(gv["ring"] as MeshInstance3D).visible = false
		var range_ring: MeshInstance3D = gv["range"]
		range_ring.visible = is_shown and g.is_ranged() and g.ammo_left() > 0
		if range_ring.visible:
			var r := float(g.unit.get("range", 20))
			range_ring.position = _pos3(c, 0.3)
			range_ring.scale = Vector3(r, 1, r)
		var dest: MeshInstance3D = gv["dest"]
		dest.visible = g.on_field() and g.team == BattleSim.PLAYER and not g.waypoints.is_empty() and g.order in ["move", "retreat"]
		if dest.visible:
			dest.position = _pos3(g.waypoints[-1], 0.15)


func _sel_mesh() -> TorusMesh:
	if not _mats.has("sel_mesh"):
		var t := TorusMesh.new()
		t.inner_radius = 0.38
		t.outer_radius = 0.48
		t.rings = 12
		t.ring_segments = 3
		_mats["sel_mesh"] = t
	return _mats["sel_mesh"]


func _draw_overlay() -> void:
	## Movement lines for every group, and the guide while drawing a line or column.
	if _lines == null or not is_instance_valid(_lines):
		_lines = MeshInstance3D.new()
		_lines.mesh = ImmediateMesh.new()
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.vertex_color_use_as_albedo = true
		m.no_depth_test = true
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_lines.material_override = m
		_lines.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_world.add_child(_lines)
		_draw_ball = MeshInstance3D.new()
		var ball := SphereMesh.new()
		ball.radius = 0.35
		ball.height = 0.7
		_draw_ball.mesh = ball
		_draw_ball.material_override = _mat("ring", Color(1.0, 0.9, 0.3), true)
		_world.add_child(_draw_ball)
	var im := _lines.mesh as ImmediateMesh
	im.clear_surfaces()
	im.surface_begin(Mesh.PRIMITIVE_LINES)
	var any := false
	for g in sim.groups:
		if not g.on_field() or g.state == "routing":
			continue
		var pts: Array[Vector2] = [g.centroid()]
		if g.order == "attack" and g.target_group != null and g.target_group.on_field():
			pts.append(g.target_group.centroid())
		elif g.order in ["move", "retreat"]:
			pts.append_array(g.waypoints)
		if pts.size() < 2:
			continue
		var col := Color(1, 1, 1, 0.75) if g.team == BattleSim.PLAYER else Color(1, 0.45, 0.35, 0.6)
		for i in pts.size() - 1:
			any = _ground_line(im, pts[i], pts[i + 1], col) or any
	_draw_ball.visible = _draw_from != null
	if _draw_from != null:
		_draw_ball.position = _pos3(_draw_from, 0.4)
		if _mouse_ground != null:
			any = _ground_line(im, _draw_from, _mouse_ground, Color(1, 0.9, 0.3, 0.95)) or any
			for p in _draw_preview():
				_ground_line(im, p + Vector2(-0.3, -0.3), p + Vector2(0.3, 0.3), Color(1, 0.9, 0.3, 0.9))
				_ground_line(im, p + Vector2(-0.3, 0.3), p + Vector2(0.3, -0.3), Color(1, 0.9, 0.3, 0.9))
				any = true
	if not any:
		# An ImmediateMesh surface needs at least one vertex pair.
		im.surface_set_color(Color(0, 0, 0, 0))
		im.surface_add_vertex(Vector3.ZERO)
		im.surface_add_vertex(Vector3.ZERO)
	im.surface_end()


func _ground_line(im: ImmediateMesh, a: Vector2, b: Vector2, col: Color) -> bool:
	## A line that follows the ground, in steps of about a metre.
	var steps := maxi(1, int(a.distance_to(b)))
	for i in steps:
		var p := a.lerp(b, float(i) / steps)
		var q := a.lerp(b, float(i + 1) / steps)
		im.surface_set_color(col)
		im.surface_add_vertex(_pos3(p, 0.25))
		im.surface_set_color(col)
		im.surface_add_vertex(_pos3(q, 0.25))
	return true


func _on_event(e: Dictionary) -> void:
	if e["type"] == "split":
		var ng: BattleGroup = e["new"]
		_build_group(ng)
		_hud.add_group(ng)
		_hud.rebuild_group(e["group"])
		return
	if e["type"] == "regroup":
		var rg: BattleGroup = e["group"]
		_build_group(rg)
		_hud.add_group(rg)
		for old: BattleGroup in e["from"]:
			_hud.rebuild_group(old)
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
