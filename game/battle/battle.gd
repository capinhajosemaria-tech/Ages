class_name BattleScene
extends BattleCommands
## M1 combat prototype scene: draws a BattleSim (blockout art) and turns input into orders.
## Bad North style control: click a group (banner or soldier) or drag a box round several,
## then click the ground to move there or an enemy to attack it.


const VILLAGE_SCENE := "res://city/city.tscn"
## A battle the village asks for (CitySim.encounter()) or the story ("story": the lessons to teach in it),
## set before this scene opens; empty = the simulator.
static var encounter: Dictionary = {}
## What came of it, for the village to read: {"won", "survivors"}.
static var outcome: Dictionary = {}

## Only in the battle that opens the story.
var _teacher: BattleTeacher
var _story: FordStory
var _last_number := -1
var _last_number_at := 0


func _ready() -> void:
	GameData.use_user_stats = true
	data = GameData.load_all()
	_day = DayCycle.new()
	_day.night_help = 0.35
	add_child(_day)
	_hours_per_minute = float(DayCycle.rules()["battle"]["hours_per_minute"])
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
	_hud.group_sought.connect(_go_to_group)
	_hud.order_pressed.connect(_on_order)
	_hud.gate_toggled.connect(_work_gate)
	_hud.gate_attacked.connect(_attack_gate)
	_hud.speed_pressed.connect(_on_speed)
	_hud.restart_pressed.connect(_again)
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
	_hud.home_pressed.connect(_go_home)
	if encounter.is_empty():
		_hud.show_setup()
	else:
		raid = true
		_hud.set_encounter("story" if encounter.has("story") else "camp" if encounter.get("attacker", "") == "player" else "village")
		load_battle.call_deferred([], String(encounter["map_file"]), encounter)


func _go_to_group(g: BattleGroup) -> void:
	_camera.go_to(g.centroid())


func _go_home() -> void:
	## A battle that came from the village ends (or was given up): the outcome goes back with it.
	if encounter.is_empty():
		return
	if encounter.has("story"):
		# Given up counts as held: he skips it, and the tale goes on from the good end.
		encounter = {}
		StoryScene.tell(self, "landing", sim == null or sim.result != "defeat")
		return
	var men := 0
	for g: Dictionary in encounter["teams"][0]:
		men += int(g["size"])
	# The Chieftain is one more in his band, but not one of the warriors who are counted.
	var chief := sim.chief if sim != null else null
	outcome = {"won": sim != null and sim.result == "victory", "survivors": men - (sim.losses[BattleSim.PLAYER] if sim != null else 0)}
	if sim != null:
		var lived := {}
		for g in sim.groups_of(BattleSim.PLAYER):
			var kind := String(g.unit["id"])
			lived[kind] = int(lived.get(kind, 0)) + g.alive_count()
		if chief != null:
			outcome["chief_fell"] = not chief.alive
			if not chief.alive:
				outcome["survivors"] += 1
			else:
				lived[String(chief.group.unit["id"])] -= 1
		outcome["lived"] = lived
	encounter = {}
	Flow.go(self, VILLAGE_SCENE, "The Village")


func _again() -> void:
	## The same battle from the start. The story's is a little easier each time it has been lost.
	if _options.has("story"):
		_options["again"] = true
		_options["difficulty"] = "story_again"
	load_battle(_armies, _map_file, _options)


func _exit_tree() -> void:
	if _thread != null:
		_thread.wait_to_finish()


func _sfx() -> SfxPlayer:
	return get_node("/root/Sfx") as SfxPlayer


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
	for u in data.engines:
		_roster[u["id"]] = u
		list.append(u)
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
	screen.open(_title_of(setup), String(_options.get("painting", "")))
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
	screen.close()
	_hud.arrive()
	if _story != null and not _options.get("again", false):
		_camera.sweep(Vector2(1, 45), 17.0, 0.45, 4.6)
	else:
		_camera.glide_in()


func _title_of(setup: Dictionary) -> String:
	## What the battle is called: the scenario's own name, else the map's.
	for name: Variant in [_options.get("scenario", ""), _options.get("name", ""), setup.get("name", "")]:
		if String(name) != "":
			return String(name)
	return _map_name()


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
	_teacher = null
	_story = null
	if _world != null:
		_world.free()
		_world = null
	selected_soldiers.clear()
	_cancel_draw()
	speed_mode = "normal"
	_acc = 0.0
	var setup := GameData.read_json(GameData.DATA_DIR + "/" + _map_file)
	# The fort on its map is the enemy's to hold; when he attacks it is yours (0.2.4).
	var turned: bool = _options.get("turned", false) or (not _options.has("teams") and _options.get("attacker", "") == "enemy"
		and setup.get("map", {}).has("ramparts"))
	if turned:
		setup = BattleSetup.turned(setup)
		_options["turned"] = true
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
	_day.set_hour(float(_options.get("hour", setup.get("hour", DayCycle.rules()["battle"]["hour"]))))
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
	var life := Wildlife.new()
	_world.add_child(life)
	life.setup(sim.terrain.half(), sim.terrain.ground_height)
	_views = BattleViews.new()
	_world.add_child(_views)

	_views.setup(sim, _scenery)
	_steps = BattleSteps.new()
	add_child(_steps)
	_steps.setup(sim, _views)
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
	_hud.setup(sim, _title_of(setup))
	if _options.has("story"):
		_story = FordStory.new()
		_world.add_child(_story)
		_story.setup(self, _hud)
		_teacher = BattleTeacher.of(self, _hud, String(_options["story"]), setup["zones"], _options.get("again", false))
		_world.add_child(_teacher)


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
	if _options.get("turned", false):
		rec["turned"] = true
	if _options.has("deploy_line"):
		rec["deploy_line"] = _options["deploy_line"]
	if _options.has("hour"):
		rec["hour"] = _options["hour"]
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
		_hud.announce("The battle begins")
		if _music() != null:
			_music().battle_start()


