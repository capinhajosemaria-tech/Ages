extends SceneTree
## Screenshots of the game's screens for checking looks (cloud: xvfb-run ... --rendering-driver opengl3).
## godot --path game --rendering-driver opengl3 --resolution 1600x900 -s res://tools/ui_shot.gd -- <folder>

var out := "/tmp/shots"


func _initialize() -> void:
	if not OS.get_cmdline_user_args().is_empty():
		out = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(out)
	_run.call_deferred()


func _run() -> void:
	var menu: MainMenu = (load("res://ui/main_menu.tscn") as PackedScene).instantiate()
	root.add_child(menu)
	await _shot("menu")
	menu._on_pressed("settings")
	await _shot("settings")
	menu._on_pressed("stats")
	await _shot("stats")
	menu.queue_free()
	var b: BattleScene = (load("res://battle/battle.tscn") as PackedScene).instantiate()
	root.add_child(b)
	await _shot("setup")
	var hud: BattleHud = b.get("_hud")
	var scenario: Dictionary = GameData.read_json("res://data/common/scenarios.json")["scenarios"][0]
	hud.get("_setup").visible = false
	b.load_battle([], "common/maps/%s.json" % scenario["map"], scenario)
	for i in 6:
		await process_frame
	await _shot("loading")
	while b.sim == null:
		await process_frame
	for i in 10:
		await process_frame
	await _shot("deploy")
	hud.toggle_stats()
	await _shot("troops")
	hud.toggle_stats()
	b.call("_start_fight")
	var mine: Array[BattleGroup] = b.sim.groups_of(BattleSim.PLAYER)
	var foe: BattleGroup = b.sim.groups_of(BattleSim.ENEMY)[0]
	b.sim.order_attack(mine[0], foe)
	b.sim.order_encircle(mine[1], foe)
	b.sim.order_move(mine[3], mine[3].anchor + Vector2(18, -10))
	b.call("_select_group", mine[0], false)
	b.call("_select_group", mine[3], true)
	for i in 20:
		await process_frame
	await _shot("orders")
	quit()


func _shot(name: String) -> void:
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join(name + ".png"))
