class_name BattleScene
extends Node3D
## M1 combat prototype scene: draws a BattleSim (blockout art) and turns input into orders.
## Bad North style control: click a group (banner or soldier) or drag a box round several,
## then click the ground to move there or an enemy to attack it.

const RANKS := ["recruit", "veteran", "elite"]
const SPEEDS := {"pause": 0.0, "slow": 0.3, "normal": 1.0}
const GROUP_SPACING := 10.0
const DRAG_PIXELS := 10.0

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
var _press_ground: Variant = null
var _press_screen := Vector2.ZERO
var mouse_ground: Variant = null
## "" or "line"/"column" while the player draws a formation with two clicks.
var draw_mode := ""
var draw_from: Variant = null
## Ability key ("F", "G") waiting for a click on an enemy, or "".
var armed_key := ""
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
var _scenery: BattleScenery
var _views: BattleViews
var _overlay: BattleOverlay
## Making a battle ready in the background, while the loading screen shows.
var _thread: Thread
var _load_step := 0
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
	_hud.restart_pressed.connect(func() -> void: load_battle(_armies, _map_file, _options))
	_hud.armies_chosen.connect(load_battle)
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
	_hud.show_setup()


func _exit_tree() -> void:
	if _thread != null:
		_thread.wait_to_finish()


func _music() -> MusicPlayer:
	return get_node_or_null("/root/Music") as MusicPlayer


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
	## A new battle on the chosen map, starting with deployment, made at once (tests and tools; the
	## game goes through load_battle, which shows the loading screen).
	var setup := _new_battle(armies, map_file, options)
	var battle := BattleSim.create(data, setup)
	_raise(setup, battle, BattleScenery.prepare(battle.terrain))


func load_battle(armies: Array = [], map_file := "", options: Dictionary = {}) -> void:
	## The same, worked out in the background behind the loading screen (zé, 0.1.28).
	if _thread != null:
		return
	var screen := LoadingScreen.new()
	add_child(screen)
	var setup := _new_battle(armies, map_file, options)
	screen.open(String(setup.get("name", _map_name())))
	screen.progress(0.05, "Reading the map…")
	await get_tree().process_frame
	await get_tree().process_frame
	_load_step = 0
	_thread = Thread.new()
	_thread.start(func() -> Array:
		var battle := BattleSim.create(data, setup)
		_load_step = 1
		return [battle, BattleScenery.prepare(battle.terrain)])
	while _thread.is_alive():
		if _load_step == 0:
			screen.progress(0.55, "Raising hills and carving rivers…")
		else:
			screen.progress(0.85, "Planting the woods…")
		await get_tree().process_frame
	var made: Array = _thread.wait_to_finish()
	_thread = null
	screen.progress(1.0, "The armies take the field…")
	await get_tree().process_frame
	_raise(setup, made[0], made[1])
	# One frame drawn behind the screen first, so the battle appears whole.
	await get_tree().process_frame
	await get_tree().process_frame
	screen.queue_free()


func _map_name() -> String:
	for m: Dictionary in GameData.read_json(GameData.DATA_DIR + "/common/battle_maps.json").get("maps", []):
		if String(m["file"]) == _map_file:
			return String(m["name"])
	return "Battle"


func _new_battle(armies: Array, map_file: String, options: Dictionary) -> Dictionary:
	## Clears the last battle and works out the setup of the next one (map, armies, who attacks).
	_armies = armies
	_options = options
	if map_file != "":
		_map_file = map_file
	sim = null
	if _world != null:
		_world.free()
		_world = null
	selected_soldiers.clear()
	_cancel_draw()
	speed_mode = "normal"
	_acc = 0.0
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
	return setup


func _raise(setup: Dictionary, battle: BattleSim, ground: Dictionary) -> void:
	## Puts a battle that is ready on the screen.
	sim = battle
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
	_scenery = BattleScenery.new()
	_scenery.name = "Scenery"
	_world.add_child(_scenery)
	_scenery.build(sim.terrain, ground)
	_views = BattleViews.new()
	_world.add_child(_views)
	_views.setup(sim, _scenery)
	_overlay = BattleOverlay.new()
	_world.add_child(_overlay)
	_overlay.setup(self, _scenery)
	_camera.height_at = sim.terrain.height
	_camera.bounds = sim.terrain.half()
	# Big maps (War, Siege: 240 m) need a longer zoom out (0.1.24).
	_camera.max_distance = maxf(90.0, sim.terrain.half() * 1.1)
	_look_at_armies()
	if _music() != null:
		_music().deploy()
	_hud.setup(sim)


func _look_at_armies() -> void:
	## The opening view (zé's shot, 0.1.27): low, behind his army and looking over it at the enemy.
	var mine: Array[Vector2] = []
	var theirs := Vector2.ZERO
	var foes := 0
	for g in sim.groups:
		for s in g.soldiers:
			if g.team == BattleSim.PLAYER:
				mine.append(s.pos)
			else:
				theirs += s.pos
				foes += 1
	var centre := Vector2(0, sim.terrain.half() * 0.4)
	if not mine.is_empty():
		centre = Vector2.ZERO
		for p in mine:
			centre += p / mine.size()
	_camera.frame(centre, theirs / foes if foes > 0 else Vector2.ZERO, mine)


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
		if _music() != null:
			_music().battle_start()


