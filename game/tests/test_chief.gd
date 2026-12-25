extends TestCase
## The Chieftain, his edicts, fire and the end of the age (0.2.9), as pure rules.


func _village() -> CitySim:
	var c := CitySim.load_new()
	c.known.assign(c.techs.keys())
	c.buildings[0].kind = c.buildings[0].kind.duplicate()
	c.buildings[0].kind["stores"] = {"food": 1e5, "wood": 1e5, "stone": 1e5, "hides": 1e5}
	c.stock.merge({"food": 5000.0, "wood": 5000.0, "stone": 500.0, "hides": 500.0}, true)
	c.people = 40
	return c


func _place(c: CitySim, id: String, near: Vector2, done := true) -> CityBuilding:
	for r in range(0, 60, 2):
		for k in 16:
			var p := near + Vector2.from_angle(k * TAU / 16.0) * r
			if c.lot_at(id, p)["why"] == "":
				check_eq(c.place(id, p), "", "place " + id)
				if done:
					c.buildings[-1].built = 999.0
					c.refresh()
				return c.buildings[-1]
	check(false, "no room for " + id)
	return null


func test_edicts_one_at_a_time_each_with_its_price() -> void:
	var c := _village()
	var camp := _place(c, "gatherers", Vector2(80, -92))
	var food := float(c.makes(camp)["food"])
	var spirit := c.spirit()
	var wood := float(c.stock["wood"])
	check_eq(c.give_edict("great_hunt"), "", "given")
	check_eq(c.stock["wood"], wood - 40.0, "and paid for")
	check(is_equal_approx(float(c.makes(camp)["food"]), food * 1.4), "the camps bring more")
	check(c.edict_problem("all_hands").begins_with("One at a time"), "only one")
	c.run(241)
	check_eq(c.edict, "", "it runs out")
	check(is_equal_approx(float(c.makes(camp)["food"]) / c.spirit(), food / spirit), "and all is as before")
	check(c.edict_problem("all_hands").contains("rest"), "the people rest from orders")
	c.run(121)
	check_eq(c.give_edict("all_hands"), "", "then another")
	var h := _place(c, "hut", Vector2(36, -48), false)
	c.run(0.1)
	var one := h.built
	check(one > 0.0 and is_equal_approx(one, 0.1 * h.workers / h.crew() * c.pace(h) * 1.8), "houses go up faster (%.3f)" % one)
	c = _village()
	c.stock["food"] = 10.0
	check(c.give_edict("all_hands").begins_with("Needs 60 food"), "nobody works on an empty stomach")


func test_call_to_arms() -> void:
	var c := _village()
	var camp := _place(c, "war_camp", Vector2(36, -48))
	var most := int(c.people * 0.55 / 4.0) * 4
	check_eq(c.give_edict("call_to_arms"), "", "called")
	check_eq(c.train_cost("spear_warrior")["food"], 12.0, "half the price")
	check_eq(c.train(camp), "", "trains")
	check(is_equal_approx(camp.training, 15.0), "in half the time")
	check(c.moods().any(func(m: Array) -> bool: return m[0] == "Call to Arms" and m[1] < 0.0), "it weighs on them")
	c._muster("spear_warrior", most - 4)
	check(c.train_problem(camp, "slinger") != "Too few would be left to work", "and more may bear arms")


func test_the_chieftain_leads_a_band() -> void:
	var c := _village()
	c._muster("slinger", 4)
	c._muster("spear_warrior", 8)
	c.set_ability("chiefs_charge")
	c.raid = "arrived"
	var team: Array = c.encounter()["teams"][0]
	check(not team[0].has("chief") and team[1].get("chief", "") == "chiefs_charge", "with the spears")
	c.set_goes(false)
	check(c.encounter()["teams"][0].all(func(g: Dictionary) -> bool: return not g.has("chief")), "or he stays at home")
	c.set_goes(true)
	var people := c.people
	var r := c.raid_over(true, 10, {"slinger": 4, "spear_warrior": 6}, true)
	check(r["chief_fell"] and not c.chief["alive"], "he fell")
	check_eq(c.people, people - 2, "he was not one of the men counted")
	c.raid = "arrived"
	check(c.encounter()["teams"][0].all(func(g: Dictionary) -> bool: return not g.has("chief")), "and never comes again")
	var again := CitySave.from_dict(JSON.parse_string(JSON.stringify(CitySave.to_dict(c))))
	check(not again.chief["alive"], "a save remembers it")


func _battle(ability: String) -> BattleSim:
	var c := _village()
	c._muster("spear_warrior", 8)
	c._muster("slinger", 4)
	c.set_ability(ability)
	c.raid = "arrived"
	c.raids_past = 1
	var e := c.encounter()
	var setup := GameData.read_json("res://data/" + String(e["map_file"]))
	setup["teams"] = [{"groups": e["teams"][0]}, {"groups": e["teams"][1]}]
	var s := BattleSim.create(GameData.load_all(), setup)
	s.start_battle()
	return s


