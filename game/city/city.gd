class_name CityScene
extends Node3D
## The village on screen (0.2.1, first slice): runs a CitySim, turns the mouse and keys into building,
## and hands a raid to the battle scene and takes its outcome back.

const SPEEDS := [0.0, 1.0, 2.0, 4.0]
const MENU := "res://ui/main_menu.tscn"
const BATTLE := "res://battle/battle.tscn"
const AUTOSAVE_EVERY := 120.0
## A village to open, set before this scene does: a save's path; "" for a new one.
static var open_save := ""

var sim: CitySim
## "" (looking and picking), "road", "pull" (pulling down) or the id of a building to place.
var tool := ""
var picked: CityBuilding
var speed := 1

var _camera: CityCamera
var _ground: CityGround
var _view: CityView
var _hud: CityHud
var _road_from: Variant = null
## The way of a road being drawn with the button held down; empty when it is not.
var _drawn := PackedVector2Array()
var _held := false
## Eighths of a turn the player gave the building in hand (T).
var turned := 0
var _before_pause := 1
var _acc := 0.0
var _since_save := 0.0
var _day: DayCycle
var _dial: SunDial
var _hours: Dictionary
var _teacher: CityTeacher
var _weather: Weather
var _showers := Weather.rules()
var _sounds: CitySounds


func _ready() -> void:
	_day = DayCycle.new("village")
	add_child(_day)
	_weather = Weather.new()
	add_child(_weather)
	# The unknown land fades into mist until there is real fog of war (0.2.5).
	_day.mist(190.0, 620.0)
	_hours = DayCycle.rules()["village"]
	_camera = CityCamera.new()
	_camera.name = "CameraRig"
	add_child(_camera)
	_hud = CityHud.new()
	_hud.name = "HUD"
	add_child(_hud)
	_dial = SunDial.new()
	_dial.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_dial.position = Vector2(24, 40)
	_hud.add_child(_dial)
	_hud.tool_pressed.connect(take_tool)
	_hud.speed_pressed.connect(set_speed)
	_hud.stores_pressed.connect(func() -> void: _hud.show_stores(sim))
	_hud.train_pressed.connect(func(unit: String) -> void: _tell(sim.train(picked, unit)))
	_hud.lore_pressed.connect(func() -> void: _hud.show_lore(sim))
	_hud.chief_pressed.connect(func() -> void: _hud.show_chief(sim))
	_hud.hands_pressed.connect(func() -> void: sim.call_hands(not sim.all_hands))
	_hud.study_pressed.connect(func(id: String) -> void: _tell(sim.study(id)))
	_hud.bands_pressed.connect(func() -> void: _hud.show_bands(sim))
	_hud.disband_pressed.connect(func(id: int) -> void: sim.disband(id))
	_hud.work_pressed.connect(func() -> void: sim.toggle_work(picked))
	_hud.first_pressed.connect(func() -> void: sim.toggle_first(picked))
	_hud.turn_pressed.connect(func() -> void: _tell(sim.turn(picked)))
	_hud.pull_pressed.connect(func() -> void: _pull_down(picked))
	_hud.unpicked.connect(func() -> void: picked = null)
	_hud.battle_pressed.connect(_to_battle)
	_hud.save_pressed.connect(func() -> void: _tell(CitySave.write(sim), "Village saved"))
	_hud.load_pressed.connect(func() -> void: reopen(CitySave.newest()))
	_hud.new_pressed.connect(func() -> void: reopen(""))
	_hud.leave_pressed.connect(_leave)
	_hud.camp_pressed.connect(_attack)
	_hud.place_pressed.connect(func(at: Vector2) -> void: _camera.go_to(at))
	_sounds = CitySounds.of(self)
	add_child(_sounds)
	_open()


func reopen(save: String) -> void:
	open_save = save
	Flow.go(self, scene_file_path, "The Village")


