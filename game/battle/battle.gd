extends Node3D
## M1 combat prototype scene: draws a BattleSim (blockout art) and turns input into orders.
## Bad North style control: click a group (banner or soldier) or drag a box round several,
## then click the ground to move there or an enemy to attack it.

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
## Armies chosen on the setup screen ([player, enemy]); empty = the map file's defaults.
var _armies: Array = []
var _roster: Dictionary = {}
## Map file (under data/) of the current battle.
var _map_file := "common/test_battle.json"
## Who attacks, enemy behaviour and starting formations from the setup screen.
var _options: Dictionary = {}
## Who commands each side (0.1.26 test mode, zé): "player" (you against the AI), "both" (you command
## both armies) or "watch" (the AI commands both and you watch).
var control := "player"
## The AI for your side when it plays both ("watch").
var _ai_player: BattleAI = null
## Bad North slow motion (0.1.26, zé): the battle slows while you pick a group or aim an ability,
## and runs on once the order is given or the pick is dropped.
var _aiming := false
var _lines: MeshInstance3D
var _draw_ball: MeshInstance3D
## Painted rings on the ground where the selected groups are going (kit 2), and the cursor in use.
var _rings: Array[Sprite3D] = []
var _cursor := ""
const CURSOR_HOT := {"arrow": Vector2(3, 2), "select": Vector2(3, 2), "attack": Vector2(4, 3),
	"move": Vector2(10, 36), "draw": Vector2(3, 3), "no": Vector2(20, 20)}


func _ready() -> void:
	GameData.use_user_stats = true
	data = GameData.load_all()
	_build_environment()
	_camera = BattleCamera.new()
	_camera.name = "CameraRig"
	add_child(_camera)
	_hud = BattleHud.new()
	_hud.name = "HUD"
	add_child(_hud)
	_hud.banner_pressed.connect(_on_banner)
	_hud.minimap_clicked.connect(func(w: Vector2) -> void:
		_camera.position.x = w.x
		_camera.position.z = w.y)
	_hud.order_pressed.connect(_on_order)
	_hud.speed_pressed.connect(_on_speed)
	_hud.restart_pressed.connect(func() -> void:
		_next_music()
		start_battle(_armies, _map_file, _options))
	_hud.armies_chosen.connect(func(a: Array, m: String, o: Dictionary) -> void:
		_next_music()
		start_battle(a, m, o))
	_hud.start_pressed.connect(_start_fight)
	_hud.save_requested.connect(func(title: String) -> void:
		_hud.flash("Saved \"%s\" under Scenarios > Your battles." % title if save_battle(title) != "" else "Could not save the battle."))
	_hud.ability_pressed.connect(_on_ability_key)
	_hud.stats_saved.connect(func() -> void:
		_load_roster()
		_hud.flash("Your numbers apply from the next battle you start."))
	var list := _load_roster()
	var maps: Array = GameData.read_json(GameData.DATA_DIR + "/common/battle_maps.json").get("maps", [])
	_hud.build_setup(list, maps)
	start_battle()
	_hud.show_setup()


func _next_music() -> void:
	## Each battle you start plays the next of zé's combat tracks (0.1.27).
	var m := get_node_or_null("/root/Music") as MusicPlayer
	if m != null:
		m.next_combat()


func _load_roster() -> Array:
	## The game's data with zé's own numbers over it (Unit stats); tribal troops plus the Bronze ones,
	## to try out on the setup screen. Called again when he saves new numbers.
	data = GameData.load_all()
	_roster.clear()
	var list: Array = []
	for era in ["tribal", "bronze"]:
		for u: Dictionary in data.rosters[era]:
			if _roster.has(u["id"]):
				continue
			var rec := u.duplicate()
			rec["_era"] = era
			_roster[u["id"]] = rec
			list.append(rec)
	return list


func start_battle(armies: Array = [], map_file := "", options: Dictionary = {}) -> void:
	## A new battle on the chosen map, starting with deployment.
	_armies = armies
	_options = options
	if map_file != "":
		_map_file = map_file
	if _world != null:
		_world.free()
	_views.clear()
	_soldier_views.clear()
	_projectiles.clear()
	selected_soldiers.clear()
	_cancel_draw()
	speed_mode = "normal"
	var setup := GameData.read_json(GameData.DATA_DIR + "/" + _map_file)
	if _options.has("teams"):
		# A scenario (built in or saved from the sandbox): every group where it was placed.
		var teams: Array = _options["teams"]
		setup["teams"] = [{"groups": teams[0].duplicate(true)}, {"groups": teams[1].duplicate(true)}]
		if _options.has("deploy_line"):
			setup["deploy_line"] = float(_options["deploy_line"])
	elif not _armies.is_empty():
		setup = BattleSetup.build(setup, _roster, _armies, _options.get("layouts", []))
	match String(_options.get("attacker", "")):
		"player":
			setup["enemy_posture"] = "defend"
		"enemy":
			setup["enemy_posture"] = "attack"
		"both":
			setup["enemy_posture"] = "attack"
			setup["ai_style"] = "aggressive"
	if _options.has("ai_style") and _options.get("attacker", "") != "both":
		setup["ai_style"] = _options["ai_style"]
	setup["difficulty"] = String(_options.get("difficulty", "easier"))
	sim = BattleSim.create(data, setup)
	control = String(_options.get("control", "player"))
	_ai_player = null
	_aiming = false
	if control == "both":
		sim.ai = null
	elif control == "watch":
		_ai_player = BattleAI.new(BattleSim.PLAYER)
		_ai_player.posture = "defend" if String(_options.get("attacker", "")) == "enemy" else "attack"
		_ai_player.style = String(_options.get("ai_style", "balanced"))
	_world = Node3D.new()
	_world.name = "World"
	add_child(_world)
	_build_terrain()
	_build_trees()
	_build_features()
	for g in sim.groups:
		_build_group(g)
	_camera.bounds = sim.terrain.half()
	# Big maps (War, Siege: 240 m) need a longer zoom out (0.1.24).
	_camera.max_distance = maxf(90.0, sim.terrain.half() * 1.1)
	var spawn: Dictionary = setup.get("spawn", {}).get("player", {})
	_camera.position = Vector3(float(spawn.get("x", 0)), 0, float(spawn.get("z", 26)) - 18.0)
	_hud.setup(sim)


