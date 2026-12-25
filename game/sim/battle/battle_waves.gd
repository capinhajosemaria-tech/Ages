class_name BattleWaves
extends RefCounted
## Men who come to the field while the battle is on, one wave after the other: enemies out of the woods, or
## friends from behind. Only a setup with "waves" has them; the enemies who are there from the start are
## wave 1. The battle can't be won while more enemies are on their way.
##
## A wave: {"team": 1 (0: friends), "groups": [{"unit", "size", "x", "z", ...} as in a map], "style": of the AI,
## "after": seconds since the last wave was beaten, or "follow": seconds since it came}.

var list: Array = []
## How many of them have come.
var came := 0
## The next one waits to be called (whoever teaches the battle has not finished). Those that follow
## close behind another come all the same.
var held := false
## Ids of the enemy groups of each wave; the first are those there from the start.
var groups: Array = []
var _wait := 0.0


static func of(sim: BattleSim, data: GameData, setup: Dictionary) -> BattleWaves:
	## Null for a battle without waves.
	var all: Array = setup.get("waves", [])
	if all.is_empty():
		return null
	var w := BattleWaves.new()
	for wave: Dictionary in all:
		var men: Array = []
		for g: Dictionary in wave["groups"]:
			var unit := sim._unit_record(data, String(g.get("era", setup.get("era", ""))), g["unit"])
			if unit.is_empty():
				push_error("BattleWaves: unknown unit %s" % g["unit"])
			else:
				men.append([unit, g])
		var rec := wave.duplicate()
		rec["men"] = men
		w.list.append(rec)
	w.groups.append(sim.groups_of(BattleSim.ENEMY).map(func(g: BattleGroup) -> int: return g.id))
	return w


func step(sim: BattleSim, dt: float) -> void:
	if came >= list.size():
		return
	var next: Dictionary = list[came]
	if next.has("follow"):
		_wait += dt
		if _wait >= float(next["follow"]):
			call_next(sim)
		return
	_wait = 0.0 if held or not all_beaten(sim) else _wait + dt
	if not held and _wait >= float(next.get("after", 5.0)):
		call_next(sim)


func call_next(sim: BattleSim) -> void:
	## The next wave comes now.
	if came >= list.size():
		return
	var wave: Dictionary = list[came]
	came += 1
	_wait = 0.0
	var team := int(wave.get("team", BattleSim.ENEMY))
	var new: Array[BattleGroup] = []
	for m: Array in wave["men"]:
		new.append(sim.muster(team, m[0], m[1], 8))
	groups.append(new.map(func(g: BattleGroup) -> int: return g.id) if team == BattleSim.ENEMY else [])
	if team == BattleSim.ENEMY and not wave.has("follow") and sim.ai != null and not new.is_empty():
		# A new army with a plan of its own; those who still run from the last one don't turn round for it.
		var was := sim.ai
		sim.ai = BattleAI.new(BattleSim.ENEMY)
		sim.ai.first_id = new[0].id
		sim.ai.posture = was.posture
		sim.ai.style = String(wave.get("style", was.style))
	sim.events.append({"type": "wave", "n": came + 1, "team": team, "groups": new})


func to_come(team: int) -> bool:
	for i in range(came, list.size()):
		if int(list[i].get("team", BattleSim.ENEMY)) == team:
			return true
	return false


func has_come(n: int) -> bool:
	## Waves are counted from 1, the enemies there from the start.
	return n <= came + 1


func beaten(sim: BattleSim, n: int) -> bool:
	## Wave n came, and whoever is left of it runs for his life.
	if n < 1 or not has_come(n):
		return false
	for id: int in groups[n - 1]:
		var g := sim.groups[id]
		if g.on_field() and g.alive_count() > 0 and g.order != "retreat":
			return false
	return true


func all_beaten(sim: BattleSim) -> bool:
	return range(1, groups.size() + 1).all(func(n: int) -> bool: return beaten(sim, n))