func _process(delta: float) -> void:
	if sim == null:
		return
	var before := sim.result
	# The battle waits while the battle menu is open (zé 0.1.25: Esc opens it mid-battle).
	var rate := float(SPEEDS[speed_mode])
	if (_aiming or armed_key != "" or draw_mode != "") and sim.phase == "battle" and speed_mode == "normal":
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
	if selected_soldiers.is_empty() and armed_key == "" and draw_mode == "":
		_aiming = false
	var chosen := {}
	for s in selected_soldiers:
		chosen[s] = true
	_views.refresh(delta, sim_dt, clampf(_acc / sim.tick, 0.0, 1.0), chosen, selected_groups(), control == "both")
	_overlay.refresh()
	if before == "" and sim.result != "" and _music() != null:
		_music().finish("defeat" if sim.result == "defeat" else "victory")
	_update_cursor()
	_hud.refresh(sim, selected_groups(), speed_mode, _camera.camera, draw_mode, draw_from != null, armed_key)


# --- Input --------------------------------------------------------------------
# Selection is a set of soldiers. Clicking a soldier or banner picks its whole group; a box picks
# exactly the soldiers inside it. When an order is given, soldiers taken from several groups
# become a new group per unit type (sim.regroup), so morale and flanks stay per group.

func _unhandled_input(event: InputEvent) -> void:
	if sim == null:
		# Nothing on the field yet: Esc leaves the battle list.
		if event.is_action_pressed("ui_cancel") and _thread == null:
			_hud.leave()
		return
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
			KEY_J:
				_on_order("join")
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
				elif draw_mode != "" or armed_key != "":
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
		mouse_ground = _camera.ground_point(mm.position, sim.terrain.height)
		if _press_ground != null and draw_mode == "" and mm.position.distance_to(_press_screen) > DRAG_PIXELS:
			_hud.set_box(Rect2(_press_screen, mm.position - _press_screen).abs())
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
			if draw_mode != "" or armed_key != "":
				_cancel_draw()
			else:
				selected_soldiers.clear()
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			if draw_mode != "":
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
	var g := group_at(from)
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
					var world := _views.pos3(s.pos, 0.8)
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


func group_at(p: Variant) -> BattleGroup:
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
		armed_key = ""
	elif foe:
		_aiming = false
		if armed_key == "FLANK":
			for mine in _commit_selection():
				sim.order_encircle(mine, g)
			armed_key = ""
			return
		if armed_key != "":
			_use_targeted(armed_key, g)
			armed_key = ""
			return
		for mine in _commit_selection():
			sim.order_attack(mine, g)


func ability_for_key(g: BattleGroup, key: String) -> Dictionary:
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
		var a := ability_for_key(g, key)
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
		armed_key = key
		draw_mode = ""
		draw_from = null
	if not reasons.is_empty():
		_hud.flash(reasons[0])


func _use_targeted(key: String, target: BattleGroup) -> void:
	_aiming = false
	var reasons: Array[String] = []
	for g in _commit_selection():
		var a := ability_for_key(g, key)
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
			draw_mode = o
			draw_from = null
		"advance":
			_toggle_advance(_commit_selection())
		"flank":
			if sim.phase == "deploy":
				_hud.flash("Start the battle first")
				return
			armed_key = "FLANK"
			draw_mode = ""
			draw_from = null
		"split":
			for g in _commit_selection():
				sim.split_group(g)
		"join":
			_join()


func _join() -> void:
	## J (zé, 0.1.28): the groups picked become one group (one per kind of troop), still picked.
	var gs := _commit_selection()
	if gs.size() < 2:
		_hud.flash("Pick two or more groups to join them")
		return
	var joined := sim.join_groups(gs)
	selected_soldiers.clear()
	for g in joined:
		for s in g.soldiers:
			if s.on_field():
				selected_soldiers.append(s)
	if joined.size() == gs.size():
		_hud.flash("Only groups of the same troop can join")


# --- Drawing a line or column: first click, guide line, second click ----------

func _draw_click(p: Variant) -> void:
	if p == null:
		return
	if draw_from == null:
		draw_from = p
		return
	var a: Vector2 = draw_from
	var b: Vector2 = p
	if a.distance_to(b) < 1.0:
		_give_move(a)
	else:
		sim.order_formation(_commit_selection(), a, b, draw_mode, foe_centre())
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
	draw_mode = ""
	draw_from = null
	armed_key = ""


func foe_centre() -> Vector2:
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
	env.ambient_light_energy = 0.75
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	# Filmic with its white left at 1 burned the grass to mint green (0.1.28).
	env.tonemap_white = 5.0
	env.tonemap_exposure = 1.15
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.rotation_degrees = Vector3(-50, -35, 0)
	sun.light_energy = 1.55
	sun.light_color = Color(1.0, 0.96, 0.88)
	sun.shadow_enabled = true
	add_child(sun)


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


func _on_event(e: Dictionary) -> void:
	if e["type"] == "split":
		var ng: BattleGroup = e["new"]
		_views.add_group(ng)
		_hud.add_group(ng)
		_hud.rebuild_group(e["group"])
		return
	if e["type"] == "regroup":
		var rg: BattleGroup = e["group"]
		_views.add_group(rg)
		_hud.add_group(rg)
		for old: BattleGroup in e["from"]:
			_hud.rebuild_group(old)
		return
	match String(e["type"]):
		"hit":
			_views.hit(e["soldier"])
		"shot":
			_views.shoot(e)
		"flanked":
			var g: BattleGroup = e["group"]
			if g.team == BattleSim.PLAYER or control == "both":
				_overlay.warn_flanked(g)
				_hud.flash("%s struck in the flank!" % g.display_name())