func save_battle(title: String) -> String:
	## Sandbox: keep this deployment (both armies where they stand), the map and the options as a
	## scenario of zé's own, listed under Scenarios > Your battles. Returns the file, "" if it failed.
	if sim == null or title.strip_edges() == "":
		return ""
	var slug := title.strip_edges().to_lower().validate_filename().replace(" ", "_")
	DirAccess.make_dir_recursive_absolute(SetupScreen.USER_DIR)
	var path := SetupScreen.USER_DIR + "/" + slug + ".json"
	var opts := _options.duplicate(true)
	opts.erase("teams")
	var rec := {"format": 1, "name": title.strip_edges(), "map_file": _map_file,
		"attacker": String(opts.get("attacker", "enemy")), "ai_style": String(opts.get("ai_style", "balanced")),
		"text": "Your own battle, saved %s." % Time.get_date_string_from_system(), "teams": sim.deployment()}
	if _options.has("deploy_line"):
		rec["deploy_line"] = _options["deploy_line"]
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return ""
	f.store_string(JSON.stringify(rec, "  "))
	f.close()
	_hud.refresh_scenarios()
	return path


func _start_fight() -> void:
	if sim.phase == "deploy":
		sim.start_battle()
		_hud.flash("The battle begins!")


func _process(delta: float) -> void:
	if sim == null:
		return
	# The battle waits while the battle menu is open (zé 0.1.25: Esc opens it mid-battle).
	var rate := float(SPEEDS[speed_mode])
	if (_aiming or _armed_key != "" or _draw_mode != "") and sim.phase == "battle" and speed_mode == "normal":
		rate = float(SPEEDS["slow"])
	var sim_dt := 0.0 if _hud.battle_waits() else delta * rate
	_acc += sim_dt
	var steps := 0
	while _acc >= sim.tick and steps < 8:
		for g in sim.groups:
			for s in g.soldiers:
				s.prev_pos = s.pos
		if _ai_player != null and sim.phase == "battle":
			_ai_player.update(sim)
		sim.step(sim.tick)
		_acc -= sim.tick
		steps += 1
	for e in sim.events:
		_on_event(e)
	sim.events.clear()
	selected_soldiers.assign(selected_soldiers.filter(func(s: BattleSoldier) -> bool:
		return s.on_field() and s.group.can_fight() and can_command(s.team)))
	if selected_soldiers.is_empty() and _armed_key == "" and _draw_mode == "":
		_aiming = false
	_anim_time += sim_dt
	_update_views(delta, sim_dt)
	_update_projectiles(sim_dt)
	_draw_overlay()
	_draw_rings()
	_update_cursor()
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
			KEY_V:
				_on_ability_key("V")
			KEY_Z:
				_on_order("advance" if not selected_soldiers.is_empty() else "advance_all")
			KEY_A:
				if key.ctrl_pressed:
					selected_soldiers.clear()
					for g in _player_groups():
						_select_group(g, true)
			KEY_B:
				_on_order("flank")
			KEY_N:
				_hud.toggle_music()
			KEY_ENTER, KEY_KP_ENTER:
				_start_fight()
			KEY_ESCAPE:
				# Esc steps back one thing at a time: an armed order, then the selection, then the
				# battle menu (zé 0.1.25: no way back to the battle list from inside a battle).
				if _hud.setup_visible():
					_hud.hide_setup()
				elif _draw_mode != "" or _armed_key != "":
					_cancel_draw()
				elif not selected_soldiers.is_empty():
					selected_soldiers.clear()
				else:
					_hud.show_setup(true)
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
	## Exactly the soldiers of yours inside the box. While deploying, the enemy's too if the box holds none of yours.
	if not add:
		selected_soldiers.clear()
	var teams: Array = []
	for t: int in [BattleSim.PLAYER, BattleSim.ENEMY]:
		if can_command(t):
			teams.append(t)
	for team: int in teams:
		if team == BattleSim.ENEMY and not selected_soldiers.is_empty():
			break
		if not selected_soldiers.is_empty() and selected_soldiers[0].team != team:
			continue
		for g in sim.groups_of(team):
			if not g.can_fight():
				continue
			for s in g.soldiers:
				if s.on_field() and not s in selected_soldiers:
					var world := _pos3(s.pos, 0.8)
					if not _camera.camera.is_position_behind(world) and box.has_point(_camera.camera.unproject_position(world)):
						selected_soldiers.append(s)
	_aiming = sim.phase == "battle" and not selected_soldiers.is_empty()


func can_command(team: int) -> bool:
	## Whose groups the mouse and keys may pick and order. While deploying, both armies (to set up a test).
	if sim.phase == "deploy":
		return true
	match control:
		"both":
			return true
		"watch":
			return false
	return team == BattleSim.PLAYER


func _player_groups() -> Array[BattleGroup]:
	## Your groups (number keys, Ctrl+A, general advance); in "both" the army of the current pick.
	var team := BattleSim.PLAYER
	if control == "both" and not selected_soldiers.is_empty():
		team = selected_soldiers[0].team
	var out: Array[BattleGroup] = []
	for g in sim.groups_of(team):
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
	_aiming = false
	var gs := _commit_selection()
	if gs.is_empty():
		return
	var avg := Vector2.ZERO
	for g in gs:
		avg += g.anchor
	avg /= gs.size()
	var enemy_sel := selected_soldiers[0].team == BattleSim.ENEMY if not selected_soldiers.is_empty() else false
	if sim.phase == "deploy" and not enemy_sel and to.y < sim.deploy_line:
		_hud.flash("Stay on your side until the battle starts")
	if sim.phase == "deploy" and enemy_sel and to.y > sim.enemy_deploy_line():
		_hud.flash("The enemy stays on its side until the battle starts")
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
	## While deploying, enemy groups can be picked and placed too (to set up test scenarios).
	var sel_team := selected_soldiers[0].team if not selected_soldiers.is_empty() else -1
	var foe := sim.phase == "battle" and sel_team >= 0 and g.team != sel_team
	if not foe and can_command(g.team):
		_select_group(g, add)
		_armed_key = ""
	elif foe:
		_aiming = false
		if _armed_key == "FLANK":
			for mine in _commit_selection():
				sim.order_encircle(mine, g)
			_armed_key = ""
			return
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
	_aiming = targeted and sim.phase == "battle"
	if targeted:
		_armed_key = key
		_draw_mode = ""
		_draw_from = null
	if not reasons.is_empty():
		_hud.flash(reasons[0])


