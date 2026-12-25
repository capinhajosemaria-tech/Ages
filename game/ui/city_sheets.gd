class_name CitySheets
extends RefCounted
## The words and buttons of the village's sheets. CityHud shows them; what a button does is handed in.


static func welcome() -> CitySheet:
	var s := CitySheet.make("A new shore", "Your people have landed. Draw a road from the Chieftain's Hut to the woods, then build a Gatherers' Camp and a Woodcutter among the trees. Huts bring more people, and a War Camp turns some of them into warriors.")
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
	var foes := 0
	for g: Dictionary in sim.rules["raid"]["groups"]:
		foes += int(g["size"])
	var s: CitySheet
	if sim.groups.is_empty():
		s = CitySheet.make("The raiders are here", "%d raiders walk in, and there are no warriors to stop them. The people hide in the woods." % foes)
		s.button("Let them pass", "", on)
	else:
		s = CitySheet.make("The raiders are here", "They come over the fields, and your warriors take up their spears. The village waits for the outcome.")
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
	var s := CitySheet.make(site["name"], "They guard a deposit of stone. The village waits while your warriors are away.")
	s.figures([[str(men), "Your warriors", CityHud.BLUE if men > 0 else CityHud.RED], [str(foes), "Bandits", CityHud.RED]])
	s.words("In the camp: %s." % goods(site["loot"]), 19, HudArt.INK_SOFT)
	if why != "":
		s.words(why + ".", 20, CityHud.RED)
		s.button("Not now", "", func() -> void: pass)
	else:
		s.button("March on the camp", "To the battle", march)
		s.button("Not now", "", func() -> void: pass)
	return s


static func camp_report(r: Dictionary) -> CitySheet:
	var won := bool(r["won"])
	var s := CitySheet.make("The camp is cleared" if won else "Beaten back", "", "hud2/banner_victory" if won else "hud2/banner_defeat")
	s.figures(_figures(r))
	s.words("The stone is yours for the days to come." if won else "The bandits keep their camp. Train more warriors and try again.", 19, HudArt.INK_SOFT)
	s.button("Back to work", "", func() -> void: pass)
	return s


static func raid_report(r: Dictionary) -> CitySheet:
	var won := bool(r["won"])
	var s := CitySheet.make("The village stands!" if won else "Plundered", "", "hud2/banner_victory" if won else "hud2/banner_defeat")
	var list := _figures(r)
	if not list.is_empty():
		s.figures(list)
	if r["burned"] != "":
		s.words("The raiders burned down a hut.")
	s.words("The village is safe for now. This is as far as the story goes in this version; keep building as long as you like." if won else "The village lives on. This is as far as the story goes in this version; keep building, or start again and be ready next time.", 19, HudArt.INK_SOFT)
	s.button("Back to work", "", func() -> void: pass)
	return s


static func goods(loot: Dictionary) -> String:
	## "120 wood and 60 food", or "nothing".
	var parts: Array = []
	for g: String in loot:
		if int(loot[g]) != 0:
			parts.append("%d %s" % [absi(int(loot[g])), g])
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
