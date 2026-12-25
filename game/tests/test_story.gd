extends TestCase
## The story's rules (0.2.5.9): waves of enemies, the Guide that teaches one thing at a time, what its
## witnesses see in a battle and in a village, and the lessons themselves, taken to the end by somebody
## who does only what they say.

const FORD := "res://data/common/maps/the_ford.json"
const LESSONS := ["res://data/common/story/ford.json", "res://data/common/story/village.json"]


class Ears extends Logger:
	## Hears the errors the engine reports.
	var heard: Array[String] = []

	func _log_error(_function: String, _file: String, _line: int, code: String, rationale: String, _editor: bool, type: int, _back: Array[ScriptBacktrace]) -> void:
		if type != ERROR_TYPE_WARNING:
			heard.append(rationale if rationale != "" else code)


func _ford(waves: Array) -> BattleSim:
	## The field of the ford with 4 of ours far behind and 3 foes, and these waves.
	var setup := GameData.read_json(FORD)
	setup["teams"] = [{"groups": [{"unit": "spear_warrior", "size": 4, "x": 0, "z": 30}]},
		{"groups": [{"unit": "spear_warrior", "size": 3, "x": 0, "z": -34}]}]
	setup["waves"] = waves
	return BattleSim.create(GameData.load_all(), setup)


# --- Waves ------------------------------------------------------------------------

func test_waves_come_when_the_last_is_beaten() -> void:
	var men := [{"unit": "spear_warrior", "size": 5, "x": 0, "z": -36}]
	var sim := _ford([{"after": 4, "groups": men}, {"after": 2, "team": 0, "groups": [{"unit": "slinger", "size": 6, "x": 0, "z": 38}]}, {"follow": 3, "groups": men}])
	var w := sim.waves
	sim.start_battle()
	sim.run(6)
	check(w.has_come(1) and not w.has_come(2), "only those who were there")
	check(not w.beaten(sim, 1), "who still stand")
	sim.order_retreat(sim.groups[1])
	check(w.beaten(sim, 1), "one who runs for his life is beaten")
	sim.run(3)
	check_eq(w.came, 0, "a breath before the next")
	w.held = true
	sim.run(6)
	check_eq(w.came, 0, "held back, it waits")
	w.held = false
	sim.run(5)
	check_eq(w.came, 1, "then it comes")
	check_eq(sim.groups_of(BattleSim.ENEMY).size(), 2, "with a new band")
	check_eq(sim.result, "", "and the battle is not won while more are on their way")
	w.call_next(sim)
	check_eq(sim.groups_of(BattleSim.PLAYER).size(), 2, "friends come too")
	w.held = true
	sim.run(4)
	check_eq(w.came, 3, "one that follows another waits for nobody")
	check(not w.to_come(BattleSim.ENEMY), "and that was the last")
	check_eq(sim.waves.groups.size(), 4, "each wave knows its bands")
	check_eq(BattleSim.create(GameData.load_all(), GameData.read_json("res://data/common/test_battle.json")).waves, null, "a common battle has none")


func test_a_new_wave_does_not_turn_the_last_one_round() -> void:
	## Those who still run from the last wave are no part of the new army.
	var sim := _ford([{"after": 1, "groups": [{"unit": "spear_warrior", "size": 6, "x": 6, "z": -36}]}])
	sim.start_battle()
	sim.order_retreat(sim.groups[1])
	sim.waves.call_next(sim)
	var new := sim.groups_of(BattleSim.ENEMY)[-1]
	check_eq(sim.ai.first_id, new.id, "the new army begins with the new band")
	sim.run(3)
	check_eq(sim.groups[1].order, "retreat", "the old one runs on")
	check(new.order != "hold", "the new one comes (%s)" % new.order)


# --- The Guide ----------------------------------------------------------------------

func _guide(steps: Array, truth: Dictionary, tips := [], again := false) -> Guide:
	return Guide.new({"steps": steps, "tips": tips}, func(w: String) -> bool: return truth.get(w, false), again)