func _open() -> void:
	if open_save != "":
		sim = CitySave.from_dict(CitySave.read(open_save))
	var lost := open_save != "" and sim == null
	open_save = ""
	if sim == null:
		sim = CitySim.load_new()
	_ground = CityGround.new()
	_ground.name = "Ground"
	add_child(_ground)
	_ground.build(sim.map)
	var life := Wildlife.new()
	add_child(life)
	life.setup(minf(sim.map.half(), 170.0), _ground.height)
	_view = CityView.new()
	_view.name = "View"
	add_child(_view)
	_view.setup(sim, _ground)
	_camera.height_at = func(p: Vector2) -> float: return maxf(0.0, _ground.height(p))
	_camera.bounds = sim.map.half() - 10.0
	_camera.position = _view.pos3(sim.map.centre + Vector2(0, 14))
	_hud.setup(sim)
	_teacher = CityTeacher.of(self, _hud)
	add_child(_teacher)
	if lost:
		_hud.say("That village was saved by another version and can't be opened. This is a new one.")
	if not BattleScene.outcome.is_empty():
		var back := BattleScene.outcome
		BattleScene.outcome = {}
		if sim.attacking != "":
			_camp_came_home(sim.site_over(bool(back["won"]), int(back["survivors"]), back.get("lived", {}), bool(back.get("chief_fell", false))))
		else:
			sim.raid_over(bool(back["won"]), int(back["survivors"]), back.get("lived", {}), bool(back.get("chief_fell", false)))
			_hud.show_report(sim.raid_report)
		CitySave.write(sim, CitySave.AUTO)
	elif sim.raid == "arrived":
		_hud.show_raid(sim)
	elif sim.attacking != "":
		# The game was closed in the middle of the battle at the camp: they are home, nothing decided.
		# (Without this they counted as out for ever.)
		sim.attacking = ""
		_hud.say("Your warriors are back from the camp. The bandits are still there.")
	elif sim.time == 0.0 and not _teacher.teaches():
		_hud.show_welcome()
	_play_music(2.0)


func _play_music(after := 0.0) -> void:
	## The village's own, or the threat while raiders are on the water (also in a village just opened).
	var music := get_node_or_null("/root/Music") as MusicPlayer
	if music == null:
		return
	if sim.raid == "warning":
		music.threat()
	else:
		music.village(after)


func rain() -> float:
	## How hard it rains now, 0..1.
	return Weather.rain_at(sim.time, _showers) if GameSettings.day_cycle else 0.0


func hud_waits() -> bool:
	## A sheet is open and time stands still.
	return _hud.sheet_open()


func _process(delta: float) -> void:
	var waits := _hud.sheet_open()
	_camera.free = not waits
	if not waits:
		_acc += delta * float(SPEEDS[speed])
		_since_save += delta * minf(1.0, float(SPEEDS[speed]))
	var tick := float(sim.rules["tick"])
	var steps := 0
	while _acc >= tick and steps < 12:
		sim.step(tick)
		_acc -= tick
		steps += 1
	_acc = minf(_acc, tick * 4.0)
	for e in sim.events:
		_on_event(e)
	sim.events.clear()
	if sim.trees_changed:
		sim.trees_changed = false
		_ground.refresh_trees()
	_ground.refresh_roads(sim)
	if picked != null and not sim.buildings.has(picked):
		picked = null
	_weather.show_rain(rain(), _camera.position, _camera.distance, _day)
	_day.set_hour(DayCycle.village_hour(sim.time, _hours))
	_dial.visible = GameSettings.day_cycle
	_dial.hour = _day.hour
	_view.refresh()
	_show_tool()
	_hud.refresh(sim, picked, tool, speed, _camera.camera, _view)
	if _since_save >= AUTOSAVE_EVERY and sim.raid != "arrived":
		_since_save = 0.0
		CitySave.write(sim, CitySave.AUTO)


