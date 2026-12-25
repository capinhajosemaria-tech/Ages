extends SceneTree
## Plays the village by itself in a few plain ways and says how it went, to find where it gets stuck
## (José, 2026-12-25: "test it and see that there are no bottlenecks"). Headless, about a minute:
## -- [style, ...] [minutes=36] [log]      styles: steady, warlike, builder, careless
## It fights no battle: a raid is won when the warriors are at least 0.8 of the raiders, half as many die.

const STYLES := {
	"steady": {"plan": ["gatherers", "woodcutter", "hut", "gatherers", "hut", "war_camp", "hut", "quarry", "hut", "gatherers", "provision_shelter", "hut", "woodcutter", "hut", "gatherers", "hut", "hut"], "army": 0.3, "roads": true},
	"warlike": {"plan": ["gatherers", "woodcutter", "war_camp", "hut", "hut", "gatherers", "hut", "quarry", "hut", "gatherers", "hut", "hut"], "army": 0.5, "roads": true},
	"builder": {"plan": ["woodcutter", "gatherers", "hut", "hut", "gatherers", "woodcutter", "hut", "hut", "gatherers", "quarry", "provision_shelter", "hut", "hut", "gatherers", "war_camp", "hut", "hut"], "army": 0.15, "roads": true},
	"careless": {"plan": ["hut", "hut", "woodcutter", "gatherers", "hut", "war_camp", "gatherers", "hut", "quarry", "hut"], "army": 0.4, "roads": false},
}
const WOODS := [Vector2(80, -92), Vector2(100, -112), Vector2(14, -108), Vector2(-20, -110), Vector2(56, -120), Vector2(120, -80), Vector2(-60, -80), Vector2(110, -150)]

var _loud := false


func _initialize() -> void:
	var minutes := 36.0
	var names: Array = []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("minutes="):
			minutes = float(a.get_slice("=", 1))
		elif a == "log":
			_loud = true
		else:
			names.append(a)
	for n: String in names if not names.is_empty() else STYLES.keys():
		_play(n, STYLES[n], minutes)
	quit()


func _play(style: String, how: Dictionary, minutes: float) -> void:
	var c := CitySim.load_new()
	c.build_road(Vector2(62, -48.5), Vector2(101, -62))
	c.build_road(Vector2(101, -62), Vector2(80, -95))
	c.build_road(Vector2(14, -48.5), Vector2(14, -112))
	var todo: Array = (how["plan"] as Array).duplicate()
	var waits := {}
	var short := {}
	var idle := 0.0
	var hungry := 0.0
	var lost := {}
	var line := ""
	var story: Array = []
	var woods := 0
	while c.time < minutes * 60.0:
		if c.raid == "arrived":
			var foes := c.raiders()
			var men := c.warriors()
			var won := men >= foes * 0.8
			c.raid_over(won, int(men - foes * 0.5) if won else 0)
			story.append("%d:%02d %s: %d against %d, %s" % [int(c.time / 60.0), int(c.time) % 60, c.raid_report["id"], men, foes, "won" if won else "LOST"])
		c.run(1.0)
		for e in c.events:
			if e["type"] in ["left", "hunger"]:
				story.append("%d:%02d %s" % [int(c.time / 60.0), int(c.time) % 60, e.get("why", "the food ran out")])
		c.events.clear()
		idle += c.idle()
		hungry += float(c.stock["food"] <= 0.0)
		for g: String in CitySim.GOODS:
			lost[g] = lost.get(g, 0.0) + c.lost(g) / 60.0
		if c.time > 180.0 and c.scout.at.distance_to(c.map.centre) < 2.0 and not c.scout.moving:
			c.scout_to(Vector2(-45, -170))
		if todo.is_empty():
			if c.balance("food") < 4.0 and c.stock["food"] < 250.0 and not c.buildings.any(func(b: CityBuilding) -> bool: return not b.done()):
				todo = ["gatherers"]
			elif c.people > c.homes() - 3 and c.balance("food") > 10.0:
				todo = ["hut"]
		if not todo.is_empty():
			var id := String(todo[0])
			if not c.kinds.has(id) or (id == "quarry" and c.sites.deposits("stone").is_empty()):
				todo.pop_front()
				if c.kinds.has(id):
					todo.insert(mini(2, todo.size()), id)
			else:
				var lack := c.missing(c.kinds[id]["cost"])
				if lack != "":
					waits[id] = waits.get(id, 0.0) + 1.0
					short[lack.get_slice(" ", 2)] = short.get(lack.get_slice(" ", 2), 0.0) + 1.0
				else:
					var near := Vector2(40, -56)
					if c.kinds[id].has("trees"):
						near = WOODS[woods % WOODS.size()]
						woods += 1
					elif c.kinds[id].has("digs"):
						near = c.sites.deposits("stone")[0]["at"]
					if _put(c, id, near, how["roads"]):
						story.append("%d:%02d %s" % [int(c.time / 60.0), int(c.time) % 60, id])
					todo.pop_front()
		for b in c.buildings:
			if b.kind.has("trains") and c.warriors() + 4 <= c.people * float(how["army"]) and c.balance("food") > -14.0:
				c.train(b)
		if int(c.time) % 180 == 0:
			line += "\n  %2d min  %2d/%2d people %2d idle  morale %2d  food %3d (%+d)  wood %3d (%+d)  stone %3d (%+d)  hides %3d (%+.1f)  %d warriors" % [int(c.time / 60.0), c.people, c.homes(), c.idle(), c.morale,
				c.stock["food"], c.balance("food"), c.stock["wood"], c.balance("wood"), c.stock["stone"], c.balance("stone"), c.stock["hides"], c.balance("hides"), c.warriors()]
	print("=== ", style, line)
	print("  waited for goods (s): ", short, "   idle hands: %.1f on average   without food: %d s" % [idle / c.time, hungry], "   lost: ", lost.keys().map(func(g: String) -> String: return "%s %d" % [g, lost[g]]))
	if _loud:
		print("  ", "\n  ".join(story))
	else:
		print("  ", "\n  ".join(story.filter(func(s: String) -> bool: return " against " in s or "left" in s or "nothing" in s or "food ran" in s)))


func _put(c: CitySim, id: String, near: Vector2, road: bool) -> bool:
	for r in range(0, 60, 3):
		for k in 12:
			var p := near + Vector2.from_angle(k * TAU / 12.0) * r
			var lot := c.lot_at(id, p)
			if lot["why"] == "" and (lot["road"] or not road or c.kinds[id].has("digs")):
				return c.place(id, p) == ""
	return false
