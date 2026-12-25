class_name Pupil
extends RefCounted
## Plays the battle at the ford by the rules alone, doing what the advisor's card says and nothing else,
## with the wits and the slow hands of somebody who has never played (tests and tuning).

const MAP := "res://data/common/maps/the_ford.json"
const LESSONS := "res://data/common/story/ford.json"

var sim: BattleSim
var guide: Guide
var witness: BattleWitness
## Seconds before he does what he has read.
var slowness := 2.5
## Does nothing at all but start the battle.
var asleep := false
var heeds_tips := true
var log: Array[String] = []
var _read := ""
var _for := 0.0


static func at_the_ford(seed: int, difficulty := "story", taught := true, again := false) -> Pupil:
	var p := Pupil.new()
	var setup := GameData.read_json(MAP)
	setup["difficulty"] = difficulty
	setup["seed"] = seed
	p.sim = BattleSim.create(GameData.load_all(), setup)
	p.witness = BattleWitness.new(p.sim, setup["zones"])
	if taught:
		p.guide = Guide.new(GameData.read_json(LESSONS), p.witness.says, again)
		p.sim.waves.held = true
	return p


func play(limit := 420.0) -> String:
	## To the end of the battle: its result ("" if the time ran out).
	var real := 0.0
	if guide == null or asleep:
		sim.start_battle()
	while sim.result == "" and real < limit:
		var dt := sim.tick
		real += dt
		if guide != null:
			guide.step(dt, not witness.paused)
			while sim.waves.came < guide.called - 1:
				sim.waves.call_next(sim)
			if not asleep:
				_mind(dt)
		if not witness.paused:
			sim.step(sim.tick * (0.3 if guide != null and guide.slows() else 1.0))
		for e in sim.events:
			witness.heard(e)
		sim.events.clear()
	return sim.result


func _mind(dt: float) -> void:
	var card := guide.now()
	if card.is_empty() or (not heeds_tips and card.has("stay")):
		return
	if _read != card["id"]:
		_read = card["id"]
		_for = 0.0
		log.append("%.0f s %s" % [sim.time, _read])
	_for += dt
	if _for < slowness:
		return
	_for = slowness - 1.0
	var tasks: Array = card.get("tasks", [])
	for i in tasks.size():
		var done := guide.ticked()
		if i >= done.size() or not done[i]:
			_do(tasks[i], card)
			return


func _do(task: Dictionary, card: Dictionary) -> void:
	var when := String(task.get("when", ""))
	var spears := witness.mine("spear_warrior")
	if when.begins_with("look:"):
		witness.did[when.get_slice(":", 1)] = true
	elif when.begins_with("picked:"):
		witness.picked = [spears[0]]
	elif when.begins_with("at:") and not when.contains("&"):
		var troop := witness.mine(when.get_slice(":", 2))
		for m: String in task.get("marks", card.get("marks", [])):
			var spot := Vector2(witness.zones[m]["x"], witness.zones[m]["z"])
			if troop.any(func(g: BattleGroup) -> bool: return g.centroid().distance_to(spot) < 3.0 or (g.order == "move" and g.goal.distance_to(spot) < 1.0)):
				continue
			for g in troop:
				if not witness.stands_in(g, when.get_slice(":", 1)) and g.order != "move":
					sim.order_move(g, spot)
					return
	elif when.contains("hold:") or task["keys"] == ["H"]:
		for g in spears:
			if g.stance != "defensive":
				sim.order_defend(g)
	elif when == "!deploying":
		sim.start_battle()
	elif when in ["paused", "resumed"]:
		witness.paused = when == "paused"
		if when == "resumed":
			witness.did["resumed"] = true
	elif task["keys"] == ["G"]:
		for g in spears:
			sim.use_ability(g, "shield_wall")
	elif task["keys"][0] == "F":
		var foes := witness.foes()
		if foes.is_empty() or spears.is_empty():
			return
		for g in spears:
			var near: BattleGroup = null
			for f in foes:
				if near == null or f.centroid().distance_to(g.centroid()) < near.centroid().distance_to(g.centroid()):
					near = f
			if sim.use_ability(g, "charge", near):
				return
		sim.order_move(spears[0], foes[0].centroid())
	else:
		push_error("The pupil can't do \"%s\"" % task["text"])