func _on_event(e: Dictionary) -> void:
	_sounds.hear(e)
	match String(e["type"]):
		"built":
			var b := e["building"] as CityBuilding
			_hud.say("%s finished" % b.kind["name"], false, b.at)
		"trained":
			_hud.say("%s are ready" % CityPanel.troop(e["unit"]), false, e["at"])
		"learned":
			var t: Dictionary = sim.techs[e["id"]]
			var news := (t["gives"] as Array).map(func(id: String) -> String: return String(sim.kinds[id]["name"]) if sim.kinds.has(id) else CityPanel.troop(id))
			_hud.say("The elders have learned %s%s" % [t["name"], ". New: " + " and ".join(news) if not news.is_empty() else ""])
		"edict":
			_hud.say("The word goes round: %s" % sim.edicts[e["id"]]["name"])
		"edict_over":
			_hud.say("%s is over" % sim.edicts[e["id"]]["name"])
		"fire":
			var on_fire := e["building"] as CityBuilding
			_hud.say("%s is on fire!%s" % [on_fire.kind["name"], " The well is near: they are putting it out." if e["water"] else " No well is near."], true, on_fire.at)
		"fire_out":
			_hud.say("The fire is out", false, (e["building"] as CityBuilding).at)
		"burned":
			_hud.say("%s has burned down" % e["name"], true)
		"arrived":
			_hud.say("Somebody joined the village" if int(e["people"]) == 1 else "%d people joined the village" % e["people"], false, sim.map.centre)
		"left":
			_hud.say("Someone left. %s" % e["why"], true, sim.map.centre)
		"hunger":
			_hud.say("The food has run out! Build a Gatherers' Camp among trees", true)
		"found":
			if String(e["kind"]) == "ruins":
				_hud.say("Your scout found %s: %s" % [String(e["name"]).to_lower(), CitySheets.goods(e["loot"])], false, sim.scout.at)
			elif String(e["kind"]) == "deposit":
				_hud.say("Your scout found stone! A Quarry can stand beside it", false, sim.scout.at)
			elif e.has("at"):
				_hud.say("The elders know where the red shields live. End it: click their village to march", true, e["at"])
			else:
				_hud.say(("Your scout found the raiders' hunting camp! Click it to send your warriors." if e.get("mission", false) else "Your scout found a %s guarding a stone deposit. Click the camp to send your warriors." % String(e["name"]).to_lower()), true, sim.scout.at)
		"raid":
			match String(e["stage"]):
				"rumour", "warning":
					_hud.say(e["words"], true)
					_play_music()
				"arrived":
					take_tool("")
					# Kept here, so nothing is lost whatever happens in the battle.
					CitySave.write(sim, CitySave.AUTO)
					_hud.show_raid(sim)


# --- Building -----------------------------------------------------------------

func take_tool(id: String) -> void:
	## Takes a tool in hand, or puts it down when it was in hand already.
	tool = "" if id == tool else id
	_road_from = null
	_drop_road()
	if tool != "":
		picked = null
	_view.ghost("")
	_view.way(null)
	_view.ring(null)


func _mouse() -> Variant:
	if _hud.sheet_open() or get_viewport().gui_get_hovered_control() != null:
		return null
	return _camera.ground_point(get_viewport().get_mouse_position(), _ground.height)


func _show_tool() -> void:
	## Ghosts under the mouse for the tool in hand, and why it can't go there.
	var note := ""
	var bad := false
	var poor := false
	if tool == "":
		_view.ring(picked, float(picked.kind.get("reach", 0)) if picked != null else 0.0)
	else:
		var p: Variant = _mouse()
		if tool == "road":
			var at: Variant = snap(p) if p != null else null
			if _held and p != null:
				_draw_on(p)
			if _drawn.size() > 1:
				var way := _road_drawn()
				var why := sim.path_problem(way)
				_view.path(way, why == "")
				bad = why != ""
				note = why if bad else "Let go to lay the road"
			elif _road_from == null:
				_view.way(at)
				note = "Click from point to point, or hold and draw" if p != null else ""
			elif at == null:
				_view.way(_road_from)
			else:
				note = sim.road_problem(_road_from, at)
				_view.way(_road_from, at, note == "")
				bad = note != ""
				if note == "":
					note = "%d m" % (_road_from as Vector2).distance_to(at)
		elif tool == "pull":
			var b := sim.at_point(p) if p != null else null
			_view.ring(b)
			var near := sim.roads.nearest(p) if p != null and b == null else {}
			if not near.is_empty() and near["d"] < 2.0:
				var l: Vector2i = near["link"]
				_view.way(sim.roads.points[l.x], sim.roads.points[l.y], false)
				note = "Remove this road"
			else:
				_view.way(null)
				note = "Pull down: half of its cost comes back" if b != null else ""
		elif tool == "scout":
			_view.way(null if p == null else sim.scout.at, p, true)
			note = "Click where the scout goes" if p != null else ""
		elif p == null:
			_view.ghost(tool)
			_view.ring(null)
		else:
			var lot := sim.lot_at(tool, p, turned)
			_view.ghost(tool, lot)
			var kind: Dictionary = sim.kinds[tool]
			_view.ring(null, float(kind.get("reach", 0)), lot["at"])
			note = lot["why"]
			bad = note != ""
			if note == "" and kind.has("trees"):
				var woods := minf(1.0, sim.map.trees_near(lot["at"], float(kind["reach"])) / float(kind["trees"]))
				note = "Trees around: %d%% of a full yield" % int(woods * 100.0)
				# It may stand there, but the player should see that it is a poor place.
				poor = woods < 0.3
			if not bad and not lot["road"]:
				note += ("\n" if note != "" else "") + ("No road here: half the work" if kind.has("posts") or kind.has("trains") else "No road here")
			if not bad:
				note += ("\n" if note != "" else "") + "[T] turns it"
	_hud.note(note, bad or poor)


