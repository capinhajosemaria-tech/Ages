extends SceneTree
## Screenshots of the game's screens for checking looks (cloud: xvfb-run ... --rendering-driver vulkan).
## godot --path game --rendering-driver vulkan --resolution 1600x900 -s res://tools/ui_shot.gd -- <folder> [menus|setup|battle ...]
## With no part named it does them all; the battle part is slow in the cloud.

var out := "/tmp/shots"


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		out = args[0]
	DirAccess.make_dir_recursive_absolute(out)
	_run.call_deferred(args.slice(1))


func _run(parts: PackedStringArray) -> void:
	Graphics.for_photo(root)
	if parts.is_empty() or "menus" in parts:
		await _menus()
	if parts.is_empty() or "setup" in parts:
		await _setup()
	if parts.is_empty() or "battle" in parts:
		await _battle()
	quit()


func _menus() -> void:
	var menu: MainMenu = (load("res://ui/main_menu.tscn") as PackedScene).instantiate()
	root.add_child(menu)
	await _shot("menu", 3.0)
	for id in ["settings", "credits", "village", "stats"]:
		menu._on_pressed(id)
		await _shot(id)
	menu.queue_free()
	var wait := LoadingScreen.new()
	root.add_child(wait)
	wait.open("First Blood")
	wait.progress(0.6, "Raising hills and carving rivers…")
	await _shot("loading", 2.0)
	wait.queue_free()
	# The transition, half shut and shut.
	var flow := root.get_node("Screens") as Flow
	flow._wipe.visible = true
	for t: float in [0.6, 1.0, 1.5]:
		(flow._wipe.material as ShaderMaterial).set_shader_parameter("t", t)
		await _shot("wipe_%d" % int(t * 10), 0.1)
	flow._wipe.visible = false


func _setup() -> void:
	var b: BattleScene = (load("res://battle/battle.tscn") as PackedScene).instantiate()
	root.add_child(b)
	await _shot("setup")
	var setup: SetupScreen = b._hud.get("_setup")
	setup.pick_scenario(5)
	await _shot("setup_fort")
	setup.set_mode("sandbox")
	await _shot("sandbox")
	b.queue_free()
	await process_frame


func _battle() -> void:
	var b: BattleScene = (load("res://battle/battle.tscn") as PackedScene).instantiate()
	root.add_child(b)
	await process_frame
	var hud: BattleHud = b.get("_hud")
	var scenario: Dictionary = GameData.read_json("res://data/common/scenarios.json")["scenarios"][0]
	hud.get("_setup").visible = false
	b.load_battle([], "common/maps/%s.json" % scenario["map"], scenario)
	while b.sim == null:
		await process_frame
	await _shot("deploy", 2.5)
	hud.toggle_stats()
	await _shot("troops")
	hud.toggle_stats()
	b.call("_start_fight")
	await _shot("begins", 1.0)
	var mine: Array[BattleGroup] = b.sim.groups_of(BattleSim.PLAYER)
	var foe: BattleGroup = b.sim.groups_of(BattleSim.ENEMY)[0]
	b.sim.order_attack(mine[0], foe)
	b.sim.order_encircle(mine[1], foe)
	b.sim.order_move(mine[3], mine[3].anchor + Vector2(18, -10))
	b.call("_select_group", mine[0], false)
	b.call("_select_group", mine[3], true)
	await _shot("orders", 3.0)
	b.sim.result = "victory"
	await _shot("result", 4.0)


func _shot(name: String, seconds := 0.8) -> void:
	## Waits for the screen to settle (its animations run on real time), then takes the picture.
	await create_timer(seconds).timeout
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join(name + ".png"))