func test_guide_goes_step_by_step() -> void:
	var truth := {}
	var g := _guide([
		{"id": "a", "say": "A", "tasks": [{"when": "x", "text": "x"}, {"when": "y&!z", "text": "y"}], "hint": "Help", "patience": 5},
		{"id": "known", "say": "K", "tasks": [{"when": "x", "text": "x"}]},
		{"id": "never", "say": "N", "only": "nothing"},
		{"id": "later", "say": "L", "when": "sign", "time": 2},
		{"id": "b", "say": "B", "tasks": [{"when": "no", "text": "no"}], "gives_up": 8}], truth)
	g.step(0.1)
	check_eq(g.step_id(), "a", "the first step")
	check_eq(g.lessons(), Vector2i(0, 3), "one of three with something to do")
	check_eq(g.hint(), "", "no help yet")
	g.step(6.0)
	check_eq(g.hint(), "Help", "help for who does not get on")
	truth["x"] = true
	g.step(0.1)
	check_eq(g.ticked(), [true, false] as Array[bool], "one of two done")
	check_eq(g.hint(), "", "getting on: the help can wait")
	truth["y"] = true
	truth["z"] = true
	g.step(0.1)
	check(not g.praising(), "y, but z too: not yet")
	truth["z"] = false
	g.step(0.1)
	check(g.praising(), "all done, the ticks are shown")
	check_eq(g.pointer(), {}, "and nothing is pointed at")
	g.step(Guide.PRAISE + 0.1)
	check_eq(g.step_id(), "later", "what he knows already and what does not apply are left out")
	check_eq(g.now(), {}, "she waits for the sign")
	truth["sign"] = true
	g.step(0.1)
	check_eq(g.now().get("id"), "later", "there it is")
	g.step(2.1)
	g.step(0.1)
	check_eq(g.step_id(), "b", "read, and on")
	g.step(5.0, false)
	g.step(5.0)
	check_eq(g.step_id(), "b", "a game that stands still does not count")
	g.step(4.0)
	check(g.finished(), "nobody is stuck for ever")


func test_guide_can_be_waved_on_and_drops_what_is_past() -> void:
	var truth := {}
	var g := _guide([{"id": "a", "say": "A", "tasks": [{"when": "no", "text": ""}]}, {"id": "b", "say": "B", "drop": "past", "calls": 2, "tasks": [{"when": "no", "text": ""}]}, {"id": "c", "say": "C", "first": true}, {"id": "d", "say": "D", "again": true}], truth)
	g.step(0.1)
	g.pass_on()
	check_eq(g.step_id(), "b", "Skip leads on")
	check_eq(g.called, 2, "and calls the wave this step is about")
	truth["past"] = true
	g.step(0.1)
	check_eq(g.step_id(), "c", "there is nothing left to teach there")
	g.pass_on()
	check(g.finished(), "what is only for the second time is left out the first")
	g = _guide([{"id": "c", "say": "C", "first": true}, {"id": "d", "say": "D", "again": true}], {}, [], true)
	g.step(0.1)
	check_eq(g.step_id(), "d", "and the other way round")


func test_guide_points_at_one_thing_at_a_time() -> void:
	var truth := {}
	var g := _guide([{"id": "a", "say": "A", "glow": ["all"], "tasks": [{"when": "x", "text": "", "glow": ["first"]}, {"when": "y", "text": "", "marks": ["there"]}]}], truth)
	g.step(0.1)
	check_eq(g.pointer().get("glow"), ["first"], "the first task's own light")
	truth["x"] = true
	g.step(0.1)
	check_eq(g.pointer().get("marks"), ["there"], "then the second's")