func road_from() -> Variant:
	## Where the road in hand begins, null before its first click.
	return _road_from


func view() -> CityCamera:
	return _camera


func snap(p: Vector2) -> Vector2:
	return sim.roads.snap(p, float(sim.rules["road_snap"]))


func click(p: Vector2, keep := false) -> void:
	## A left click on the land with the tool in hand. keep: the building stays in hand (Shift).
	match tool:
		"":
			picked = sim.at_point(p)
			if picked == null:
				var camp := sim.camp_at(p)
				if not camp.is_empty():
					_hud.show_camp(sim, camp)
		"scout":
			var why := sim.scout_to(p)
			_tell(why, "The scout is on his way")
			if why == "" and not keep:
				take_tool("")
		"road":
			var at := snap(p)
			if _road_from == null:
				_road_from = at
			else:
				var why := sim.build_road(_road_from, at)
				_tell(why)
				if why == "":
					_sounds.made("road")
					_road_from = at  # and on from there
		"pull":
			var b := sim.at_point(p)
			if b != null:
				_pull_down(b)
			else:
				var near := sim.roads.nearest(p)
				if not near.is_empty() and near["d"] < 2.0:
					sim.remove_road(near["link"])
		_:
			var why := sim.place(tool, p, turned)
			_tell(why)
			if why == "":
				_sounds.made("placed")
			if why == "" and not keep:
				take_tool("")


func turn_it(by: int) -> void:
	## T: the building in hand an eighth of a turn, or the one picked.
	if sim.kinds.has(tool):
		turned = posmod(turned + by, 8)
	elif tool == "" and picked != null:
		_tell(sim.turn(picked, by))


func _draw_on(p: Vector2) -> void:
	## A road drawn with the button held: a new point every other metre of the way.
	if _drawn.is_empty() or _drawn[-1].distance_to(p) >= (6.0 if _drawn.size() == 1 else 2.0):
		_drawn.append(p)


func _road_drawn() -> PackedVector2Array:
	## What was drawn, smooth, from road to road where its ends touch one.
	var way := _drawn.duplicate()
	way[0] = snap(way[0])
	way[-1] = snap(way[-1])
	return CityBuild.eased(way)


func _drop_road() -> void:
	_held = false
	_drawn.clear()


func _let_go(p: Variant) -> void:
	## The button is up: a drawn road is laid, a plain click sets one point.
	if not _held:
		return
	var way := _road_drawn() if _drawn.size() > 1 else PackedVector2Array()
	var from := _drawn[0] if not _drawn.is_empty() else Vector2.INF
	_drop_road()
	if not way.is_empty():
		_road_from = null
		var why := sim.build_path(way)
		_tell(why)
		if why == "":
			_sounds.made("road")
	elif from != Vector2.INF or p != null:
		click(from if from != Vector2.INF else p)


func _pull_down(b: CityBuilding) -> void:
	var why := sim.demolish(b)
	_tell(why)
	if why == "":
		_sounds.made("fell")


