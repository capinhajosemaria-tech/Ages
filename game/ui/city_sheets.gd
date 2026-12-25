class_name CitySheets
extends RefCounted
## The words and buttons of the village's sheets. CityHud shows them; what a button does is handed in.


static func welcome() -> CitySheet:
	var s := CitySheet.make("A new shore", "Your people have landed. Draw a road from the Chieftain's Hut to the woods, then build a Gatherers' Camp and a Woodcutter among the trees. Huts bring more people. The elders think at a fire of their own: first how to break stone, then how to make spears.")
	s.words("You may not be alone here.", 20, HudArt.INK_SOFT)
	s.button("Begin", "", func() -> void: pass)
	return s


static func start_again(yes: Callable) -> CitySheet:
	var s := CitySheet.make("Start again?", "A new village begins on the empty shore. This one is lost, unless you saved it.")
	s.button("Keep this village", "", func() -> void: pass)
	s.button("Start again", "", yes)
	return s


static func raid(sim: CitySim, on: Callable) -> CitySheet:
	# Those still in training don't fight.
	var men := 0
	for g in sim.groups:
		men += int(g["size"])
	var foes := sim.raiders()
	var s: CitySheet
	if sim.groups.is_empty():
		s = CitySheet.make("The raiders are here", "%d raiders walk in, and there are no warriors to stop them. The people hide in the woods." % foes)
		s.button("Let them pass", "", on)
	else:
		s = CitySheet.make("The raiders are here", "They come over the fields, and your warriors take up their weapons. The village waits for the outcome.")
		s.figures([[str(men), "Your warriors", CityHud.BLUE], [str(foes), "Raiders", CityHud.RED]])
		s.button("Lead the defence", "To the battle", on)
	s.can_close = false
	return s


static func camp(sim: CitySim, site: Dictionary, march: Callable) -> CitySheet:
	## Before the march: who waits there, who would go, and what there is to win.
	var foes := 0
	for g: Dictionary in site["groups"]:
		foes += int(g["size"])
	var men := 0
	for g in sim.groups:
		men += int(g["size"])
	var why := sim.attack_problem(site)
	var s := CitySheet.make(site["name"], String(site.get("words", "They guard a deposit of stone.")) + " The village waits while your warriors are away.", "", String(site.get("picture", "")))
	s.figures([[str(men), "Your warriors", CityHud.BLUE if men > 0 else CityHud.RED], [str(foes), String(site.get("foes", "Bandits")), CityHud.RED]])
	s.words("To win: %s." % goods(site["loot"]), 19, HudArt.INK_SOFT)
	if why != "":
		s.words(why + ".", 20, CityHud.RED)
		s.button("Not now", "", func() -> void: pass)
	else:
		s.button("March on them" if site.has("foes") else "March on the camp", "To the battle", march)
		s.button("Not now", "", func() -> void: pass)
	return s


static func camp_report(r: Dictionary, then := Callable()) -> CitySheet:
	## then: what the button leads to, the village when empty.
	var won := bool(r["won"])
	var s := CitySheet.make(("The camp is cleared" if not r.get("ends_age", false) else "The shore is ours") if won else "Beaten back", "", "hud2/banner_victory" if won else "hud2/banner_defeat")
	s.figures(_figures(r))
	s.words(String(r.get("after", "The stone it guarded is yours: a Quarry can stand there now.")) if won else "They still hold their ground. Train more warriors and try again.", 19, HudArt.INK_SOFT)
	_mourn(s, r)
	if then.is_valid():
		s.button("The Shaman speaks", "", then)
		s.can_close = false
		return s
	s.button("Back to work", "", func() -> void: pass)
	return s


static func _mourn(s: CitySheet, r: Dictionary) -> void:
	if r.get("chief_fell", false):
		s.words("The Chieftain fell among his men. There will never be another like him.", 20, CityHud.RED)


static func raid_report(r: Dictionary) -> CitySheet:
	var won := bool(r["won"])
	var s := CitySheet.make("The village stands!" if won else "Plundered", "", "hud2/banner_victory" if won else "hud2/banner_defeat")
	var list := _figures(r)
	if not list.is_empty():
		s.figures(list)
	if r["burned"] != "":
		s.words("The raiders burned down a hut.")
	s.words(_after(String(r.get("id", "")), won), 19, HudArt.INK_SOFT)
	_mourn(s, r)
	s.button("Back to work", "", func() -> void: pass)
	return s