func test_tips_speak_when_something_goes_wrong() -> void:
	var truth := {}
	var g := _guide([{"id": "a", "say": "A", "time": 2}], truth, [{"id": "grave", "say": "!", "when": "fire", "times": 1, "after": 0.5, "stay": 4}, {"id": "small", "say": "?", "when": "rain", "times": 2, "after": 0.5, "stay": 4, "until": "dry"}])
	truth["rain"] = true
	for i in 8:
		g.step(0.2)
	check_eq(g.now().get("id"), "a", "not while a lesson speaks")
	for i in 8:
		g.step(0.2)
	check_eq(g.now().get("id"), "small", "after it, when it has been true for a while")
	truth["fire"] = true
	for i in 4:
		g.step(0.2)
	check_eq(g.now().get("id"), "grave", "what matters more takes its place")
	g.pass_on()
	check_eq(g.now(), {}, "waved away")
	for i in 20:
		g.step(0.2)
	check_eq(g.now(), {}, "a rest between two tips")
	for i in 8:
		g.step(0.2)
	check_eq(g.now().get("id"), "small", "the grave one only once")
	truth["dry"] = true
	g.step(0.2)
	check_eq(g.now(), {}, "gone when it is dealt with")


# --- The lessons -------------------------------------------------------------------------

func _words(condition: String) -> Array[String]:
	var out: Array[String] = []
	for either in condition.split("|"):
		for w in either.split("&"):
			out.append(w.strip_edges().trim_prefix("!"))
	return out


func test_every_word_of_the_lessons_is_known() -> void:
	## Conditions, lights, places, keys: a slip in the data would leave a step without its light or its end.
	var ears := Ears.new()
	OS.add_logger(ears)
	var setup := GameData.read_json(FORD)
	var battle := BattleWitness.new(BattleSim.create(GameData.load_all(), setup), setup["zones"])
	for path: String in LESSONS:
		var d: Dictionary = GameData.read_json(path)
		var village: bool = d.has("places")
		var witness: RefCounted = CityWitness.new(CitySim.load_new(), d["places"]) if village else battle
		var ids := {}
		for s: Dictionary in (d["steps"] as Array) + (d["tips"] as Array):
			var where := "%s, %s" % [path.get_file(), s["id"]]
			check(not ids.has(s["id"]) or s.has("stay"), where + ": this name is taken")
			ids[s["id"]] = true
			var said := String(s["say"]).replace("**", "")
			check(said.length() <= 118, "%s: too long to read in a fight (%d letters)" % [where, said.length()])
			check_eq(String(s["say"]).count("**") % 2, 0, where + ": the stars come in pairs")
			check(s.has("stay") or s.has("tasks") or s.has("time"), where + ": it has an end")
			for key: String in ["when", "until", "only", "drop"]:
				if s.has(key):
					for w in _words(s[key]):
						witness.call("says", w)
			var lights: Array = s.get("glow", []) + s.get("marks", [])
			for t: Dictionary in s.get("tasks", []):
				check(String(t["text"]).replace("**", "").length() <= 42, "%s: \"%s\" is too long" % [where, t["text"]])
				if not s.has("stay"):
					for w in _words(t["when"]):
						witness.call("says", w)
				for k: String in t.get("keys", []):
					check(k in ["Click", "Wheel"] or OS.find_keycode_from_string(k) != KEY_NONE, "%s: no key \"%s\"" % [where, k])
				lights += t.get("glow", []) + t.get("marks", [])
			for l: String in lights:
				var kind := l.get_slice(":", 0)
				if village:
					check(kind in ["tool", "speed", "train", "fire", "way", "lot", "house", "mist"], "%s: nothing lights \"%s\"" % [where, l])
					for place: String in l.split(":").slice(1) if kind in ["way", "mist"] else []:
						check(d["places"].has(place), "%s: no place \"%s\"" % [where, place])
				else:
					check(kind in ["group", "loose", "away", "ready", "idle", "foe", "order", "ability", "speed", "start"] or setup["zones"].has(l), "%s: nothing lights \"%s\"" % [where, l])
	OS.remove_logger(ears)
	check(ears.heard.is_empty(), "; ".join(ears.heard))


func test_the_tale_has_its_paintings() -> void:
	var tale: Dictionary = GameData.read_json("res://data/common/story/tale.json")["chapters"]
	for part: String in ["flight", "landing"]:
		check((tale[part]["panels"] as Array).size() in range(2, 5), part + ": a few paintings")
		for p: Dictionary in tale[part]["panels"]:
			check(ResourceLoader.exists("res://assets/ui/story/%s.jpg" % p["picture"]), "the painting " + String(p["picture"]))
			for key: String in ["say", "lost"]:
				check(String(p.get(key, "")).replace("**", "").length() < 150, "%s: two lines at most (%s)" % [part, p.get(key, "")])


