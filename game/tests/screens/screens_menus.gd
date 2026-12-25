extends ScreenCase
## The main menu and its sheets, and the way from screen to screen.

const MENU := "res://ui/main_menu.tscn"


func test_main_menu_fits() -> void:
	await open(MENU)
	await wait(2.6)
	await fits("main menu")
	var logo := tree.current_scene.find_child("Logo", true, false) as TextureRect
	check(logo != null and logo.texture != null, "his logo stands on the menu")


func test_every_sheet_of_the_menu() -> void:
	var menu: MainMenu = await open(MENU)
	for id: String in ["story", "settings", "credits", "village", "stats"]:
		menu._on_pressed(id)
		await wait(0.5)
		check(menu._sheet != null, id + " opens")
		await fits(id)
		var pressed := await press_all(func() -> Node: return menu._sheet, ["Begin", "Continue", "New village", "Export"], menu._on_pressed.bind(id), id)
		check(pressed > 0, id + " has something to press")
		if menu._sheet == null:
			menu._on_pressed(id)
			await frames()
		await key(KEY_ESCAPE)
		check(menu._sheet == null, "Esc closes " + id)
	_as_designed()


func test_menu_with_a_large_interface() -> void:
	for k: float in [0.9, 1.2]:
		GameSettings.ui_size = k
		var menu: MainMenu = await open(MENU)
		GameSettings.apply_graphics(tree.root)
		await wait(1.5)
		await fits("main menu at %.1f" % k)
		for id: String in ["story", "settings", "credits", "village", "stats"]:
			menu._on_pressed(id)
			await wait(0.4)
			await fits("%s at %.1f" % [id, k])
			if id == "stats":
				var stats: StatsScreen = menu._sheet.find_children("*", "StatsScreen", true, false)[0]
				for tab: String in stats._tab_buttons:
					stats.set_tab(tab)
					await fits("stats at %.1f, %s" % [k, tab])
			await key(KEY_ESCAPE)
			await wait(0.3)
	_as_designed()


func _as_designed() -> void:
	GameSettings.motion = true
	GameSettings.day_cycle = true
	GameSettings.fullscreen = false
	GameSettings.ui_size = 1.0
	GameSettings.show_fps = true
	GameSettings.edge_scroll = true
	GameSettings.camera_speed = 1.0
	GameSettings.tips = true
	GameSettings.village_known = false
	GameSettings.apply_graphics(tree.root)


func test_quality_is_chosen_in_the_settings() -> void:
	var menu: MainMenu = await open(MENU)
	menu._on_pressed("settings")
	for q: Array in [["Low", "low"], ["High", "high"], ["Medium", "medium"]]:
		await press(menu._sheet, q[0])
		check_eq(GameSettings.quality, q[1], "the button " + q[0])
		check_eq(tree.root.scaling_3d_scale, float(Graphics.of("render_scale")), "the picture is drawn at that quality")


func test_stats_tabs_fit() -> void:
	var menu: MainMenu = await open(MENU)
	menu._on_pressed("stats")
	await wait(0.4)
	var stats: StatsScreen = menu._sheet.find_children("*", "StatsScreen", true, false)[0]
	for tab: String in stats._tab_buttons:
		stats.set_tab(tab)
		await fits("stats, " + tab)


func test_loading_screen_fits() -> void:
	await open(MENU)
	var l := LoadingScreen.new()
	tree.root.add_child(l)
	for i in LoadingScreen.TIPS.size():
		l.open("Hold the Fort")
		l.progress(0.5, "Raising hills and carving rivers…")
		await frames()
		check(l._all != null, "a loading screen")
		if i == 0:
			await wait(0.5)
			await fits("loading")
		l._all.free()
	l.free()


func test_there_and_back_with_transitions() -> void:
	## Menu, simulator, menu, village, menu, with the layers of earth in between.
	var menu: MainMenu = await open(MENU)
	menu._on_pressed("simulator")
	if not await scene_is(MainMenu.BATTLE_SCENE):
		return
	await wait(1.2)
	await press(tree.current_scene, "Main menu")
	if not await scene_is(MENU):
		return
	await wait(1.2)
	(tree.current_scene as MainMenu)._on_pressed("village")
	await frames()
	await press((tree.current_scene as MainMenu)._sheet, "New village")
	if not await scene_is(MainMenu.VILLAGE_SCENE):
		return
	await wait(1.2)
	var city := tree.current_scene as CityScene
	city._hud.show_menu()
	await press(city._hud._sheet, "Main menu")
	await scene_is(MENU)
	await wait(0.8)
	var flow := tree.root.get_node("Screens") as Flow
	check(not flow._wipe.visible and not flow._busy, "nothing is left lying over the screen")
