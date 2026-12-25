class_name BattleCommands
extends Node3D
## The player's hand on the battle: which men are picked, the orders and abilities given to them, the
## formation being drawn, and the mouse pointer. BattleScene (battle.gd) runs the battle itself.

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
var _day: DayCycle
var _hours_per_minute := 0.0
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
var _sounds: BattleSounds
var _overlay: BattleOverlay
## Making a battle ready in the background, while the loading screen shows.
var _thread: Thread
var _load_step := 0
var _cursor := ""
const CURSOR_HOT := {"arrow": Vector2(3, 2), "select": Vector2(3, 2), "attack": Vector2(4, 3),
	"move": Vector2(10, 36), "draw": Vector2(3, 3), "no": Vector2(20, 20)}


func view() -> BattleCamera:
	return _camera


func on_the_field(n: Node3D) -> void:
	## Something the battle shows beside its own things; it goes when the battle does.
	_world.add_child(n)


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


## A raid on the village is being fought, not a battle of the simulator.
var raid := false


func can_command(team: int) -> bool:
	## Whose groups the mouse and keys may pick and order. While deploying, both armies (to set up a test).
	## Not in a raid on the village: the raiders stand where they stand.
	if sim.phase == "deploy" and not raid:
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
	# Outside a shut gate, a click on it is an order to break it.
	var gate := sim.terrain.gate_at(to, 2.5)
	if gate >= 0 and sim.phase == "battle" and sim.gate_shut(gate) and gs[0].team != sim.fort_team:
		_attack_gate(gate)
		return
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
		# On a wall they stand beside each other along it.
		sim.order_move(gs[i], sim.terrain.walk_spot(to, offset) if sim.terrain.on_walk(to) else to + right * offset)


func holds_fort() -> bool:
	## The player commands the side whose fort it is: only he opens and shuts the gate (zé, 0.2.4).
	return not sim.terrain.gates.is_empty() and (control == "both" or (control == "player" and sim.fort_team == BattleSim.PLAYER))


func _work_gate(gate: int) -> void:
	## [O] or the button over the gate.
	var why := sim.work_gate(sim.fort_team, gate) if holds_fort() else "Only the defenders of the fort can open the gate"
	if why != "":
		_hud.flash(why)


func _attack_gate(gate: int) -> void:
	## A click on the gate by men who are not of the fort.
	if selected_soldiers.is_empty() or selected_soldiers[0].team == sim.fort_team:
		return
	if sim.phase != "battle":
		_hud.flash("Start the battle first")
		return
	if not sim.gate_shut(gate):
		_give_move(sim.terrain.gates[gate]["mid"])
		return
	_aiming = false
	var ram := false
	var hands := false
	for g in _commit_selection():
		sim.order_breach(g, gate)
		ram = ram or sim.is_ram(g)
		hands = hands or not g.is_ranged()
	if not hands:
		_hud.flash("Missile troops can't break a gate")
	else:
		_hud.flash("To the gate!" if ram else "Without a battering ram this will take very long")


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
