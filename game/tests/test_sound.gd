extends TestCase
## The sounds (0.2.10): everything the game asks for has a recording, found the way the finished game finds it.

const SFX := "res://data/common/sfx.json"
## Every event the scenes ask for by name.
const ASKED := ["click", "raid", "built", "trained", "learned", "fell", "fire", "placed", "road", "hammer", "chop", "mine", "arrow_down", "stone_down"]


func test_every_sound_has_a_recording() -> void:
	var d := GameData.read_json(SFX)
	for kind: String in d["kinds"]:
		check(not SfxPlayer.files_in(d["kinds"][kind]["folder"]).is_empty(), "recordings for " + kind)
	for id: String in d["held"]:
		check(ResourceLoader.exists(SfxPlayer.DIR + "loops/" + String(d["held"][id]["file"])), "a recording for " + id)
	for event: String in d["events"]:
		for kind: String in d["events"][event]:
			check(d["kinds"].has(kind), "%s asks for %s, which exists" % [event, kind])


func test_everything_asked_for_is_known() -> void:
	var events: Dictionary = GameData.read_json(SFX)["events"]
	for id: String in ASKED:
		check(events.has(id), "a sound for " + id)
	for e: Dictionary in [{"type": "hit"}, {"type": "hit", "missile": true}, {"type": "hit", "missile": true, "stone": true}, {"type": "block"},
			{"type": "block", "missile": true}, {"type": "death"}, {"type": "charge"}, {"type": "shot", "unit": "slinger"}, {"type": "shot", "unit": "hunter"},
			{"type": "gate_hit", "ram": true}, {"type": "gate_hit", "ram": false}, {"type": "gate_broken"}, {"type": "ability", "id": "war_cry"}]:
		check(events.has(BattleSounds.name_of(e)), "a sound for %s" % e)
	check(BattleSounds.name_of({"type": "flank"}) == "", "and none for what cannot be heard")


func test_far_away_is_quieter() -> void:
	check(SfxPlayer.far(5.0) == 0.0, "near: as loud as it is")
	check(SfxPlayer.far(60.0) < SfxPlayer.far(30.0), "farther: quieter")
	check(SfxPlayer.far(1000.0) >= -14.0, "but never gone")


func test_a_loop_goes_back_inside_its_music() -> void:
	var tracks: Dictionary = GameData.read_json("res://data/common/music.json")["tracks"]
	for id: String in tracks:
		var t: Dictionary = tracks[id]
		if t.has("loop_from"):
			var s := load("res://assets/audio/music/" + String(t["file"])) as AudioStream
			check(float(t["loop_from"]) < s.get_length() - 30.0, id + " goes back to a place inside it")