func _process(delta: float) -> void:
	if sim == null:
		return
	var before := sim.result
	# The battle waits while the battle menu is open (zé 0.1.25: Esc opens it mid-battle).
	var rate := float(SPEEDS[speed_mode])
	if (_aiming or armed_key != "" or draw_mode != "" or (_teacher != null and _teacher.slows())) and sim.phase == "battle" and speed_mode == "normal":
		rate = float(SPEEDS["slow"])
	var sim_dt := 0.0 if _hud.battle_waits() else delta * rate
	_acc += sim_dt
	if sim.phase == "battle":
		_day.set_hour(fposmod(_day.asked + sim_dt / 60.0 * _hours_per_minute, 24.0))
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
	_hud.refresh(sim, selected_groups(), speed_mode, _camera.camera, draw_mode, draw_from != null, armed_key, holds_fort())


func _input(event: InputEvent) -> void:
	if Flow.escape(self, event):
		_unhandled_input(event)


func _unhandled_input(event: InputEvent) -> void:
	if sim == null:
		# Nothing on the field yet: Esc closes what lies over the battle list, then leaves it.
		if event.is_action_pressed("ui_cancel") and _thread == null:
			if not _hud.close_pause():
				_hud.hide_setup()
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
			KEY_O:
				if not sim.terrain.gates.is_empty():
					_work_gate(0)
			KEY_N:
				_hud.toggle_music()
			KEY_ENTER, KEY_KP_ENTER:
				_start_fight()
			KEY_ESCAPE:
				# Esc steps back one thing at a time: an armed order, then the selection, then the
				# battle menu (zé 0.1.25: no way back to the battle list from inside a battle).
				if _hud.close_pause():
					pass
				elif _hud.setup_visible():
					_hud.hide_setup()
				elif draw_mode != "" or armed_key != "":
					_cancel_draw()
				elif not selected_soldiers.is_empty():
					selected_soldiers.clear()
				else:
					_hud.open_menu()
			KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8:
				var i := int(key.keycode - KEY_1)
				var mine := _player_groups()
				if i < mine.size():
					# The same number twice in a moment: go there, as in every game of this kind.
					var now := Time.get_ticks_msec()
					if _last_number == i and now - _last_number_at < 400:
						_go_to_group(mine[i])
					else:
						_select_group(mine[i], key.shift_pressed)
					_last_number = i
					_last_number_at = now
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


func _on_event(e: Dictionary) -> void:
	if _teacher != null:
		_teacher.heard(e)
	if e["type"] == "wave":
		for g: BattleGroup in e["groups"]:
			_views.add_group(g)
			_hud.markers.add_group(g)
		return
	if e["type"] == "split":
		var ng: BattleGroup = e["new"]
		_views.add_group(ng)
		_hud.markers.add_group(ng)
		_hud.markers.rebuild(e["group"])
		return
	if e["type"] == "regroup":
		var rg: BattleGroup = e["group"]
		_views.add_group(rg)
		_hud.markers.add_group(rg)
		for old: BattleGroup in e["from"]:
			_hud.markers.rebuild(old)
		return
	match String(e["type"]):
		"hit":
			_views.hit(e)
			_sfx().play("hit")
		"block", "death":
			_views.hit(e)
			_sfx().play(String(e["type"]))
		"shot":
			_views.shoot(e)
		"gate_hit":
			_views.siege_event(e)
			_sfx().play("gate_ram" if e["ram"] else "gate_hit")
		"gate_broken":
			_views.siege_event(e)
			_sfx().play("gate_broken")
			_hud.flash("The gate is broken!")
		"gate":
			if holds_fort():
				_hud.flash("The gate opens: the enemy can come in too" if e["open"] else "The gate is shut")
		"chief_fell":
			_hud.flash("The Chieftain has fallen!")
		"ability":
			if e["id"] in ["war_cry", "chiefs_charge"]:
				_hud.flash("The Chieftain roars, and every band near him takes heart!" if e["id"] == "war_cry" else "The Chieftain charges!")
		"flanked":
			var g: BattleGroup = e["group"]
			if g.team == BattleSim.PLAYER or control == "both":
				_overlay.warn_flanked(g)
				_hud.flash("%s struck in the flank!" % g.display_name())