func _use_targeted(key: String, target: BattleGroup) -> void:
	_aiming = false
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
	if not selected_soldiers.is_empty() and selected_soldiers[0].team != g.team:
		add = false
	if not add:
		selected_soldiers.clear()
	elif all_in:
		for s in g.soldiers:
			selected_soldiers.erase(s)
		return
	for s in g.soldiers:
		if s.on_field() and not s in selected_soldiers:
			selected_soldiers.append(s)
	_aiming = sim.phase == "battle" and not selected_soldiers.is_empty()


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
	_aiming = false
	if o == "stats":
		_hud.toggle_stats()
		return
	if o == "advance_all":
		_toggle_advance(_player_groups())
		return
	if selected_soldiers.is_empty():
		return
	match o:
		"defend":
			for g in _commit_selection():
				sim.order_defend(g)
		"retreat":
			for g in _commit_selection():
				sim.order_fall_back(g)
		"line", "column":
			_draw_mode = o
			_draw_from = null
		"advance":
			_toggle_advance(_commit_selection())
		"flank":
			if sim.phase == "deploy":
				_hud.flash("Start the battle first")
				return
			_armed_key = "FLANK"
			_draw_mode = ""
			_draw_from = null
		"split":
			for g in _commit_selection():
				sim.split_group(g)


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
		sim.order_formation(_commit_selection(), a, b, _draw_mode, _foe_centre())
	_cancel_draw()


func _toggle_advance(gs: Array[BattleGroup]) -> void:
	## Z (zé 0.1.23): each group marches on the nearest enemy and attacks it.
	if sim.phase == "deploy":
		_hud.flash("Start the battle first")
		return
	var any := false
	for g in gs:
		var foe := sim.nearest_foe(g)
		if foe != null:
			sim.order_attack(g, foe)
			any = true
	if any:
		_hud.flash("Advance!")


func _cancel_draw() -> void:
	_draw_mode = ""
	_draw_from = null
	_armed_key = ""


func _foe_centre() -> Vector2:
	## Centre of the other army from the selection's point of view (the enemy's, or yours when placing the enemy).
	var foe := BattleSim.ENEMY
	if not selected_soldiers.is_empty() and selected_soldiers[0].team == BattleSim.ENEMY:
		foe = BattleSim.PLAYER
	var c := Vector2.ZERO
	var n := 0
	for g in sim.groups_of(foe):
		if g.on_field():
			c += g.centroid()
			n += 1
	return c / n if n > 0 else Vector2(0, sim.terrain.half() * (1.0 if foe == BattleSim.PLAYER else -1.0))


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
		if face.dot(_foe_centre() - (a + b) * 0.5) < 0.0:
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


func _ground_color(p: Vector2, h: float, steep: float) -> Color:
	## Grass in patches, drier and lighter higher up; bare earth then rock on steep slopes; dark rock on cliffs.
	var t := sim.terrain
	var patch := t._value_noise(p / 9.0 + Vector2(40, 40))
	var fine := t._value_noise(p / 2.3 + Vector2(-13, 7))
	var grass := Color(0.34, 0.5, 0.22).lerp(Color(0.45, 0.56, 0.25), patch)
	grass = grass.lerp(Color(0.52, 0.55, 0.3), clampf((h - 2.0) / 12.0, 0.0, 0.5))
	var c := grass
	if t.in_forest(p):
		c = Color(0.23, 0.33, 0.15).lerp(Color(0.3, 0.32, 0.16), patch)
	# Slope: dirt from about 30 degrees, rock from about 45.
	var dirt := Color(0.5, 0.42, 0.3)
	var rock := Color(0.44, 0.42, 0.39).lerp(Color(0.36, 0.34, 0.32), fine)
	c = c.lerp(dirt, smoothstep(0.32, 0.5, steep) * 0.8)
	c = c.lerp(rock, smoothstep(0.45, 0.62, steep))
	if t.is_cliff(p):
		c = rock.darkened(0.12)
	if h < 0.05 and t.has_river and absf(p.y - t.river_center(p.x)) < t.river_hw + BattleTerrain.BANK:
		c = Color(0.55, 0.48, 0.34)
	return c.darkened(fine * 0.06)


func _build_terrain() -> void:
	var t := sim.terrain
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cell := 0.75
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
					var hv := t.ground_height(v)
					v3.append(Vector3(v.x, hv, v.y))
					lo = minf(lo, hv)
					hi = maxf(hi, hv)
				var centre: Vector2 = (tri[0] + tri[1] + tri[2]) / 3.0
				var normal := (v3[1] - v3[0]).cross(v3[2] - v3[0]).normalized()
				var steep := 1.0 - absf(normal.y)
				var col := _ground_color(centre, t.ground_height(centre), steep)
				col = col.darkened(clampf(steep * 1.2, 0.0, 0.25))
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
	_build_contours()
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
		# A bending river: one plane over the whole band it swings through (dry ground stands above it).
		var lo := t.river_z
		var hi := t.river_z
		var x := -t.half()
		while x <= t.half():
			lo = minf(lo, t.river_center(x))
			hi = maxf(hi, t.river_center(x))
			x += 2.0
		pm.size = Vector2(t.size, hi - lo + (t.river_hw + BattleTerrain.BANK) * 2.0)
		water.mesh = pm
		var wm := _mat("water", Color(0.16, 0.32, 0.42), false, 0.8)
		wm.roughness = 0.1
		water.material_override = wm
		water.position = Vector3(0, BattleTerrain.WATER_LEVEL, (lo + hi) * 0.5)
		_world.add_child(water)


