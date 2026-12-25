extends TestCase
## The graphics qualities: their numbers, how the choice is kept, and what a new player gets.


func test_every_quality_says_everything() -> void:
	var full := Graphics.level("high")
	for id: String in Graphics.LEVELS:
		var q := Graphics.level(id)
		check_eq(q.keys(), full.keys(), id + " has the same numbers as high")
		check(Graphics.MSAA.has(int(q["msaa"])) and Graphics.ANISOTROPIC.has(int(q["anisotropic"])), id + ": edges and textures")
		for key: String in q:
			if q[key] is float:
				check(float(q[key]) <= float(full[key]), "%s asks no more than high for %s" % [id, key])


func test_the_choice_is_kept() -> void:
	var path := "user://test_settings.cfg"
	var was := GameSettings.quality
	for id: String in Graphics.LEVELS:
		GameSettings.quality = id
		GameSettings.save(path)
		GameSettings.quality = ""
		GameSettings.load_saved(path)
		check_eq(GameSettings.quality, id, "read back")
	# Settings kept by the versions before 0.2.5.2, and a word nobody knows.
	for old: Array in [["performance", true, "low"], ["performance", false, Graphics.first_choice()], ["quality", "ultra", Graphics.first_choice()]]:
		var cfg := ConfigFile.new()
		cfg.set_value("graphics", old[0], old[1])
		cfg.save(path)
		GameSettings.load_saved(path)
		check_eq(GameSettings.quality, old[2], "%s = %s" % [old[0], old[1]])
	DirAccess.remove_absolute(path)
	GameSettings.quality = was


func test_a_new_player_gets_what_his_pc_can_take() -> void:
	check_eq(Graphics.choice_for(RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU), "low", "graphics in the processor")
	check_eq(Graphics.choice_for(RenderingDevice.DEVICE_TYPE_DISCRETE_GPU), "medium", "a graphics card")
	check_eq(Graphics.choice_for(RenderingDevice.DEVICE_TYPE_OTHER), "medium", "nobody knows")
