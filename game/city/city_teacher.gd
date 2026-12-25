class_name CityTeacher
extends Teacher
## The advisor in the village: its first steps (common/story/village.json), and later a word when something
## goes wrong. The lessons are given once; a village begun after that, or one that has seen its raid, has
## only the tips. A new story teaches them again (StorySheet).

const LESSONS := "common/story/village.json"

var witness: CityWitness
var _city: CityScene
var _hud: CityHud
## The first steps are being taught here, not only the tips.
var _first_steps := false


static func of(city: CityScene, hud: CityHud) -> CityTeacher:
	var t := CityTeacher.new()
	t.name = "Teacher"
	t._city = city
	t._hud = hud
	var lessons: Dictionary = GameData.read_json(GameData.DATA_DIR + "/" + LESSONS).duplicate()
	t.witness = CityWitness.new(city.sim, lessons["places"])
	t._first_steps = not GameSettings.village_known and city.sim.raids_past == 0 and city.sim.raid != "arrived"
	if not t._first_steps:
		lessons["steps"] = []
	t._prepare(lessons, t.witness.says, city.sim.time > 0.0)
	hud.add_beside(t._beacon)
	hud.add_beside(t._card)
	return t


func teaches() -> bool:
	return _first_steps and GameSettings.tips


func _process(delta: float) -> void:
	var quiet := _hud.sheet_open() or not GameSettings.tips
	witness.tool = _city.tool
	witness.picked = _city.picked
	witness.from = _city.road_from()
	if _city.speed > 1:
		witness.did["fast"] = true
	for k in _watch_view(delta):
		witness.did[k] = true
	if not quiet:
		_waited += delta
		if _waited > BREATH:
			guide.step(delta, _city.speed > 0)
	if _first_steps and guide.finished():
		_first_steps = false
		GameSettings.village_known = true
		GameSettings.save()
	_show(delta, quiet)


func _place_card() -> void:
	super()
	# A small window and a building picked: beside its panel.
	var panel := _hud.panel_rect()
	if panel.intersects(_card.get_rect().grow(6)):
		_card.position.x = panel.position.x - _card.size.x - 12
		if _top_bar().end.x > _card.position.x - 8:
			_card.position.y = maxf(CORNER, _top_bar().end.y + 8)


# --- Where things are -------------------------------------------------------------

func _view() -> BattleCamera:
	return _city.view()


func _height(p: Vector2) -> float:
	return maxf(0.0, _city.sim.map.height(p))


func _lay(mark: GroundMark) -> void:
	_city.add_child(mark)


func _top_bar() -> Rect2:
	return _hud.top_bar()


func _lies_over(r: Rect2) -> bool:
	return _hud.lies_over(r)


func _spot(what: String) -> Control:
	match what.get_slice(":", 0):
		"tool":
			return null if witness.tool == what.get_slice(":", 1) else _hud.spot(what)
		"speed":
			return null if _city.speed == int(what.get_slice(":", 1)) else _hud.spot(what)
	return _hud.spot(what)


func _place(what: String) -> Dictionary:
	## "way:a:b:c" a road from place to place, "mist:a" where the scout is to go, "lot:hut" the best lot for
	## one, all while the right tool is in hand; "house:hut" one that stands, until it is picked.
	var id := what.get_slice(":", 1)
	match what.get_slice(":", 0):
		"way":
			var stop := witness.next_stop(what.split(":").slice(1))
			return {} if stop == "" else {"at": witness.place(stop), "r": float(witness.places[stop]["r"])}
		"mist":
			return {"at": witness.place(id), "r": float(witness.places[id]["r"])} if witness.tool == "scout" else {}
		"lot":
			var lot := witness.best_lot(id) if witness.tool == id else {}
			return {} if lot.is_empty() else {"at": lot["at"], "r": maxf(4.5, float(_city.sim.kinds[id]["size"][0]) * 0.62)}
		"house":
			for b in witness.of(id):
				if b.done() and not witness.says("picked:" + id):
					return {"at": b.at, "r": b.size().length() * 0.5 + 0.8}
	return {}
