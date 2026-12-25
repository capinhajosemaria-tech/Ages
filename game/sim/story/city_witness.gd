class_name CityWitness
extends RefCounted
## Tells a Guide what is true in the village. Its words (":" goes before what they are about):
##  tool:road  picked:war_camp     what the player has in hand; the building whose panel is open
##  road:pines                     a road from the Chieftain's Hut leads to this place (the "places" of the lessons)
##  woods                          somewhere beside the roads there are trees enough for a Gatherers' Camp
##  has:hut  built:hut  rising:hut    one stands or is going up; one is finished; one is going up
##  can:hut  can:train             the stores can pay for it
##  knows:spears  asked:spears     the elders have learned it; they have, or are at it; unasked: they could
##                                 learn something and nobody has asked them
##  works:quarry  won:hunting_camp    see CityLore
##  scouting                       the scout is out, or has been
##  men:8                          so many warriors, those in training too
##  bands:1                        so many groups of warriors, those in training too
##  food:1.5                       at this pace the stores last less than so many minutes
##  cut_off  bare  crowded  idle:4    a house without a road; work without trees; every home is full while
##                                 there is food for more; so many have nothing to do
##  full:wood  gone:hides          the stores can hold no more of it; there is none left
##  sad:40                         the morale is under so much
##  stone                          a deposit is known where a quarry may stand
##  raid:warning                   how near the raiders are
##  fast  look:move|turn|zoom      what the player did with time and with the view

## What a camp among trees must find to be worth its wood, as a share of a full yield.
const WORTH := 0.7
## What counts beside the yield of a place: trees at its very door (within CLOSE m; more for one who fells
## them), another camp that works the same wood, and the way there (a metre).
const DOOR := 0.2
const DOOR_FELLS := 0.6
const CLOSE := 14.0
const SHARED := 0.8
const WAY := 0.0016

var sim: CitySim
var places: Dictionary
## What only the screen knows, kept up to date by whoever shows the village.
var tool := ""
var picked: CityBuilding
## Where the road in hand begins (Vector2), null when it has no beginning yet.
var from: Variant = null
var did: Dictionary = {}

var _roads := -1
var _joined: Dictionary = {}
var _lots: Dictionary = {}


func _init(village: CitySim, where: Dictionary) -> void:
	sim = village
	places = where


func says(words: String) -> bool:
	var about := words.get_slice(":", 1) if ":" in words else ""
	match words.get_slice(":", 0):
		"tool":
			return tool == about
		"picked":
			return picked != null and picked.kind["id"] == about
		"road":
			return leads_to(place(about), float((places[about] as Dictionary)["r"]))
		"woods":
			return float(best_lot("gatherers").get("yield", 0.0)) >= WORTH
		"has":
			return not of(about).is_empty()
		"built":
			return of(about).any(func(b: CityBuilding) -> bool: return b.done())
		"rising":
			return of(about).any(func(b: CityBuilding) -> bool: return not b.done())
		"can":
			return sim.missing(sim.train_cost("spear_warrior") if about == "train" else sim.kinds[about]["cost"]) == ""
		"knows":
			return about in sim.known
		"asked":
			return about in sim.known or sim.studying == about
		"unasked":
			return sim.studying == "" and not sim.can_study().is_empty()
		"works", "won":
			return sim.meets(words)
		"men":
			return sim.warriors() >= int(about)
		"scouting":
			return sim.scout.moving or sim.scout.at.distance_to(sim.map.centre) > 1.0
		"bands":
			return sim.groups.size() + sim.buildings.filter(func(b: CityBuilding) -> bool: return b.training > 0.0).size() >= int(about)
		"food":
			var less := -sim.balance("food")
			return less > 0.5 and float(sim.stock["food"]) < less * float(about)
		"cut_off":
			return sim.buildings.any(func(b: CityBuilding) -> bool: return b.done() and not b.linked)
		"bare":
			return sim.buildings.any(func(b: CityBuilding) -> bool: return b.done() and b.kind.has("trees") and b.woods < 0.25)
		"crowded":
			return sim.people >= sim.homes() and float(sim.stock["food"]) >= sim.people * float(sim.rules["food_per_person"]) * float(sim.rules["grow_food_minutes"])
		"burning":
			return sim.burning().any(func(b: CityBuilding) -> bool: return not sim.has_water(b)) and not sim.all_hands
		"orders":
			return sim.edict == "" and sim.edict_rest <= 0.0
		"idle":
			return sim.idle() >= int(about)
		"full":
			return sim.is_full(about)
		"gone":
			return float(sim.stock[about]) <= 0.0
		"sad":
			return sim.morale < float(about)
		"stone":
			return not sim.sites.deposits("stone").is_empty()
		"raid":
			return sim.raid == about
		"fast", "look":
			return did.has(about if about != "" else "fast")
	push_error("CityWitness: nothing is known of \"%s\"" % words)
	return false