func _build_contours() -> void:
	## Smooth contour lines every metre of height (marching squares), so the relief reads at a glance.
	var t := sim.terrain
	var step := 0.5
	var n := int(t.size / step) + 1
	var h0 := -t.half()
	var hs := PackedFloat32Array()
	hs.resize(n * n)
	for iz in n:
		for ix in n:
			hs[iz * n + ix] = t.ground_height(Vector2(h0 + ix * step, h0 + iz * step))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var col := Color(0.12, 0.18, 0.08, 0.32)
	var any := false
	for iz in n - 1:
		for ix in n - 1:
			var v := [hs[iz * n + ix], hs[iz * n + ix + 1], hs[(iz + 1) * n + ix + 1], hs[(iz + 1) * n + ix]]
			var lo: float = minf(minf(v[0], v[1]), minf(v[2], v[3]))
			var hi: float = maxf(maxf(v[0], v[1]), maxf(v[2], v[3]))
			var level := floorf(hi)
			if level < 1.0 or level <= lo:
				continue
			# Cliffs get no lines (they would be a solid smear); every 2 m where the ground is steep.
			if hi - lo > 0.55 or (hi - lo > 0.3 and int(level) % 2 == 1):
				continue
			var corners := [Vector2(ix, iz), Vector2(ix + 1, iz), Vector2(ix + 1, iz + 1), Vector2(ix, iz + 1)]
			var cut: Array[Vector2] = []
			for e in 4:
				var ha: float = v[e]
				var hb: float = v[(e + 1) % 4]
				if (ha < level) != (hb < level):
					var f := (level - ha) / (hb - ha)
					cut.append((corners[e] as Vector2).lerp(corners[(e + 1) % 4], f) * step + Vector2(h0, h0))
			for k in range(0, cut.size() - 1, 2):
				_contour_strip(st, cut[k], cut[k + 1], level, col)
				any = true
	if not any:
		return
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mi := MeshInstance3D.new()
	mi.name = "Contours"
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_world.add_child(mi)


func _contour_strip(st: SurfaceTool, a: Vector2, b: Vector2, h: float, col: Color) -> void:
	var d := b - a
	if d.length() < 0.001:
		return
	var nrm := Vector2(-d.y, d.x).normalized() * 0.06
	var y := h + 0.06
	for p: Vector2 in [a - nrm, a + nrm, b + nrm, a - nrm, b + nrm, b - nrm]:
		st.set_color(col)
		st.add_vertex(Vector3(p.x, y, p.y))


func _build_trees() -> void:
	## Forests of pines and round leafy trees, a few lone trees, and rocks on steep ground.
	var t := sim.terrain
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var pines: Array[Vector3] = []
	var leafy: Array[Vector3] = []
	for f in t.forests:
		var r: float = f["r"]
		var x := -r
		while x <= r:
			var z := -r
			while z <= r:
				var p := Vector2(float(f["x"]) + x + rng.randf_range(-0.9, 0.9), float(f["z"]) + z + rng.randf_range(-0.9, 0.9))
				if p.distance_to(Vector2(f["x"], f["z"])) < r - 0.5 and t.walkable(p):
					(leafy if rng.randf() < 0.3 else pines).append(Vector3(p.x, t.height(p), p.y))
				z += 2.4
			x += 2.4
	var rocks: Array[Vector3] = []
	var h := t.half()
	var x := -h + 1.0
	while x < h - 1.0:
		var z := -h + 1.0
		while z < h - 1.0:
			var p := Vector2(x + rng.randf_range(-1.2, 1.2), z + rng.randf_range(-1.2, 1.2))
			var sl := t.slope(p)
			if not t.in_river(p) and not t.is_blocked(p):
				if sl > 0.8 and rng.randf() < 0.3:
					rocks.append(Vector3(p.x, t.height(p) - 0.2, p.y))
				elif sl < 0.4 and not t.in_forest(p) and rng.randf() < 0.012:
					(leafy if rng.randf() < 0.6 else pines).append(Vector3(p.x, t.height(p), p.y))
				elif rng.randf() < 0.003:
					rocks.append(Vector3(p.x, t.height(p) - 0.15, p.y))
			z += 3.0
		x += 3.0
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
	var ball := SphereMesh.new()
	ball.radius = 1.4
	ball.height = 2.4
	ball.radial_segments = 7
	ball.rings = 4
	var stone := SphereMesh.new()
	stone.radius = 0.7
	stone.height = 1.0
	stone.radial_segments = 5
	stone.rings = 3
	_multimesh(trunk, Color(0.35, 0.25, 0.15), pines + leafy, 0.8, false)
	_multimesh(crown, Color(0.16, 0.32, 0.16), pines, 3.0, false)
	_multimesh(ball, Color(0.28, 0.42, 0.18), leafy, 2.6, false)
	_multimesh(stone, Color(0.42, 0.4, 0.37), rocks, 0.2, true)


