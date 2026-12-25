extends SceneTree
## Records what comes out of the loudspeakers, for measuring how loud each part of the game is beside the others
## (run like ui_shot.gd, with --audio-driver Dummy): -- <folder> <part ...>. Parts: menu, story, village, rain, fire,
## threat, battle; "+mute" after a part leaves the music out. Then e.g. ffmpeg -i battle.wav -af ebur128 -f null -
## The picture is not drawn, so it runs at full speed.

var out := ""
var _tape := AudioEffectRecord.new()


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	out = args[0]
	DirAccess.make_dir_recursive_absolute(out)
	root.disable_3d = true
	GameSettings.music_volume = 0.8
	GameSettings.sfx_volume = 0.8
	GameSettings.tips = false
	AudioServer.add_bus_effect(0, _tape)
	for part in args.slice(1):
		GameSettings.music_muted = part.ends_with("+mute")
		var music := root.get_node("Music") as MusicPlayer
		music.apply_volume()
		(root.get_node("Sfx") as SfxPlayer).apply_volume()
		match part.trim_suffix("+mute"):
			"menu":
				music.play_theme()
				await _record(part, 25.0)
			"story":
				music.story()
				await _record(part, 25.0)
			"battle":
				await _battle(part)
			_:
				await _village(part)
	quit()


func _village(part: String) -> void:
	var city: CityScene = (load("res://city/city.tscn") as PackedScene).instantiate()
	root.add_child(city)
	city._hud.close_sheet()
	var s := city.sim
	s.stock.merge({"food": 900.0, "wood": 900.0}, true)
	s.people = 20
	for x: Array in [["hut", Vector2(24, -43)], ["woodcutter", Vector2(54, -42)], ["hut", Vector2(46, -34)], ["gatherers", Vector2(56, -55)]]:
		s.place(x[0], x[1])
	s.buildings[2].built = 999.0
	match part.trim_suffix("+mute"):
		"rain":
			while Weather.rain_at(s.time, city._showers) < 0.95 and s.time < 4000.0:
				s.time += 2.0
		"fire":
			s.set_fire(s.buildings[2])
		"threat":
			s.time = s.warned_at() - 0.5
	await _record(part, 25.0)
	city.queue_free()
	await process_frame


func _battle(part: String) -> void:
	var b: BattleScene = (load("res://battle/battle.tscn") as PackedScene).instantiate()
	root.add_child(b)
	await process_frame
	var army := [{"unit": "spear_warrior", "groups": 3, "size": 10, "era": "tribal"}, {"unit": "hunter", "groups": 1, "size": 10, "era": "tribal"}, {"unit": "slinger", "groups": 1, "size": 10, "era": "tribal"}]
	b.start_battle([army, army], "common/maps/first_blood.json", {"attacker": "both", "control": "watch", "difficulty": "even", "layouts": ["line", "line"]})
	b._hud.hide_setup()
	await _record(part + "_deploy", 8.0)
	b._start_fight()
	await _record(part, 60.0)
	b.queue_free()
	await process_frame


func _record(name: String, seconds: float) -> void:
	_tape.set_recording_active(true)
	await create_timer(seconds).timeout
	var tape := _tape.get_recording()
	_tape.set_recording_active(false)
	tape.save_to_wav(out.path_join(name + ".wav"))
	print("recorded ", name)