# --- What it looks at (the lights in the village use these too) -------------------

func place(id: String) -> Vector2:
	return Vector2(places[id]["x"], places[id]["z"])


func of(kind: String) -> Array[CityBuilding]:
	return sim.buildings.filter(func(b: CityBuilding) -> bool: return b.kind["id"] == kind)


func leads_to(p: Vector2, reach: float) -> bool:
	## A road that begins at the Chieftain's Hut passes there.
	_look_again()
	for l: Vector2i in _joined:
		if Geometry2D.get_closest_point_to_segment(p, sim.roads.points[l.x], sim.roads.points[l.y]).distance_to(p) <= reach:
			return true
	return false


func next_stop(stops: PackedStringArray) -> String:
	## Where on a way from place to place the next click with the road in hand belongs. "" when it is all there.
	if tool != "road":
		return ""
	var at := 0
	while at < stops.size() and leads_to(place(stops[at]), float(places[stops[at]]["r"])):
		at += 1
	if at >= stops.size():
		return ""
	# A road in hand that hangs loose must first be joined to the others.
	return stops[at] if from != null and leads_to(from, 1.0) else stops[maxi(0, at - 1)]


func best_lot(id: String) -> Dictionary:
	## Where the Shaman would have such a building: {"at", "yield"}, beside a road that leads to the hut. One
	## that works among trees where many stand and no other camp takes them; the others close to the
	## Chieftain. {} when there is no room.
	_look_again()
	if _lots.has(id):
		return _lots[id]
	var kind: Dictionary = sim.kinds[id]
	var out := {}
	var best := -INF
	if kind.has("digs"):
		# Beside the deposit, on the side of the village.
		for s in sim.sites.deposits(kind["digs"]):
			for i in 16:
				var p := (s["at"] as Vector2) + Vector2.from_angle(i * TAU / 16.0) * 14.0
				var why := String(sim.lot_at(id, p)["why"])
				if why in ["", sim.missing(kind["cost"])] and _roomy(id, p) and -p.distance_to(sim.map.centre) > best:
					best = -p.distance_to(sim.map.centre)
					out = {"at": p, "yield": 1.0}
		return out
	var side := float(kind["size"][1]) * 0.5 + float(sim.rules["road_width"]) * 0.5 + float(sim.rules["lot_gap"])
	for l: Vector2i in _joined:
		var a := sim.roads.points[l.x]
		var b := sim.roads.points[l.y]
		var n := maxi(1, int(a.distance_to(b) / 4.0))
		for i in n + 1:
			for s: float in [-side, side]:
				var lot := sim.lot_at(id, a.lerp(b, float(i) / n) + (b - a).normalized().orthogonal() * s)
				if lot["why"] != "" and lot["why"] != sim.missing(kind["cost"]):
					continue
				var at: Vector2 = lot["at"]
				var score := -at.distance_to(sim.map.centre) * WAY
				var yields := 1.0
				if kind.has("trees"):
					yields = minf(1.0, sim.map.trees_near(at, float(kind["reach"])) / float(kind["trees"]))
					score += yields + (DOOR_FELLS if kind.get("fells", false) else DOOR) * minf(1.0, sim.map.trees_near(at, CLOSE) / 12.0)
					for x in sim.buildings:
						if x.kind.has("trees"):
							score -= SHARED * maxf(0.0, 1.0 - at.distance_to(x.at) / (float(kind["reach"]) + float(x.kind["reach"])))
				if score > best and _roomy(id, at):
					best = score
					out = {"at": at, "yield": yields}
	_lots[id] = out
	return out


func _look_again() -> void:
	## The roads are followed and the lots weighed only when something has been built or pulled down.
	if sim.layout == _roads:
		return
	_roads = sim.layout
	_lots.clear()
	_joined = sim.roads.reached_from(sim.buildings[0].door(), float(sim.rules["road_reach"]))


func _roomy(id: String, at: Vector2) -> bool:
	## There is room for it a step to every side too: a click never falls exactly on the ring.
	for off: Vector2 in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
		var why := String(sim.lot_at(id, at + off)["why"])
		if why != "" and why != sim.missing(sim.kinds[id]["cost"]):
			return false
	return true
