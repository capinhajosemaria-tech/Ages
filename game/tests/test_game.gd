extends TestCase
## The parts of the game round the battle that are plain rules: the music's score, the player's own
## numbers and the troop table.


func _score() -> Dictionary:
	return GameData.read_json("res://data/common/music.json")


func test_every_piece_of_music_exists() -> void:
	var s := _score()
	for id: String in s["tracks"]:
		check(ResourceLoader.exists(MusicPlayer.DIR + String(s["tracks"][id]["file"])), "track %s" % id)
	for id: String in s["cues"]:
		check(ResourceLoader.exists(MusicPlayer.DIR + String(s["cues"][id]["file"])), "cue %s" % id)
	for id: String in s["village"]:
		check(s["tracks"].has(id), "village track %s" % id)


func test_combat_tracks_hand_over_on_a_bar_line() -> void:
	## zé approved these points: 01 -> 03 -> 02 -> 01, each left after a whole number of bars.
	var tracks: Dictionary = _score()["tracks"]
	var id := String(_score()["combat_first"])
	var order: Array[String] = []
	for i in 3:
		order.append(id)
		var t: Dictionary = tracks[id]
		var bars := (float(t["leave"]) - float(t["enter"])) / MusicPlayer.bar_length(t)
		check(absf(bars - roundf(bars)) < 0.02, "%s plays %.3f bars" % [id, bars])
		id = String(t["next"])
	check_eq(order, ["combat_01", "combat_03", "combat_02"] as Array[String], "the order of the loop")
	check_eq(id, "combat_01", "and round again")


func test_cues_wait_for_the_bar() -> void:
	var t := {"bpm": 120, "enter": 1.0}
	check(is_equal_approx(MusicPlayer.to_bar_line(t, 4.5), 0.5), "half a second to the next two-second bar")
	check(MusicPlayer.to_bar_line(t, 1.0) <= 2.0, "never more than a bar")


func test_village_tracks_do_not_repeat() -> void:
	for roll in 10:
		check(MusicPlayer.pick_other(["a", "b", "c"], "b", roll) != "b", "never the last one again")
	check_eq(MusicPlayer.pick_other(["a"], "a", 3), "a", "unless it is the only one")


func test_old_user_numbers_step_aside() -> void:
	## Numbers saved before 0.1.28 would hide the ones that became the game's own.
	var path := "user://test_stats.json"
	var kept := "user://test_stats-before-0.1.28.json"
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify({"format": 1, "rules": {"fight_min": 0.0}}))
	f.close()
	check(GameData.user_stats(path).is_empty(), "the old file is not used")
	check(FileAccess.file_exists(kept) and not FileAccess.file_exists(path), "but it is kept beside it")
	f = FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify({"format": GameData.STATS_FORMAT, "rules": {"fight_min": 0.5}}))
	f.close()
	check_eq(float(GameData.user_stats(path)["rules"]["fight_min"]), 0.5, "a new file is read")
	DirAccess.remove_absolute(path)
	DirAccess.remove_absolute(kept)


func test_dps_is_damage_over_seconds() -> void:
	var rules := BattleSim.load_rules()
	check(is_equal_approx(UnitTable.dps({"damage": 33, "attack_time": 2.0}), 16.5), "33 every 2 s")
	var d := GameData.load_all()
	for u: Dictionary in d.rosters["tribal"]:
		check(UnitTable.melee_dps(u, rules) > 0.0, "%s can fight hand to hand" % u["id"])