func _build_features() -> void:
	## Bridges (plank deck on posts with rails), rock outcrops, stone walls, palisades and huts.
	var t := sim.terrain
	var wood := _mat("wood", Color(0.45, 0.32, 0.2))
	var dark_wood := _mat("wood_dark", Color(0.32, 0.22, 0.14))
	for f: Dictionary in t.fords:
		if not f.get("bridge", false):
			continue
		var bx := float(f["x"])
		var hw := float(f["half_width"]) + 0.3
		var reach := t.river_hw + BattleTerrain.BANK + 0.5
		var rz := t.river_center(bx)
		var plank := BoxMesh.new()
		plank.size = Vector3(hw * 2.0, 0.14, 0.5)
		var z := rz - reach
		while z <= rz + reach:
			var y := t.height(Vector2(bx, z))
			if y > t.ground_height(Vector2(bx, z)) + 0.05:
				var mi := MeshInstance3D.new()
				mi.mesh = plank
				mi.material_override = wood if int(z * 2.0) % 3 != 0 else dark_wood
				mi.position = Vector3(bx, y - 0.07, z)
				_world.add_child(mi)
			z += 0.52
		var post := CylinderMesh.new()
		post.top_radius = 0.13
		post.bottom_radius = 0.15
		post.height = 3.0
		post.radial_segments = 6
		var rail := BoxMesh.new()
		var zz := rz - t.river_hw - 0.5
		while zz <= rz + t.river_hw + 0.6:
			for side in [-1.0, 1.0]:
				var top := t.height(Vector2(bx, zz))
				var pm := MeshInstance3D.new()
				pm.mesh = post
				pm.material_override = dark_wood
				pm.position = Vector3(bx + side * hw, top - 0.6, zz)
				_world.add_child(pm)
			zz += 2.2
		for side in [-1.0, 1.0]:
			var za := rz - t.river_hw - 0.5
			var zb := rz + t.river_hw + 0.5
			var steps := 6
			for k in steps:
				var z0 := lerpf(za, zb, float(k) / steps)
				var z1 := lerpf(za, zb, float(k + 1) / steps)
				var y0 := t.height(Vector2(bx, z0)) + 0.85
				var y1 := t.height(Vector2(bx, z1)) + 0.85
				var rm := MeshInstance3D.new()
				var rb := BoxMesh.new()
				rb.size = Vector3(0.12, 0.12, Vector2(z1 - z0, y1 - y0).length() + 0.05)
				rm.mesh = rb
				rm.material_override = wood
				rm.position = Vector3(bx + side * hw, (y0 + y1) * 0.5, (z0 + z1) * 0.5)
				rm.rotation.x = -atan2(y1 - y0, z1 - z0)
				_world.add_child(rm)
	var stone_mat := _mat("outcrop", Color(0.42, 0.4, 0.37))
	var stone_dark := _mat("outcrop_dark", Color(0.33, 0.31, 0.29))
	for r: Dictionary in t.rocks:
		var c := Vector2(r["x"], r["z"])
		var rad := float(r.get("r", 2.0))
		if String(r.get("type", "rock")) == "tower":
			_build_tower(c, rad)
			continue
		var rng := RandomNumberGenerator.new()
		rng.seed = int(c.x * 13.0 + c.y * 7.0)
		var pieces := 3 + int(rad)
		for k in pieces:
			var sm := SphereMesh.new()
			var pr := rad * (0.75 if k == 0 else rng.randf_range(0.35, 0.6))
			sm.radius = pr
			sm.height = pr * rng.randf_range(1.2, 1.9)
			sm.radial_segments = 6
			sm.rings = 3
			var off := Vector2.ZERO if k == 0 else Vector2.from_angle(rng.randf() * TAU) * rad * rng.randf_range(0.35, 0.7)
			var mi := MeshInstance3D.new()
			mi.mesh = sm
			mi.material_override = stone_mat if k % 2 == 0 else stone_dark
			var at := c + off
			mi.position = Vector3(at.x, t.ground_height(at) + pr * 0.25, at.y)
			mi.rotation = Vector3(rng.randf_range(-0.3, 0.3), rng.randf() * TAU, rng.randf_range(-0.3, 0.3))
			_world.add_child(mi)
	var wall_mat := _mat("drystone", Color(0.46, 0.43, 0.38))
	for w: Dictionary in t.walls:
		var pts: Array = w["points"]
		var palisade := String(w.get("type", "wall")) == "palisade"
		var kind := String(w.get("type", "wall"))
		var th := float(w.get("thick", 0.9))
		if kind in ["stone_wall", "gate"]:
			_build_fort_wall(pts, th, kind == "gate")
			continue
		for i in pts.size() - 1:
			var a := Vector2(pts[i][0], pts[i][1])
			var b := Vector2(pts[i + 1][0], pts[i + 1][1])
			var len := a.distance_to(b)
			var pieces := maxi(1, ceili(len / (0.4 if palisade else 2.0)))
			for k in pieces:
				var m := a.lerp(b, (k + 0.5) / pieces)
				var mi := MeshInstance3D.new()
				if palisade:
					var cy := CylinderMesh.new()
					cy.top_radius = 0.05
					cy.bottom_radius = 0.17
					cy.height = 2.4 + fposmod(m.x * 3.1 + m.y, 0.5)
					cy.radial_segments = 5
					mi.mesh = cy
					mi.material_override = wood if k % 2 == 0 else dark_wood
					mi.position = Vector3(m.x, t.ground_height(m) + cy.height * 0.5 - 0.2, m.y)
				else:
					var bm := BoxMesh.new()
					bm.size = Vector3(th, 1.1, len / pieces + 0.05)
					mi.mesh = bm
					mi.material_override = wall_mat
					mi.position = Vector3(m.x, t.ground_height(m) + 0.4, m.y)
					mi.rotation.y = atan2(b.x - a.x, b.y - a.y)
				_world.add_child(mi)
	var daub := _mat("daub", Color(0.62, 0.55, 0.42))
	var thatch := _mat("thatch", Color(0.58, 0.46, 0.26))
	for hut: Dictionary in t.huts:
		var c := Vector2(hut["x"], hut["z"])
		var w := float(hut.get("w", 4))
		var d := float(hut.get("d", 3))
		var node := Node3D.new()
		node.position = Vector3(c.x, t.ground_height(c), c.y)
		node.rotation.y = -deg_to_rad(float(hut.get("angle", 0)))
		_world.add_child(node)
		var body := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(w, 2.2, d)
		body.mesh = bm
		body.material_override = _mat("fort_stone", Color(0.52, 0.49, 0.44)) if hut.get("stone", false) else daub
		body.position.y = 0.9
		node.add_child(body)
		var roof := MeshInstance3D.new()
		var pm := PrismMesh.new()
		pm.size = Vector3(w + 0.7, 1.7, d + 0.7)
		roof.mesh = pm
		roof.material_override = thatch
		roof.position.y = 2.0 + 0.85
		node.add_child(roof)


