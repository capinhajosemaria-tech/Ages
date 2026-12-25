class_name CityState
extends RefCounted
## What the village is: people, stores, buildings, roads, warriors. The first layer of its rules, which
## build on one another, each knowing only those before it: CityState, CityBuild (roads and houses),
## CityWork (hands, goods, families), CityArmy (warriors and raids), CitySim (the front door).

const GOODS := ["food", "wood"]
## Metres known round the village at the start, and round each building as it is raised.
const START_KNOWN := 130.0
const BUILDING_KNOWN := 70.0

var rules: Dictionary = {}
var kinds: Dictionary = {}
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
var stock := {"food": 0.0, "wood": 0.0}
## Groups of warriors: {"id", "unit", "size"}. They count among the people but do no other work.
var groups: Array[Dictionary] = []
## "quiet", "rumour", "warning", "arrived" (waiting for the battle) or "over".
var raid := "quiet"
## What the raid's end did, for the village to show: see raid_over.
var raid_report := {}
## Things that happened, for the scene: {type, ...}. The scene clears them.
var events: Array[Dictionary] = []
## Trees felled or grown, or roads and houses changed, since the scene last looked.
var trees_changed := false
## Goes up when a road or a house comes, goes, turns or is finished: whoever draws them looks again.
var layout := 0
var _next_id := 1
var _grow := 0.0
var _hunger := 0.0
var _slow := 0.0


func _r(key: String) -> float:
	return float(rules[key])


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
			n += int(_r("group_size"))
	return n


func idle() -> int:
	var n := people - warriors()
	for b in buildings:
		n -= b.workers
	return maxi(0, n)