func test_what_he_does_in_a_battle() -> void:
	var s := _battle("war_cry")
	var g := s.groups_of(0)[0]
	check_eq(g.soldiers.size(), 9, "one more than the band has")
	check(s.chief != null and s.chief.max_hp > 200.0 and s.chief_leads(g), "he is among them, hard to kill")
	var v := s.abilities_of(g).filter(func(a: Dictionary) -> bool: return a["key"] == "V")
	check(v.size() == 1 and v[0]["id"] == "war_cry", "his ability on V")
	check_eq(s.can_use(s.groups_of(0)[1], "war_cry"), "Not available", "his band's alone")
	for x in s.groups_of(0):
		x.morale = 40.0
	check(s.use_ability(g, "war_cry"), "he roars")
	check(s.groups_of(0).all(func(x: BattleGroup) -> bool: return x.morale > 60.0 and x.cry_until > s.time), "everybody near takes heart")
	s.chief.hp = 1.0
	s._apply_damage(s.chief.pos + Vector2(0, -2), s.groups_of(1)[0], s.chief, 9999.0)
	for i in 40:
		if s.chief.alive:
			s._apply_damage(s.chief.pos + Vector2(0, -2), s.groups_of(1)[0], s.chief, 9999.0)
	check(not s.chief.alive and s.events.any(func(e: Dictionary) -> bool: return e["type"] == "chief_fell"), "he falls")
	check_eq(s.can_use(g, "war_cry"), "Not available", "and with him his cry")
	s = _battle("chiefs_charge")
	g = s.groups_of(0)[0]
	var foe := s.groups_of(1)[0]
	check(s.can_use(g, "chiefs_charge", foe).begins_with("Too far"), "not over the whole field")
	g.anchor = foe.anchor + Vector2(0, 27)
	for m in g.soldiers:
		m.pos += foe.anchor + Vector2(0, 27) - g.centroid()
	s.step(0.05)
	check_eq(s.can_use(g, "charge", foe).begins_with("Too far"), true, "too far for a common charge")
	check_eq(s.can_use(g, "chiefs_charge", foe), "", "but not for his (%.0f m)" % g.centroid().distance_to(foe.centroid()))
	check(s.use_ability(g, "chiefs_charge", foe) and g.charging, "and off they go")


func test_the_battle_counts_him_apart() -> void:
	## The scene hands back who lived without him.
	var c := _village()
	c._muster("spear_warrior", 8)
	c.raid = "arrived"
	var e := c.encounter()
	check_eq(int(e["teams"][0][0]["size"]), 8, "the band's own men")


func test_fire_and_water() -> void:
	var c := _village()
	var a := _place(c, "hut", Vector2(20, -48))
	c.set_fire(a)
	check_eq(c.problem(a), "On fire!", "it burns")
	c.run(20)
	check(a.fire > 0.35, "and grows")
	c.call_hands()
	check(c.bucket_men() > 0 and c.idle() == 0, "everybody to the water")
	c.run(35)
	check(a.fire == 0.0 and c.buildings.has(a) and c.bucket_men() == 0, "out, and back to work")
	c.set_fire(a)
	c.run(80)
	check(not c.buildings.has(a), "left alone it burns down")
	var well := _place(c, "well", Vector2(36, -48))
	var b := _place(c, "hut", well.at)
	c.set_fire(b)
	check(c.has_water(b), "a well is near")
	c.run(5)
	check(b.fire == 0.0 and c.buildings.has(b), "and it is soon out by itself")


func test_fire_leaps_between_close_houses() -> void:
	var c := _village()
	c.roads = CityRoads.new()
	c.map.tree_back.fill(INF)
	var at := Vector2(60, -30)
	for off: Vector2 in [Vector2.ZERO, Vector2(8, 0), Vector2(22, 0)]:
		check_eq(c.place("hut", at + off), "", "a hut")
		c.buildings[-1].built = 999.0
	var h: Array = c.buildings.slice(-3)
	check(c.gap(h[0], h[1]) < 3.0 and c.gap(h[1], h[2]) > 3.0, "two close, one apart (%.1f, %.1f)" % [c.gap(h[0], h[1]), c.gap(h[1], h[2])])
	c.set_fire(h[0])
	c.run(45)
	check(h[1].fire > 0.0 and h[2].fire == 0.0, "it leaps to the near one only")


func test_fires_begin_by_themselves_but_not_in_a_raid() -> void:
	var c := _village()
	for i in 8:
		_place(c, "hut", Vector2(36, -48))
	c.fire_due = 1001.0
	c.time = 1001.0
	c.raids_past = 1
	c.raid_ended = 700.0
	c.raid = "warning"
	c._burn(0.1)
	check(c.burning().is_empty(), "one trouble at a time")
	c.raid = "quiet"
	c.raid_ended = 1060.0
	c.time = 1070.0
	c._burn(0.1)
	check(c.burning().is_empty(), "nor right after one")
	c.time = 1300.0
	c._burn(0.1)
	check_eq(c.burning().size(), 1, "then one breaks out")
	check(c.burning()[0].kind["id"] != "chief_hut", "never in the Chieftain's own")


func test_the_last_battle_of_the_age() -> void:
	var c := CitySim.load_new()
	var site := c.sites.get_site("red_village")
	check(c.map.can_build(site["at"]), "it stands on dry land")
	c.scout.at = site["at"]
	c.scout.walk(0.1, c.fog)
	c._scout_step(0.1)
	check(not site["found"], "nobody finds it too soon")
	c._muster("spear_warrior", 4)
	check(c.attack_problem(site).contains("Copper Lore"), "nor marches on it")
	c.known.assign(c.techs.keys().filter(func(id: String) -> bool: return id != "copper_lore"))
	_place_fire(c)
	check_eq(c.study("copper_lore"), "", "the last thing to learn")
	c.people = 40
	c.stock["food"] = 400.0
	c.refresh()
	c.run(260)
	check("copper_lore" in c.known and site["found"], "then everybody knows where they live")
	check_eq(c.attack_problem(site), "", "and may march")
	check(c.site_encounter(site)["map_file"].contains("red_village"), "on ground of its own")
	var r := c.site_over(true, 4)
	check(r["ends_age"] and site["done"], "which ends the age")


func _place_fire(c: CitySim) -> void:
	c.stock["wood"] = 400.0
	_place(c, "elders_fire", Vector2(36, -48))