func _build_fort_wall(pts: Array, th: float, gate: bool) -> void:
	## A fort's curtain wall (4.5 m of dressed stone with merlons) or its shut gate (two oak leaves
	## under a stone lintel). Siege map, 0.1.23.
	var t := sim.terrain
	var stone := _mat("fort_stone", Color(0.52, 0.49, 0.44))
	var stone_dark := _mat("fort_stone_dark", Color(0.42, 0.39, 0.35))
	var oak := _mat("gate_oak", Color(0.36, 0.24, 0.14))
	for i in pts.size() - 1:
		var a := Vector2(pts[i][0], pts[i][1])
		var b := Vector2(pts[i + 1][0], pts[i + 1][1])
		var len := a.distance_to(b)
		var m := (a + b) * 0.5
		var base := minf(t.ground_height(a), t.ground_height(b)) - 0.3
		var rot := atan2(b.x - a.x, b.y - a.y)
		var h := 4.5
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(th, h if not gate else 3.6, len + (0.1 if not gate else 0.0))
		mi.mesh = bm
		mi.material_override = oak if gate else stone
		mi.position = Vector3(m.x, base + bm.size.y * 0.5, m.y)
		mi.rotation.y = rot
		_world.add_child(mi)
		if gate:
			var lintel := MeshInstance3D.new()
			var lm := BoxMesh.new()
			lm.size = Vector3(th + 0.6, 1.0, len + 1.0)
			lintel.mesh = lm
			lintel.material_override = stone_dark
			lintel.position = Vector3(m.x, base + 3.6 + 0.5, m.y)
			lintel.rotation.y = rot
			_world.add_child(lintel)
			continue
		var merlons := maxi(1, int(len / 1.6))
		for k in merlons:
			var q := a.lerp(b, (k + 0.5) / merlons)
			var me := MeshInstance3D.new()
			var mb := BoxMesh.new()
			mb.size = Vector3(th * 0.9, 0.7, 0.8)
			me.mesh = mb
			me.material_override = stone_dark
			me.position = Vector3(q.x, base + h + 0.35, q.y)
			me.rotation.y = rot
			_world.add_child(me)


func _build_tower(c: Vector2, rad: float) -> void:
	## A round stone tower with a ring of merlons (Siege map, 0.1.23).
	var t := sim.terrain
	var base := t.ground_height(c) - 0.3
	var body := MeshInstance3D.new()
	var cy := CylinderMesh.new()
	cy.top_radius = rad * 0.92
	cy.bottom_radius = rad
	cy.height = 7.0
	cy.radial_segments = 10
	body.mesh = cy
	body.material_override = _mat("fort_stone", Color(0.52, 0.49, 0.44))
	body.position = Vector3(c.x, base + 3.5, c.y)
	_world.add_child(body)
	for k in 10:
		var a := k * TAU / 10.0
		var q := c + Vector2.from_angle(a) * rad * 0.85
		var me := MeshInstance3D.new()
		var mb := BoxMesh.new()
		mb.size = Vector3(0.9, 0.8, 0.9)
		me.mesh = mb
		me.material_override = _mat("fort_stone_dark", Color(0.42, 0.39, 0.35))
		me.position = Vector3(q.x, base + 7.4, q.y)
		me.rotation.y = -a
		_world.add_child(me)


func _multimesh(mesh: Mesh, color: Color, spots: Array[Vector3], lift: float, rough: bool) -> void:
	if spots.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = spots.size()
	for i in spots.size():
		var v := spots[i]
		var s := 0.85 + fposmod(v.x * 3.7 + v.z, 0.4)
		var basis := Basis().scaled(Vector3(s, s, s))
		if rough:
			basis = Basis(Vector3.UP, fposmod(v.x * 1.7 + v.z * 0.3, TAU)).scaled(
				Vector3(0.7 + fposmod(v.z * 2.1, 1.4), 0.5 + fposmod(v.x * 1.3, 0.9), 0.7 + fposmod(v.x * 0.7 + v.z, 1.2)))
		mm.set_instance_transform(i, Transform3D(basis, v + Vector3(0, lift * s, 0)))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = _mat("mm%s" % str(color), color)
	_world.add_child(mmi)


