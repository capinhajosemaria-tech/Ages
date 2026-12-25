class_name BattleWitness
extends RefCounted
## Tells a Guide what is true in a battle. Its words (":" goes before what they are about; a troop may be
## "any", and a number after it is how many groups are enough, all of them without one):
##  deploying  over  won            where the battle is
##  wave:2  beaten:2                the wave has come; whoever is left of it runs
##  picked:slinger  have:slinger    groups of yours that are picked; that are on the field
##  at:ford:slinger:1               they stand in this place of the map (its "zones")
##  hold:slinger  walled            on Hold; with the shields up
##  used:charge  ready:charge       an ability, since the last wave came; one that could be used now
##  stones  struck  near:9          stones fly at you; blows fall; foes on foot closer than 9 m
##  only:slinger                    no other foes are left on the field
##  wading  charged  idle  few      foes in the water; a foe runs at a loose line; a group looks on while
##                                  another fights; hardly anyone is left
##  paused  resumed  look:move|turn|zoom   what the player did with time and with the view

## So much of a group in a place counts as being there.
const THERE := 0.7

var sim: BattleSim
var zones: Dictionary
## What only the screen knows, kept up to date by whoever shows the battle.
var picked: Array[BattleGroup] = []
var paused := false
var did: Dictionary = {}

var _used: Dictionary = {}
var _stones_at := -99.0


func _init(battle: BattleSim, places: Dictionary) -> void:
	sim = battle
	zones = places


func heard(e: Dictionary) -> void:
	## Every event of the battle.
	match String(e["type"]):
		"ability":
			var g: BattleGroup = e["group"]
			if g.team == BattleSim.PLAYER and not (e["id"] == "shield_wall" and not g.shield_wall):
				_used[e["id"]] = true
		"shot":
			if e["team"] == BattleSim.ENEMY:
				_stones_at = sim.time
		"wave":
			if e["team"] == BattleSim.ENEMY:
				_used.clear()


func says(words: String) -> bool:
	var w := words.split(":")
	var about := w[1] if w.size() > 1 else ""
	match w[0]:
		"deploying":
			return sim.phase == "deploy"
		"over":
			return sim.result != ""
		"won":
			return sim.result == "victory"
		"wave":
			return sim.waves != null and sim.waves.has_come(int(about))
		"beaten":
			return sim.waves != null and sim.waves.beaten(sim, int(about))
		"picked":
			return picked.filter(func(g: BattleGroup) -> bool: return is_of(g, about)).size() >= (int(w[2]) if w.size() > 2 else 1)
		"have":
			return not mine(about).is_empty()
		"at":
			return _enough(mine(w[2] if w.size() > 2 else "any"), int(w[3]) if w.size() > 3 else 0, func(g: BattleGroup) -> bool: return stands_in(g, about))
		"hold":
			return _enough(mine(about), int(w[2]) if w.size() > 2 else 0, func(g: BattleGroup) -> bool: return g.stance == "defensive")
		"walled":
			return mine("any").any(func(g: BattleGroup) -> bool: return g.shield_wall)
		"used":
			return _used.has(about)
		"ready":
			return mine("any").any(func(g: BattleGroup) -> bool: return can_soon(g, about))
		"stones":
			return sim.time - _stones_at < 2.5
		"struck":
			return mine("any").any(func(g: BattleGroup) -> bool: return sim.time - g.last_contact < 1.0)
		"near":
			return _nearest() < float(about)
		"only":
			var there := foes()
			return not there.is_empty() and there.all(func(f: BattleGroup) -> bool: return is_of(f, about))
		"wading":
			return wading() != null
		"charged":
			return foes().any(func(f: BattleGroup) -> bool: return f.charging and _loose(f.target_group))
		"idle":
			return idle() != null
		"few":
			var men := 0
			for g in mine("any"):
				men += g.alive_count()
			return men <= 8
		"paused":
			return paused
		"resumed", "look":
			return did.has(about if about != "" else "resumed")
	push_error("BattleWitness: nothing is known of \"%s\"" % words)
	return false


# --- What it looks at (the lights on the field use these too) ---------------------

func mine(unit: String) -> Array[BattleGroup]:
	return sim.groups_of(BattleSim.PLAYER).filter(func(g: BattleGroup) -> bool: return g.on_field() and g.can_fight() and is_of(g, unit))


func foes() -> Array[BattleGroup]:
	return sim.groups_of(BattleSim.ENEMY).filter(func(g: BattleGroup) -> bool: return g.on_field() and g.order != "retreat")


func stands_in(g: BattleGroup, zone: String) -> bool:
	var there := 0
	for s in g.soldiers:
		if s.on_field() and inside(s.pos, zone):
			there += 1
	return there > 0 and there >= THERE * g.alive_count()


func inside(p: Vector2, zone: String) -> bool:
	var z: Dictionary = zones.get(zone, {})
	if z.is_empty():
		push_error("BattleWitness: no place called \"%s\"" % zone)
		return false
	var d := p - Vector2(z["x"], z["z"])
	return d.length() <= float(z["r"]) if z.has("r") else absf(d.x) <= float(z["w"]) * 0.5 and absf(d.y) <= float(z["d"]) * 0.5


func can_soon(g: BattleGroup, ability: String) -> bool:
	## Ready, whether or not a foe is in reach.
	var why := sim.can_use(g, ability)
	return why == "" or why == "Pick an enemy"


func wading() -> BattleGroup:
	## A band of foes on foot with a third of its men in the water of a ford.
	for f in foes():
		if f.is_ranged():
			continue
		var wet := 0
		for s in f.soldiers:
			if s.on_field() and sim.terrain.is_ford(s.pos):
				wet += 1
		if wet * 3 >= f.alive_count():
			return f
	return null


func idle() -> BattleGroup:
	## A band of yours on foot that looks on while another fights close by.
	var fighting := mine("any").any(func(g: BattleGroup) -> bool: return sim.time - g.last_contact < 1.0)
	if not fighting:
		return null
	for g in mine("any"):
		if not g.is_ranged() and sim.time - g.last_contact > 4.0 and g.order in ["hold", "guard"]:
			var foe := sim.nearest_foe(g)
			if foe != null and foe.centroid().distance_to(g.centroid()) < 25.0:
				return g
	return null


func _nearest() -> float:
	var best := INF
	for f in foes():
		if not f.is_ranged():
			for g in mine("any"):
				best = minf(best, f.centroid().distance_to(g.centroid()))
	return best


func _loose(g: BattleGroup) -> bool:
	## It neither holds nor fights nor runs at anyone itself.
	return g != null and g.stance != "defensive" and g.order != "attack" and sim.time - g.last_contact > 2.0


static func is_of(g: BattleGroup, unit: String) -> bool:
	return unit == "" or unit == "any" or String(g.unit.get("id", "")) == unit


static func _enough(groups: Array[BattleGroup], n: int, what: Callable) -> bool:
	## n of them, or every one (and there must be some).
	var yes := groups.filter(what).size()
	return yes >= n if n > 0 else yes > 0 and yes == groups.size()
