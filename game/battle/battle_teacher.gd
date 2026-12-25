class_name BattleTeacher
extends Node
## The advisor at work in a battle: asks the Guide what comes next, shows her card, lights the button,
## the men or the place she speaks of, and calls the next wave when the lesson is ready for it. What is
## taught is data (common/story/ford.json); a battle whose options name such a file has a teacher.
## Turned off in Settings (also in the middle of a battle) she is silent and the waves come by their own clock.

var guide: Guide
var witness: BattleWitness
var _battle: BattleScene
var _hud: BattleHud
var _card: AdvisorCard
var _beacon: Beacon
## Zone -> the ring on the ground there.
var _marks: Dictionary = {}
var _waited := 0.0
var _was_paused := false
var _view_was: Array = []
var _moved := {"move": 0.0, "turn": 0.0, "zoom": 0.0}
## How much of each it takes: metres, radians, metres nearer or farther.
const ENOUGH := {"move": 6.0, "turn": 0.4, "zoom": 5.0}


static func of(battle: BattleScene, hud: BattleHud, lessons: String, zones: Dictionary, again: bool) -> BattleTeacher:
	var t := BattleTeacher.new()
	t.name = "Teacher"
	t._battle = battle
	t._hud = hud
	t.witness = BattleWitness.new(battle.sim, zones)
	t.guide = Guide.new(GameData.read_json(GameData.DATA_DIR + "/" + lessons), t.witness.says, again)
	t._beacon = Beacon.new()
	t._card = AdvisorCard.new()
	t._card.waved.connect(t.guide.pass_on)
	hud.add_beside(t._beacon)
	hud.add_beside(t._card)
	return t


func _exit_tree() -> void:
	_card.queue_free()
	_beacon.queue_free()


func heard(e: Dictionary) -> void:
	witness.heard(e)


func slows() -> bool:
	return GameSettings.tips and guide.slows()


func _process(delta: float) -> void:
	var sim := _battle.sim
	if sim == null or sim != witness.sim:
		return
	var quiet := _hud.battle_waits() or _hud.stats_open() or not GameSettings.tips
	if sim.waves != null:
		sim.waves.held = GameSettings.tips and not guide.finished()
	_watch(delta)
	# The battle has just come up: a breath before the first word.
	_waited += 0.0 if _battle.view().gliding() else delta
	if not quiet and _waited > 1.0 and sim.result == "":
		guide.step(delta, _battle.speed_mode != "pause")
		while sim.waves != null and sim.waves.came < guide.called - 1:
			sim.waves.call_next(sim)
	quiet = quiet or sim.result != ""
	_card.refresh(guide, quiet)
	var view := _card.get_viewport_rect().size
	_card.position = Vector2(view.x - _card.size.x - 12, 84)
	_point({} if quiet or guide.praising() else guide.now())


func _watch(delta: float) -> void:
	## What he does with time and with the view.
	witness.picked = _battle.selected_groups()
	witness.paused = _battle.speed_mode == "pause"
	if _was_paused and not witness.paused:
		witness.did["resumed"] = true
	_was_paused = witness.paused
	var cam := _battle.view()
	var now := [Vector2(cam.position.x, cam.position.z), cam.yaw, cam.distance]
	if not _view_was.is_empty() and _waited > 1.0 and delta > 0.0:
		_moved["move"] += (now[0] as Vector2).distance_to(_view_was[0])
		_moved["turn"] += absf(now[1] - _view_was[1])
		_moved["zoom"] += absf(now[2] - _view_was[2])
	_view_was = now
	for k: String in ENOUGH:
		if float(_moved[k]) >= float(ENOUGH[k]):
			witness.did[k] = true


# --- Where to look --------------------------------------------------------------