func _build_group(g: BattleGroup) -> void:
	var team_col: Color = TEAM_COLORS[g.team]
	for s in g.soldiers:
		if _soldier_views.has(s):
			continue
		var root := Node3D.new()
		var m: Dictionary = TroopModels.build(g.unit, team_col)
		var pivot: Node3D = m["pivot"]
		root.add_child(pivot)
		var w: Node3D = m["weapon"]
		var shield: Variant = m["shield"]
		var sel := MeshInstance3D.new()
		sel.mesh = _sel_mesh()
		sel.material_override = _mat("ring", Color(1.0, 0.9, 0.3), true)
		sel.position.y = 0.08
		sel.visible = false
		root.add_child(sel)
		_world.add_child(root)
		root.position = _pos3(s.pos)
		root.rotation.y = atan2(-s.facing.x, -s.facing.y)
		_soldier_views[s] = {"root": root, "pivot": pivot, "body": m["body"], "parts": m["parts"], "weapon": w,
			"rest_z": w.position.z, "sel": sel, "shield": shield, "shield_rest": m["shield_rest"],
			"shield_wall": m["shield_wall"], "flash": 0.0, "fall": -1.0, "phase": randf() * TAU, "body_mat": m["body_mat"]}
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
	pole.material_override = _mat("wood", Color(0.45, 0.32, 0.2))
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
		# Drawn between his last two sim positions: smooth at any game speed (zé, 2026-12-09:
		# men stuttered in slow motion when the view chased the sim in jumps).
		var from := s.pos if s.prev_pos == Vector2.INF or s.prev_pos.distance_squared_to(s.pos) > 4.0 else s.prev_pos
		var alpha := clampf(_acc / sim.tick, 0.0, 1.0)
		var at := from.lerp(s.pos, alpha)
		root.position = _pos3(at)
		root.rotation.y = lerp_angle(root.rotation.y, atan2(-s.facing.x, -s.facing.y), clampf(delta * 10.0, 0.0, 1.0))
		# Walk bob while moving, eased in and out so it does not flicker.
		var spd := from.distance_to(s.pos) / sim.tick
		v["walk"] = move_toward(float(v.get("walk", 0.0)), 1.0 if spd > 0.25 else 0.0, delta * 4.0)
		var bob := absf(sin(_anim_time * 11.0 + float(v["phase"]))) * 0.09 * float(v["walk"])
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
		dest.visible = g.on_field() and (g.team == BattleSim.PLAYER or control == "both") and not g.waypoints.is_empty() and g.order in ["move", "retreat"]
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
	## Where each group is going, as a trail of small see-through arrows that flow along the path:
	## blue when moving, red when attacking. Also the deploy line and the guide while drawing.
	if _lines == null or not is_instance_valid(_lines):
		_lines = MeshInstance3D.new()
		_lines.mesh = ImmediateMesh.new()
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.vertex_color_use_as_albedo = true
		m.no_depth_test = true
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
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
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var flow := fmod(Time.get_ticks_msec() / 1000.0 * 1.2, ARROW_STEP)
	for g in sim.groups:
		if not g.on_field() or g.state == "routing":
			continue
		var pts: Array[Vector2] = [g.centroid()]
		var attacking := false
		if g.order == "attack" and g.target_group != null and g.target_group.on_field():
			pts.append(g.target_group.centroid())
			attacking = true
		elif g.order == "advance":
			pts.append(pts[0] + g.advance_dir * 9.0)
		elif g.order in ["move", "retreat", "flank"]:
			pts.append_array(g.waypoints)
			attacking = g.order == "flank"
		elif g.order == "encircle" and g.target_group != null and g.target_group.on_field():
			pts.append(g.target_group.centroid())
			attacking = true
		if pts.size() < 2:
			continue
		var mine := g.team == BattleSim.PLAYER or control == "both"
		var col := ARROW_ATTACK if attacking else ARROW_MOVE
		col.a *= 0.78 + 0.22 * sin(Time.get_ticks_msec() / 1000.0 * 4.0)
		if not mine:
			col.a *= 0.45
		_arrow_trail(im, pts, col, flow, 2.6 if attacking else 0.0)
	_draw_targets(im)
	if sim.phase == "deploy":
		var h := sim.terrain.half()
		var x := -h
		while x < h:
			_ground_strip(im, Vector2(x, sim.deploy_line), Vector2(minf(x + 2.0, h), sim.deploy_line), 0.18, Color(0.4, 0.65, 1.0, 0.8))
			var ez := sim.enemy_deploy_line()
			_ground_strip(im, Vector2(x, ez), Vector2(minf(x + 2.0, h), ez), 0.18, Color(1.0, 0.4, 0.3, 0.7))
			x += 3.5
	_draw_ball.visible = _draw_from != null
	if _draw_from != null:
		_draw_ball.position = _pos3(_draw_from, 0.4)
		if _mouse_ground != null:
			_ground_strip(im, _draw_from, _mouse_ground, 0.12, Color(1, 0.9, 0.3, 0.95))
			for p in _draw_preview():
				_ground_strip(im, p + Vector2(-0.3, -0.3), p + Vector2(0.3, 0.3), 0.1, Color(1, 0.9, 0.3, 0.9))
				_ground_strip(im, p + Vector2(-0.3, 0.3), p + Vector2(0.3, -0.3), 0.1, Color(1, 0.9, 0.3, 0.9))
	# An ImmediateMesh surface needs at least one triangle.
	im.surface_set_color(Color(0, 0, 0, 0))
	for i in 3:
		im.surface_add_vertex(Vector3.ZERO)
	im.surface_end()


func _draw_rings() -> void:
	## A ring under where each selected group is headed: blue for a move, red on the enemy it
	## attacks, the spiked red ring on a flank target. It breathes slowly.
	var marks: Array = []
	for g in selected_groups():
		if not g.on_field() or not (g.team == BattleSim.PLAYER or control == "both"):
			continue
		if g.order == "attack" and g.target_group != null and g.target_group.on_field():
			marks.append([g.target_group.centroid(), "ring_attack", 3.2])
		elif g.order in ["flank", "encircle"] and g.target_group != null and g.target_group.on_field():
			marks.append([g.target_group.centroid(), "ring_flank", 3.2])
		elif g.order in ["move", "retreat"] and not g.waypoints.is_empty():
			marks.append([g.waypoints[g.waypoints.size() - 1], "ring_move", 2.4])
	while _rings.size() < marks.size():
		var sp := Sprite3D.new()
		sp.rotation_degrees = Vector3(-90, 0, 0)
		sp.no_depth_test = true
		sp.shaded = false
		sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
		sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sp.render_priority = 1
		_world.add_child(sp)
		_rings.append(sp)
	var pulse := 1.0 + 0.06 * sin(Time.get_ticks_msec() / 1000.0 * 3.0)
	for i in _rings.size():
		var sp := _rings[i]
		sp.visible = i < marks.size()
		if not sp.visible:
			continue
		var m: Array = marks[i]
		var p: Vector2 = m[0]
		sp.texture = HudArt.tex("hud2/" + String(m[1]))
		sp.pixel_size = float(m[2]) * pulse / float(sp.texture.get_width())
		sp.modulate = Color(1, 1, 1, 0.8)
		sp.position = _pos3(p, 0.15)


func _update_cursor() -> void:
	## One painted cursor, the plain arrow from kit 2, that never changes (zé, 0.1.23: the switching
	## cursors and the blue ring were distracting).
	if _cursor == "arrow":
		return
	_cursor = "arrow"
	var t := HudArt.tex("hud2/cursors/arrow")
	if t != null and DisplayServer.get_name() != "headless":
		Input.set_custom_mouse_cursor(t, Input.CURSOR_ARROW, CURSOR_HOT["arrow"])
		Input.set_custom_mouse_cursor(t, Input.CURSOR_POINTING_HAND, CURSOR_HOT["arrow"])


const ARROW_STEP := 1.6
## Order arrows on the ground (0.1.26, zé): a little wider, more saturated, still see-through, and
## they pulse gently.
const ARROW_MOVE := Color(0.12, 0.45, 1.0, 0.62)
const ARROW_ATTACK := Color(1.0, 0.12, 0.06, 0.68)
const ARROW_WIDTH := 0.72