func test_who_listens_holds_the_ford_and_who_looks_on_does_not() -> void:
	var good := Pupil.at_the_ford(3)
	check_eq(good.play(), "victory", "he did what the card said (%s)" % [good.log])
	check(good.sim.losses[0] <= 20, "without losing too many (%d of 32)" % good.sim.losses[0])
	var lazy := Pupil.at_the_ford(3)
	lazy.asleep = true
	check_eq(lazy.play(), "defeat", "nobody holds a ford by looking on")


# --- The village ---------------------------------------------------------------------------

func _village() -> CityWitness:
	return CityWitness.new(CitySim.load_new(), GameData.read_json(LESSONS[1])["places"])


func test_a_road_is_led_from_ring_to_ring() -> void:
	var w := _village()
	var way := PackedStringArray(["shore", "bend", "pines"])
	check_eq(w.next_stop(way), "", "no ring without the road in hand")
	w.tool = "road"
	check_eq(w.next_stop(way), "shore", "it begins at the end of the first road")
	w.from = Vector2(20, -80)
	check_eq(w.next_stop(way), "shore", "one that hangs loose must be joined first")
	w.from = w.place("shore")
	check_eq(w.next_stop(way), "bend", "then on")
	check_eq(w.sim.build_road(w.place("shore"), w.place("bend")), "", "the first stretch can be laid")
	check(w.says("road:bend") and not w.says("road:pines"), "it is seen")
	w.from = null
	check_eq(w.next_stop(way), "bend", "who put it down goes on from there")
	w.from = w.place("bend")
	check_eq(w.next_stop(way), "pines", "to the last")
	check_eq(w.sim.build_road(w.place("bend"), w.place("pines")), "", "the second stretch too")
	check_eq(w.next_stop(way), "", "done")
	check(w.says("woods"), "and there is work for gatherers beside it")


func test_the_best_lots_are_good_ones() -> void:
	var w := _village()
	check(not w.says("woods"), "nothing for gatherers beside the first road")
	w.sim.build_road(w.place("shore"), w.place("bend"))
	w.sim.build_road(w.place("bend"), w.place("pines"))
	var at := {}
	w.sim.known.assign(w.sim.techs.keys())
	for id: String in ["gatherers", "woodcutter", "hut", "war_camp"]:
		var lot := w.best_lot(id)
		for off: Vector2 in [Vector2(0.4, 0), Vector2(0, -0.4), Vector2(-0.4, 0.4)]:
			check_eq(w.sim.lot_at(id, (lot["at"] as Vector2) + off)["why"], "", "%s: a click a little beside the ring builds it too" % id)
		check(not lot.is_empty() and w.sim.place(id, lot["at"]) == "", "%s: a click in the ring builds it" % id)
		check(float(lot["yield"]) >= 0.95, "%s: at its best there (%s)" % [id, lot])
		at[id] = lot["at"]
	check((at["gatherers"] as Vector2).distance_to(at["woodcutter"]) > 25.0, "the woodcutter keeps away from the gatherers")
	check((at["hut"] as Vector2).distance_to(w.sim.map.centre) < 20.0, "the hut stands near the Chieftain")
	w.sim.stock["wood"] = 0.0
	check(not w.best_lot("hut").is_empty(), "short of wood it still knows where")
	w.sim.run(20)
	check(w.says("built:gatherers") and not w.says("rising:gatherers") and not w.says("cut_off"), "it sees what stands")


func test_the_scout_is_sent_to_a_find() -> void:
	var w := _village()
	check(not w.sim.fog.seen(w.place("mist")), "the ring lies in the mist")
	check_eq(w.sim.scout_to(w.place("mist")), "", "he can walk there")
	check(w.says("scouting"), "he is on his way")
	w.sim.run(40)
	check(w.sim.sites.list.any(func(s: Dictionary) -> bool: return s["found"]), "and the first walk finds something")