func _point(s: Dictionary) -> void:
	## Lights the first thing on the list that is still to be done, so he is led by one light at a time.
	var rects: Array[Rect2] = []
	for what: String in s.get("glow", []):
		var c := _spot(what)
		if c != null and c.is_visible_in_tree():
			var r := c.get_global_rect()
			if c is RoundButton:
				var b := c as RoundButton
				r = Rect2(r.position + Vector2((r.size.x - b.diameter) * 0.5, 0), Vector2(b.diameter, b.diameter))
			rects.append(r)
			break
	var far: Array[Vector2] = []
	var wanted: Array = s.get("marks", [])
	for z: String in _marks.keys():
		if not z in wanted or _taken(z):
			(_marks[z] as Node).queue_free()
			_marks.erase(z)
	for z: String in wanted:
		if _taken(z):
			continue
		if not _marks.has(z):
			var zone: Dictionary = witness.zones[z]
			_marks[z] = GroundMark.make(Vector2(zone["x"], zone["z"]), float(zone["r"]), _battle.sim.terrain.height)
			_battle.on_the_field(_marks[z])
		var off: Variant = _out_of_sight((_marks[z] as GroundMark).at)
		if off != null:
			far.append(off)
	_beacon.light(rects, far)


func _spot(what: String) -> Control:
	## What is to be lit, null when that is done already or not on the screen.
	var kind := what.get_slice(":", 0)
	var id := what.get_slice(":", 1)
	var picked := witness.picked
	match kind:
		"group":
			if not picked.any(func(g: BattleGroup) -> bool: return BattleWitness.is_of(g, id)):
				return _tag(witness.mine(id))
		"loose":
			if picked.is_empty() or picked.all(func(g: BattleGroup) -> bool: return g.stance == "defensive"):
				return _tag(witness.mine(id).filter(func(g: BattleGroup) -> bool: return g.stance != "defensive"))
		"away":
			var out := witness.mine(what.get_slice(":", 2)).filter(func(g: BattleGroup) -> bool: return g.order != "move" and not witness.stands_in(g, id))
			if not out.any(func(g: BattleGroup) -> bool: return g in picked):
				return _tag(out)
		"ready":
			if not picked.any(func(g: BattleGroup) -> bool: return witness.can_soon(g, id)):
				return _tag(witness.mine("any").filter(func(g: BattleGroup) -> bool: return witness.can_soon(g, id)))
		"idle":
			var g := witness.idle()
			if g != null and not g in picked:
				return _tag([g])
		"foe":
			if id == "wading":
				return _tag([witness.wading()])
			return _tag(witness.foes().filter(func(g: BattleGroup) -> bool: return BattleWitness.is_of(g, id)))
		"order":
			return null if picked.is_empty() or picked.all(func(g: BattleGroup) -> bool: return id == "defend" and g.stance == "defensive") else _hud.spot(what)
		"ability":
			return null if picked.is_empty() or _battle.armed_key == id else _hud.spot(what)
		_:
			return _hud.spot(what)
	return null


func _tag(groups: Array) -> Control:
	## The tag over the nearest to the middle of the screen of these groups.
	var middle := _card.get_viewport_rect().size * 0.5
	var best: Control = null
	for g: Variant in groups:
		var c := _hud.markers.tag_of(g as BattleGroup) if g != null else null
		if c != null and c.visible and (best == null or c.position.distance_to(middle) < best.position.distance_to(middle)):
			best = c
	return best


func _taken(zone: String) -> bool:
	## One of yours stands there, or is on his way.
	var z: Dictionary = witness.zones[zone]
	var spot := Vector2(z["x"], z["z"])
	return witness.mine("any").any(func(g: BattleGroup) -> bool:
		return (g.goal if g.order == "move" else g.centroid()).distance_to(spot) < float(z["r"]) * 0.8)


func _out_of_sight(p: Vector2) -> Variant:
	## Where on the screen a place that can't be seen would be, null when it is in view.
	var cam := _battle.view().camera
	var at := Vector3(p.x, _battle.sim.terrain.height(p), p.y)
	var view := _card.get_viewport_rect().size
	var on := cam.unproject_position(at)
	if cam.is_position_behind(at):
		return view - on
	return null if Rect2(Vector2(40, 60), view - Vector2(80, 180)).has_point(on) else on