func _draw_targets(im: ImmediateMesh) -> void:
	## Aiming an ability (0.1.26, zé): the enemy groups it can reach are ringed in gold, the others
	## faintly; a dashed circle shows its reach round the group, and Volley shows where it lands
	## under the cursor.
	if _armed_key == "" or selected_soldiers.is_empty():
		return
	var mine := selected_groups()
	var reach := 0.0
	var volley := false
	for g in mine:
		var a := _ability_for_key(g, _armed_key) if _armed_key != "FLANK" else {}
		if a.is_empty() and _armed_key != "FLANK":
			continue
		var r := float(a.get("range", g.unit.get("range", 20))) if not a.is_empty() else 1000.0
		reach = maxf(reach, r)
		if String(a.get("id", "")) == "volley":
			volley = true
		if not a.is_empty():
			_ground_circle(im, g.centroid(), r, 0.16, Color(1.0, 0.85, 0.25, 0.55), true)
	var team := selected_soldiers[0].team
	var pulse := 0.75 + 0.25 * sin(Time.get_ticks_msec() / 1000.0 * 5.0)
	for e in sim.groups:
		if e.team == team or not e.on_field():
			continue
		var c := e.centroid()
		var in_reach := false
		for g in mine:
			if g.centroid().distance_to(c) <= reach:
				in_reach = true
		var rad := maxf(2.5, _group_radius(e) + 1.0)
		if in_reach:
			_ground_circle(im, c, rad, 0.3, Color(1.0, 0.82, 0.15, 0.8 * pulse))
		else:
			_ground_circle(im, c, rad, 0.14, Color(0.6, 0.6, 0.6, 0.35))
	if volley and _mouse_ground != null:
		var target := _group_at(_mouse_ground)
		var at: Vector2 = target.centroid() if target != null and target.team != team else _mouse_ground
		_ground_circle(im, at, 4.0, 0.22, Color(1.0, 0.45, 0.1, 0.85))


func _group_radius(g: BattleGroup) -> float:
	var c := g.centroid()
	var r := 0.0
	for s in g.soldiers:
		if s.on_field():
			r = maxf(r, s.pos.distance_to(c))
	return r


func _ground_circle(im: ImmediateMesh, c: Vector2, r: float, width: float, col: Color, dashed := false) -> void:
	var n := clampi(int(r * 2.0), 24, 96)
	for i in n:
		if dashed and i % 2 == 1:
			continue
		var a := Vector2.from_angle(TAU * i / n) * r + c
		var b := Vector2.from_angle(TAU * (i + 1) / n) * r + c
		_ground_strip(im, a, b, width, col)


func _arrow_trail(im: ImmediateMesh, pts: Array[Vector2], col: Color, flow: float, stop_short: float) -> void:
	## Chevrons every ARROW_STEP metres along the path, sliding forward with time.
	var total := 0.0
	for i in pts.size() - 1:
		total += pts[i].distance_to(pts[i + 1])
	var d := 1.2 + flow
	var seg := 0
	var seg_start := 0.0
	while d < total - stop_short and seg < pts.size() - 1:
		var seg_len := pts[seg].distance_to(pts[seg + 1])
		if d > seg_start + seg_len:
			seg_start += seg_len
			seg += 1
			continue
		var dir := (pts[seg + 1] - pts[seg]) / maxf(seg_len, 0.001)
		var p := pts[seg] + dir * (d - seg_start)
		# Fade in at the start and out at the end of the trail.
		var c := col
		c.a *= clampf((d - 1.2) / 2.0, 0.0, 1.0) * clampf((total - stop_short - d) / 2.0, 0.0, 1.0)
		_chevron(im, p, dir, c)
		d += ARROW_STEP


func _chevron(im: ImmediateMesh, p: Vector2, dir: Vector2, col: Color) -> void:
	var n := Vector2(-dir.y, dir.x)
	var tip := p + dir * 0.55
	var notch := p - dir * 0.05
	var lw := p - dir * 0.42 + n * ARROW_WIDTH
	var rw := p - dir * 0.42 - n * ARROW_WIDTH
	for tri in [[tip, lw, notch], [tip, notch, rw]]:
		for v: Vector2 in tri:
			im.surface_set_color(col)
			im.surface_add_vertex(_pos3(v, 0.3))


func _ground_strip(im: ImmediateMesh, a: Vector2, b: Vector2, width: float, col: Color) -> void:
	## A thin flat band that follows the ground, in steps of about a metre.
	var dir := (b - a).normalized()
	if dir == Vector2.ZERO:
		return
	var n := Vector2(-dir.y, dir.x) * width * 0.5
	var steps := maxi(1, int(a.distance_to(b)))
	for i in steps:
		var p := a.lerp(b, float(i) / steps)
		var q := a.lerp(b, float(i + 1) / steps)
		for v: Vector2 in [p - n, p + n, q + n, p - n, q + n, q - n]:
			im.surface_set_color(col)
			im.surface_add_vertex(_pos3(v, 0.25))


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
	# Missiles easy to follow (0.1.26, zé, Bad North): bigger, light and unshaded, with a pale streak behind.
	if e["unit"] == "slinger":
		var sm := SphereMesh.new()
		sm.radius = 0.13
		sm.height = 0.26
		sm.radial_segments = 6
		sm.rings = 3
		mi.mesh = sm
		mi.material_override = _mat("stone2", Color(0.85, 0.82, 0.74), true)
	else:
		var bm := BoxMesh.new()
		bm.size = Vector3(0.06, 0.06, 1.0)
		mi.mesh = bm
		mi.material_override = _mat("arrow2", Color(0.95, 0.82, 0.55), true)
		var fl := MeshInstance3D.new()
		var fm := BoxMesh.new()
		fm.size = Vector3(0.2, 0.02, 0.22)
		fl.mesh = fm
		fl.material_override = _mat("fletch", Color(1, 1, 1), true)
		fl.position = Vector3(0, 0, 0.42)
		mi.add_child(fl)
	var trail := MeshInstance3D.new()
	var tm := BoxMesh.new()
	tm.size = Vector3(0.05, 0.05, 1.8)
	trail.mesh = tm
	trail.material_override = _mat("trail", Color(1, 1, 0.92), true, 0.35)
	trail.position = Vector3(0, 0, 1.4)
	trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.add_child(trail)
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