func test_the_lessons_make_a_village() -> void:
	## A slow reader who does only what the card says: everything is there in time for the raid, nobody starved.
	var w := _village()
	var g := Guide.new(GameData.read_json(LESSONS[1]), w.says)
	var sim := w.sim
	var hungry := false
	var seen: Array[String] = []
	var wait := 8.0
	while not g.finished() and sim.time < 860.0:
		g.step(0.5)
		sim.run(0.5)
		hungry = hungry or sim.events.any(func(e: Dictionary) -> bool: return e["type"] == "hunger")
		sim.events.clear()
		var s := g.now()
		if s.is_empty() or g.praising():
			continue
		if not s["id"] in seen:
			seen.append(s["id"])
			wait = 8.0
		wait -= 0.5
		if wait > 0.0 or not s.has("tasks"):
			continue
		wait = 4.0
		var i := g.ticked().find(false)
		if i >= 0 and i < (s["tasks"] as Array).size():
			_do(w, String(s["tasks"][i]["when"]))
	check(g.finished(), "all of it by %d s (%s)" % [int(sim.time), seen])
	check(sim.time < 780.0, "well before the raid (%d s)" % int(sim.time))
	check(not hungry, "nobody went hungry")
	for id: String in ["gatherers", "woodcutter", "hut", "elders_fire", "quarry", "war_camp"]:
		check(w.says("built:" + id), "a %s stands" % id)
	check(w.says("bands:1"), "and there are warriors")
	check(sim.balance("food") > -6.0, "the food lasts (%d a minute)" % int(sim.balance("food")))
	for id: String in ["land", "road", "gatherers", "woodcutter", "faster", "hut", "scout", "elders", "stone", "stone_working", "quarry", "spears", "war_camp", "train", "yours"]:
		check(id in seen, "he read \"%s\"" % id)
	# Opened again from a save, only what is still to be done is taught.
	var fresh := CityWitness.new(sim, w.places)
	var later := Guide.new(GameData.read_json(LESSONS[1]), fresh.says, true)
	later.step(0.1)
	check(later.finished(), "he knows all of it by now (%s)" % later.step_id())


func _do(w: CityWitness, when: String) -> void:
	var what := when.get_slice("|", 0)
	var id := what.get_slice(":", 1)
	match what.get_slice(":", 0):
		"look":
			w.did[id] = true
		"fast":
			w.did["fast"] = true
		"tool":
			w.tool = id
		"road":
			var stop := w.next_stop(PackedStringArray(["shore", "bend", "pines"]))
			if w.from != null:
				check_eq(w.sim.build_road(w.from, w.place(stop)), "", "a road to " + stop)
			w.from = w.place(stop)
		"has":
			check_eq(w.sim.place(id, w.best_lot(id)["at"]), "", "a place for " + id)
		"stone":
			w.sim.scout_to(w.place("rock"))
		"asked":
			check_eq(w.sim.study(id), "", "the elders turn to " + id)
		"scouting":
			check_eq(w.sim.scout_to(w.place("mist")), "", "the scout goes")
		"picked":
			w.picked = w.of(id)[0]
		"bands":
			check_eq(w.sim.train(w.of("war_camp")[0]), "", "they train")


func test_tips_of_the_village_tell_the_truth() -> void:
	var w := _village()
	var sim := w.sim
	check(not w.says("food:1.5"), "food for five minutes")
	sim.stock["food"] = 20.0
	check(w.says("food:1.5"), "food for less than a minute")
	check(w.says("idle:4") and not w.says("cut_off") and not w.says("bare"), "eight people without work")
	sim.stock.merge({"food": 500.0, "wood": 900.0}, true)
	check(w.says("crowded"), "every home is full")
	sim.roads.add(Vector2(10, -100), Vector2(40, -100))
	check_eq(sim.place("hut", Vector2(25, -94)), "", "a hut by a road of its own")
	sim.run(30)
	check(w.says("cut_off"), "no road leads there from the Chieftain")
	sim.stock.merge({"food": 100.0, "wood": 100.0, "stone": 50.0}, true)
	sim.raid = "warning"
	check(w.says("raid:warning") and not w.says("bands:1") and w.says("can:train"), "the raiders come and nobody is trained")
