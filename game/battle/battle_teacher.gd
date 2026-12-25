class_name BattleTeacher
extends Teacher
## The advisor in a battle: also slows time down, lights the men she speaks of, and calls the next wave when
## the lesson is ready for it. A battle whose options name a file of lessons has one (common/story/ford.json).
## Turned off in Settings (also in the middle of a battle) she is silent and the waves come by their own clock.

var witness: BattleWitness
var _battle: BattleScene
var _hud: BattleHud
var _was_paused := false


static func of(battle: BattleScene, hud: BattleHud, lessons: String, zones: Dictionary, again: bool) -> BattleTeacher:
	var t := BattleTeacher.new()
	t.name = "Teacher"
	t._battle = battle
	t._hud = hud
	t.witness = BattleWitness.new(battle.sim, zones)
	t._prepare(GameData.read_json(GameData.DATA_DIR + "/" + lessons), t.witness.says, again)
	hud.add_beside(t._beacon)
	hud.add_beside(t._card)
	return t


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
	# The battle has just come up.
	_waited += 0.0 if _battle.view().gliding() else delta
	if not quiet and _waited > BREATH and sim.result == "":
		guide.step(delta, _battle.speed_mode != "pause")
		while sim.waves != null and sim.waves.came < guide.called - 1:
			sim.waves.call_next(sim)
	_show(delta, quiet or sim.result != "")


func _watch(delta: float) -> void:
	## What he does with time and with the view.
	witness.picked = _battle.selected_groups()
	witness.paused = _battle.speed_mode == "pause"
	if _was_paused and not witness.paused:
		witness.did["resumed"] = true
	_was_paused = witness.paused
	for k in _watch_view(delta):
		witness.did[k] = true


# --- Where things are -------------------------------------------------------------

func _view() -> BattleCamera:
	return _battle.view()


func _height(p: Vector2) -> float:
	return _battle.sim.terrain.height(p)


func _lay(mark: GroundMark) -> void:
	_battle.on_the_field(mark)


func _glide(to: Vector2) -> void:
	# Before the battle, back to where it showed him everything.
	if _battle.sim.phase == "deploy":
		_view().go_back()
	else:
		_view().go_to(to)


func _top_bar() -> Rect2:
	return _hud.top_bar()


func _lies_over(r: Rect2) -> bool:
	return _hud.lies_over(r)


func _place(zone: String) -> Dictionary:
	if _taken(zone):
		return {}
	var z: Dictionary = witness.zones[zone]
	return {"at": Vector2(z["x"], z["z"]), "r": float(z["r"])}


func _nearest_unseen(what: String) -> Variant:
	if what.begins_with("foe:") and not _after_them(what.get_slice(":", 1)):
		for g in _foes(what.get_slice(":", 1)):
			if _out_of_sight(g.centroid()) != null:
				return g.centroid()
	return null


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
			return null if _after_them(id) else _tag(_foes(id))
		"order":
			return null if picked.is_empty() or picked.all(func(g: BattleGroup) -> bool: return id == "defend" and g.stance == "defensive") else _hud.spot(what)
		"ability":
			return null if picked.is_empty() or _battle.armed_key == id or not _can_reach(id) else _hud.spot(what)
		_:
			return _hud.spot(what)
	return null


func _can_reach(key: String) -> bool:
	## A charge at a foe too far off would only be refused. The light is on the foe then: a click on him sends
	## the men that way.
	for g in witness.picked:
		var a := _battle.ability_for_key(g, key)
		if not a.get("targeted", false) or witness.foes().any(func(f: BattleGroup) -> bool: return _battle.sim.can_use(g, a["id"], f) == ""):
			return true
	return false


func _after_them(which: String) -> bool:
	## The men he picked are on their way to one of these already.
	return _battle.armed_key == "" and not witness.picked.is_empty() and witness.picked.all(func(g: BattleGroup) -> bool:
		return g.order == "attack" and g.target_group in _foes(which))


func _foes(which: String) -> Array[BattleGroup]:
	if which == "wading":
		var wet := witness.wading()
		return [wet] if wet != null else []
	return witness.foes().filter(func(g: BattleGroup) -> bool: return BattleWitness.is_of(g, which))


func _tag(groups: Array) -> Control:
	## The tag over the nearest to the middle of the screen of these groups. Yours that are out of sight have
	## their card on the left; for a foe out of sight there is an arrow.
	var view := _card.get_viewport_rect()
	var best: Control = null
	for g: Variant in groups:
		var c := _hud.markers.tag_of(g as BattleGroup) if g != null else null
		if c != null and c.visible and view.encloses(c.get_rect()) and not _covered(c.get_rect()) \
				and (best == null or c.position.distance_to(view.get_center()) < best.position.distance_to(view.get_center())):
			best = c
	if best == null and not groups.is_empty() and groups[0] != null and (groups[0] as BattleGroup).team == BattleSim.PLAYER:
		return _hud.card_of(groups[0])
	return best


func _taken(zone: String) -> bool:
	## One of yours stands there, or is on his way.
	var z: Dictionary = witness.zones[zone]
	var spot := Vector2(z["x"], z["z"])
	return witness.mine("any").any(func(g: BattleGroup) -> bool:
		return (g.goal if g.order == "move" else g.centroid()).distance_to(spot) < float(z["r"]) * 0.8)
