class_name CityState
extends RefCounted
## What the village is: people, stores, buildings, roads, warriors. The first layer of its rules, which
## build on one another, each knowing only those before it: CityState, CityBuild (roads and houses),
## CityWork (hands and goods), CityLife (morale and families), CityArmy (warriors), CityRaids, CityLore
## (what the elders learn), CityChief (the Chieftain and his edicts), CityFire, CitySim (the front door).

const GOODS := ["food", "wood", "stone", "hides"]
## Metres known round the village at the start, and round each building as it is raised.
const START_KNOWN := 130.0
const BUILDING_KNOWN := 70.0

var rules: Dictionary = {}
var kinds: Dictionary = {}
## What the elders can learn in this age, by id (tech.json), what they know, what they think about now
## and the seconds they have given to each.
var techs: Dictionary = {}
var known: Array[String] = []
var studying := ""
var studied: Dictionary = {}
## Building or troop -> what must be known first.
var _keys: Dictionary = {}
## The Chieftain: he lives, he goes along to battles, and the ability he brings (abilities.json).
var chief := {"alive": true, "goes": true, "ability": "war_cry"}
## The edict in force (edicts.json; "" none), the seconds it still holds, and those until he may give another.
var edicts: Dictionary = {}
var edict := ""
var edict_left := 0.0
var edict_rest := 0.0
var map: CityMap
## What the player has seen of the map.
var fog: CityFog
## The scout, and the places he finds in the unknown land.
var scout := CityScout.new()
var sites := CitySites.new()
## The camp's id while our warriors are out fighting it ("" when none).
var attacking := ""
var roads := CityRoads.new()
var buildings: Array[CityBuilding] = []
## Seconds of village life so far.
var time := 0.0
var people := 0
var stock := {"food": 0.0, "wood": 0.0, "stone": 0.0, "hides": 0.0}
## Groups of warriors: {"id", "unit", "size"}. They count among the people but do no other work.
var groups: Array[Dictionary] = []
## 0 (they want to leave) .. 100. Above half new families come; it also sets how well people work.
var morale := 60.0
## What battles won and lost do to it, wearing off with time.
var cheer := 0.0
## The next raid: "quiet", "rumour", "warning" or "arrived" (waiting for the battle).
var raid := "quiet"
## What the raid's end did, for the village to show: see raid_over.
var raid_report := {}
## How many raids there have been, and when (village time) the last one ended.
var raids_past := 0
var raid_ended := 0.0
## Things that happened, for the scene: {type, ...}. The scene clears them.
var events: Array[Dictionary] = []
## Trees felled or grown, or roads and houses changed, since the scene last looked.
var trees_changed := false
## Goes up when a road or a house comes, goes, turns or is finished: whoever draws them looks again.
var layout := 0
## Everybody is called to the water while something burns.
var all_hands := false
## Village time of the next fire that breaks out by itself.
var fire_due := 0.0
var _next_id := 1
var _grow := 0.0
var _hunger := 0.0
var _gloom := 0.0
var _slow := 0.0


func _r(key: String) -> float:
	return float(rules[key])


func ruled(what: String) -> float:
	## How many times as much the edict in force makes of something; 1 without one.
	return 1.0 if edict == "" else float(edicts[edict].get(what, 1.0))


func opened(what: String) -> bool:
	## The village knows how to build it, or to train it.
	return not _keys.has(what) or String(_keys[what]) in known


func missing(cost: Dictionary) -> String:
	## "" when the village can pay, else what it lacks.
	for g: String in cost:
		if stock[g] < float(cost[g]):
			return "Needs %d %s (you have %d)" % [int(cost[g]), g, int(stock[g])]
	return ""


func _pay(cost: Dictionary, times := 1.0) -> void:
	for g: String in cost:
		stock[g] -= float(cost[g]) * times


func homes() -> int:
	var n := 0
	for b in buildings:
		if b.done():
			n += int(b.kind.get("houses", 0))
	return n


func warriors() -> int:
	var n := 0
	for g in groups:
		n += int(g["size"])
	for b in buildings:
		if b.training > 0.0:
			n += int(_r("recruits"))
	return n


func bucket_men() -> int:
	## Those who carry water: everybody who bears no arms, once they are called to a fire.
	return people - warriors() if all_hands and buildings.any(func(b: CityBuilding) -> bool: return b.fire > 0.0) else 0


func idle() -> int:
	var n := people - warriors() - bucket_men()
	for b in buildings:
		n -= b.workers
	return maxi(0, n)


func limit(good: String) -> float:
	## How much of it the stores hold.
	var n := 0.0
	for b in buildings:
		if b.done():
			n += float((b.kind.get("stores", {}) as Dictionary).get(good, 0.0))
	return n


func gain(goods: Dictionary) -> void:
	## Goods that come in all at once (treasure, loot). What the stores can't hold is lost.
	for g: String in goods:
		stock[g] = clampf(stock[g] + float(goods[g]), 0.0, maxf(stock[g], limit(g)))
