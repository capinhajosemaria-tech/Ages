extends SceneTree
## Every movement of the tribal soldiers, phase by phase from left to right, on two pictures (run like ui_shot.gd):
## -- <folder> [yaw of the men, 1.57 = from the side]

const PHASES := 8
## name: [troop, function of the phase 0..1]
const SHEETS := [["walk", "run", "thrust", "overhand", "low", "wall", "cheer"], ["sling", "bow", "struck", "struck_behind", "fall_back", "fall_forward", "fall_side"]]


func _initialize() -> void:
	_run.call_deferred()


static func pose(what: String, t: float) -> Array:
	## [troop, how he stands] at a phase of a movement. A blow: drawn back in the first half, landed in the second.
	var arm := 1.0 + minf(t * 2.0, 0.99) if t < 0.5 else maxf((t - 0.5) * 2.0, 0.08)
	match what:
		"walk": return ["spear_warrior", Men.doing(t, 1, 0, 0, 0, 0)]
		"run": return ["spear_warrior", Men.doing(t, 1, 0, 0, 0, 1, 0, 1)]
		"thrust": return ["spear_warrior", Men.doing(0, 0, 0, arm, 0, 1, 0)]
		"overhand": return ["spear_warrior", Men.doing(0, 0, 0, arm, 0, 1, 1)]
		"low": return ["spear_warrior", Men.doing(0, 0, 0, arm, 0, 1, 2)]
		"wall": return ["spear_warrior", Men.doing(0, 0, t, 0, 0, 1)]
		"cheer": return ["spear_warrior", Men.doing(t, 0, 0, 2.0 + minf(t * 3.0, 1.0), 0, 0)]
		"sling": return ["slinger", Men.doing(t, 0, 0, arm, 0, 1)]
		"bow": return ["hunter", Men.doing(0, 0, 0, arm, 0, 1)]
		"struck": return ["spear_warrior", Men.doing(0, 0, 0, 0, 0, 1, 0, 0, 1.0 - t)]
		"struck_behind": return ["spear_warrior", Men.doing(0, 0, 0, 0, 0, 1, 0, 0, t - 1.0)]
		"fall_back": return ["spear_warrior", Men.doing(0, 0, 0, 0, maxf(t, 0.01), 0, 0)]
		"fall_forward": return ["slinger", Men.doing(0, 0, 0, 0, maxf(t, 0.01), 0, 1)]
	return ["hunter", Men.doing(0, 0, 0, 0, maxf(t, 0.01), 0, 2)]


func _run() -> void:
	Graphics.for_photo(root)
	Graphics.for_photo(root)
	var args := OS.get_cmdline_user_args()
	var turned := float(args[1]) if args.size() > 1 else 1.57
	var b: BattleScene = (load("res://battle/battle.tscn") as PackedScene).instantiate()
	GameSettings.motion = false
	root.add_child(b)
	await process_frame
	b.start_battle([[{"unit": "slinger", "groups": 1, "size": 1, "era": "tribal"}], [{"unit": "slinger", "groups": 1, "size": 1, "era": "tribal"}]], "common/maps/farmstead.json", {})
	b._hud.hide_setup()
	b._hud.visible = false
	b.set_process(false)
	var t := b.sim.terrain
	var men := Men.new()
	b.add_child(men)
	var mid := Vector2(-15.5, 11.5)
	b._camera.distance = 17.0
	b._camera.pitch = deg_to_rad(-35.0)
	b._camera.yaw = 0.0
	b._camera.position = Vector3(mid.x, 0, mid.y)
	for frame in 12:
		await process_frame
	for sheet in SHEETS.size():
		men.begin()
		for row in SHEETS[sheet].size():
			for i in PHASES:
				var how := pose(SHEETS[sheet][row], float(i) / (PHASES - 1))
				var p := mid + Vector2((i - 3.5) * 2.1, (row - 3.4) * 2.1)
				men.place(how[0], BattleViews.TEAM_COLORS[row % 2], Vector3(p.x, t.height(p), p.y), turned, 1.0, how[1])
		men.show_all()
		await process_frame
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(args[0].path_join("moves_%d.png" % (sheet + 1)))
	quit()