func _tell(why: String, fine := "") -> void:
	if why != "":
		_hud.say(why, true)
	elif fine != "":
		_hud.say(fine)


func set_speed(s: int) -> void:
	## 0 pauses; pausing again goes back to the speed before.
	if s == 0 and speed == 0:
		speed = _before_pause
		return
	if speed > 0:
		_before_pause = speed
	speed = s


func _input(event: InputEvent) -> void:
	if Flow.escape(self, event):
		_unhandled_input(event)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if _hud.sheet_open():
			if event.is_action_pressed("ui_cancel"):
				_hud.close_sheet()
			elif event.keycode in [KEY_ENTER, KEY_KP_ENTER]:
				_hud.accept_sheet()
			return
		match (event as InputEventKey).keycode:
			KEY_SPACE:
				set_speed(0)
			KEY_R:
				take_tool("road")
			KEY_X:
				take_tool("pull")
			KEY_B:
				take_tool("scout")
			KEY_T:
				turn_it(-1 if (event as InputEventKey).shift_pressed else 1)
			KEY_F:
				_hud.show_lore(sim)
			KEY_C:
				_hud.show_chief(sim)
			KEY_V:
				_hud.show_bands(sim)
			KEY_G:
				_hud.show_stores(sim)
			KEY_N:
				_hud.toggle_music()
			KEY_F1, KEY_F2, KEY_F3:
				set_speed((event as InputEventKey).keycode - KEY_F1 + 1)
			KEY_F5:
				_tell(CitySave.write(sim), "Village saved")
			KEY_ESCAPE:
				if _road_from != null or _held:
					_road_from = null
					_drop_road()
				elif tool != "":
					take_tool("")
				elif picked != null:
					picked = null
				else:
					_hud.show_menu()
			_:
				for id: String in sim.kinds:
					if OS.get_keycode_string(event.keycode) == String(sim.kinds[id].get("key", "")):
						take_tool(id)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		if tool == "road":
			_let_go(_camera.ground_point(event.position, _ground.height))
	elif event is InputEventMouseButton and event.pressed and not _hud.sheet_open():
		if event.button_index == MOUSE_BUTTON_LEFT:
			var p: Variant = _camera.ground_point(event.position, _ground.height)
			if p != null and tool == "road":
				_held = true
				_drawn = PackedVector2Array([p])
			elif p != null:
				click(p, event.shift_pressed)
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			if _held:
				_drop_road()
			elif _road_from != null:
				_road_from = null
			elif tool != "":
				take_tool("")
			else:
				picked = null


# --- The raid and leaving -----------------------------------------------------

func _attack(camp: Dictionary) -> void:
	## Our warriors march on a bandit camp: a battle at the camp, then back to the village.
	var why := sim.attack_problem(camp)
	if why != "":
		_tell(why)
		return
	BattleScene.outcome = {}
	BattleScene.encounter = sim.site_encounter(camp)
	BattleScene.encounter["hour"] = _day.hour
	CitySave.write(sim, CitySave.AUTO)
	open_save = CitySave.AUTO
	Flow.go(self, BATTLE, String(camp["name"]))


func _camp_came_home(r: Dictionary) -> void:
	if r.is_empty():
		return
	# The last battle of the age: the Shaman tells how it ended.
	_hud.show_camp_report(r, (func() -> void: StoryScene.tell(self, "age_end")) if r["ends_age"] else Callable())


func _to_battle() -> void:
	if sim.groups.is_empty():
		# Nobody to stand in their way: no battle, only the plunder.
		_hud.show_report(sim.raid_over(false, 0))
		CitySave.write(sim, CitySave.AUTO)
		_play_music()
		return
	CitySave.write(sim, CitySave.AUTO)
	open_save = CitySave.AUTO
	BattleScene.outcome = {}
	BattleScene.encounter = sim.encounter()
	BattleScene.encounter["hour"] = _day.hour
	Flow.go(self, BATTLE, "The raid")


func _leave() -> void:
	CitySave.write(sim, CitySave.AUTO)
	Flow.go(self, MENU, "Strata")