static func _after(id: String, won: bool) -> String:
	## What a raid means for the days to come.
	match id:
		"scouts":
			return "They were only sent to look. The rest of them will have heard by now: in a while they come in earnest." if won \
				else "They were only sent to look, and they saw a village nobody defends. In a while they come in earnest: train warriors."
		"great":
			return "The great raid is broken, and this shore is ours. Smaller bands will still try their luck from time to time." if won \
				else "They took what they could carry. The village lives on: build again, train more warriors, and be ready when they return."
	return "The village is safe for now. They will be back." if won else "The village lives on. They will be back, so be ready next time."


static func stores(sim: CitySim) -> CitySheet:
	## The ledger: what comes in, what goes out, and where hands are missing.
	var s := CitySheet.make("The stores", "")
	var rows: Array = []
	for g: String in CitySim.GOODS:
		var n := sim.balance(g)
		var out := sim.used(g) + sim.spoiled(g)
		rows.append(["city/" + g, g.capitalize(), ["%d / %d" % [int(sim.stock[g]), int(sim.limit(g))], CityTop.SOFT if sim.is_full(g) else HudArt.INK], "+%d" % roundi(sim.made(g)) if sim.made(g) >= 0.5 else "0", "-%.1f" % out if out > 0.05 else "0",
			[("0" if absf(n) < 0.05 else ("%+.1f" % n if absf(n) < 10.0 else "%+d" % roundi(n))), CityHud.RED if n < -0.05 else (CityHud.GREEN if n > 0.05 else HudArt.INK)], ["%d" % roundi(sim.lost(g)), CityHud.RED if sim.lost(g) >= 0.5 else HudArt.INK_SOFT]])
	s.table(["", "In store", "Comes in", "Goes out", "In all", "Lost"], rows)
	s.words("Goods a minute. People eat food and wear out hides, and a little of the food goes bad. What finds no room in full stores is lost.", 18, HudArt.INK_SOFT)
	var wanting := 0
	for b in sim.buildings:
		if b.done() and b.open and b.woods > 0.0:
			if b.kind.has("lore"):
				continue
			wanting += int(b.kind.get("posts", 0)) - b.workers
	if wanting > 0:
		s.words("%d places of work stand empty: more people would bring home more." % wanting, 19)
	elif sim.idle() > 0:
		s.words(("%d people have" % sim.idle() if sim.idle() > 1 else "Somebody has") + " nothing to do: there is no work left.", 19)
	s.button("Back to work", "", func() -> void: pass)
	return s


static func bands(sim: CitySim, disband: Callable) -> CitySheet:
	## The warriors, band by band.
	var s := CitySheet.make("The warriors", "The tribe can keep %d bands of %d." % [sim.band_limit(), sim.band_size()] if not sim.groups.is_empty() else "Nobody bears arms yet. The elders must learn Spears; then a War Camp trains warriors.")
	for g: Dictionary in sim.groups:
		s.line(HudArt.unit_icon(g["unit"]), "%d %s" % [int(g["size"]), CityPanel.troop(g["unit"])], "Send them home", "They lay down their weapons and go back to work", disband.bind(int(g["id"])))
	for b in sim.buildings:
		if b.training > 0.0:
			s.line(HudArt.unit_icon(b.trainee), "%d %s in training" % [int(sim.rules["recruits"]), CityPanel.troop(b.trainee)])
	s.button("Back to work", "", func() -> void: pass)
	return s


static func goods(loot: Dictionary) -> String:
	## "120 wood and 60 food", or "nothing".
	var parts: Array = []
	for g: String in loot:
		if int(loot[g]) != 0:
			parts.append("%d %s" % [absi(int(loot[g])), g])
	if parts.size() > 2:
		parts = [", ".join(parts.slice(0, -1)), parts[-1]]
	return " and ".join(parts) if not parts.is_empty() else "nothing"


static func _figures(r: Dictionary) -> Array:
	## The numbers of a battle's report: men first, then goods won or lost.
	var list: Array = []
	if int(r["dead"]) + int(r["survivors"]) > 0:
		list.append([str(int(r["survivors"])), "Came home", HudArt.INK])
		list.append([str(int(r["dead"])), "Fell", CityHud.RED if int(r["dead"]) > 0 else HudArt.INK])
	for g: String in r["goods"]:
		var n := int(r["goods"][g])
		if n != 0:
			list.append(["%+d" % n, g.capitalize(), CityHud.GREEN if n > 0 else CityHud.RED])
	return list
