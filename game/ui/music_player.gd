class_name MusicPlayer
extends Node
## The game's music (autoload Music): the theme on the menus, calm tracks in the village, and in battle
## the three combat tracks as one endless loop, handing over on a bar line. While the armies deploy the
## combat music sounds muffled, as if from behind a hill; a drum roll opens the battle and the music
## comes in full after its hit. Nothing ever cuts: every change fades (zé, 2026-12-23).
## What plays when is data (data/common/music.json); this only keeps time.

const DIR := "res://assets/audio/music/"
const BUS := "Music"
const TRACK_BUS := "MusicTracks"
const OPEN_HZ := 20500.0

## "", "menu", "deploy", "battle", "over" or "village".
var mode := ""
## Id of the track playing, "" for none.
var current := ""
var muted: bool:
	get:
		return GameSettings.music_muted

var _score: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _on := 0
var _sting: AudioStreamPlayer
var _filter: AudioEffectLowPassFilter
## Volume of each track player, 0..1, and how fast it goes to its goal (per second).
var _level: Array[float] = [0.0, 0.0]
var _goal: Array[float] = [0.0, 0.0]
var _rate: Array[float] = [1.0, 1.0]
var _cutoff := OPEN_HZ
var _cutoff_goal := OPEN_HZ
## Things to do later: [[seconds left, Callable], ...]. Dropped when the mode changes.
var _later: Array = []
var _last_combat := ""
var _last_village := ""
var _village_at := 0.0
## No sound device in headless runs (tests, exports): keep no track open there.
var _silent := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_silent = DisplayServer.get_name() == "headless"
	GameSettings.load_saved()
	GameSettings.apply_graphics(get_tree().root)
	_score = GameData.read_json(GameData.DATA_DIR + "/common/music.json")
	if _silent:
		return
	for b: String in [BUS, TRACK_BUS]:
		if AudioServer.get_bus_index(b) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, b)
	AudioServer.set_bus_send(AudioServer.get_bus_index(TRACK_BUS), BUS)
	_filter = AudioEffectLowPassFilter.new()
	_filter.cutoff_hz = OPEN_HZ
	AudioServer.add_bus_effect(AudioServer.get_bus_index(TRACK_BUS), _filter)
	for i in 3:
		var p := AudioStreamPlayer.new()
		p.bus = TRACK_BUS if i < 2 else BUS
		add_child(p)
		if i < 2:
			_players.append(p)
		else:
			_sting = p
	apply_volume()


# --- What the game asks for ------------------------------------------------------

func play_theme() -> void:
	## The main menu.
	if mode == "menu":
		return
	_enter("menu")
	_muffle(false)
	_cross_to("menu_theme", 1.5)


func story() -> void:
	## The story panels: one calm track, played through once.
	if mode == "story":
		return
	_enter("story")
	_muffle(false)
	_cross_to("story_01", 1.5)


func threat() -> void:
	## A raid is on its way: a tense loop until the battle takes over or the village comes back.
	if mode == "threat":
		return
	_enter("threat")
	_muffle(false)
	_cross_to("threat_01", 2.0)


func deploy() -> void:
	## A battle is being set up: the next combat track of the loop, muffled.
	_enter("deploy")
	_muffle(true, true)
	var first := String(_score.get("combat_first", "combat_01"))
	_cross_to(String(track(_last_combat).get("next", first)) if _last_combat != "" else first, 1.2)


func battle_start() -> void:
	## The drum roll over the muffled music as it fades; after the hit the track starts again, open.
	if mode != "deploy":
		deploy()
	_enter("battle")
	var cue := cue_of("to_battle")
	var hit := float(cue.get("hit", 2.0))
	_play_cue("to_battle")
	_fade_out(hit)
	var id := current
	_after(hit + float(cue.get("after_hit", 1.0)), func() -> void:
		_muffle(false, true)
		_cross_to(id, 0.05))


func finish(kind: String) -> void:
	## "victory", "defeat" or "to_village": the cue starts on the next bar line of the combat track.
	if mode == "over":
		return
	_enter("over")
	var cue := cue_of(kind)
	var fade := float(cue.get("fade", 1.0))
	var wait := to_bar_line(track(current), _position()) if current != "" else 0.0
	_after(wait, func() -> void: _fade_out(fade))
	# Defeat is in another key than the combat tracks: it waits until they are silent.
	_after(wait + (fade if cue.get("silence_first", false) else 0.0), func() -> void: _play_cue(kind))


func village(after := 0.0) -> void:
	## The village playlist, from where it was left; after: seconds to wait first (a cue still ringing).
	if mode == "village":
		return
	_enter("village")
	_fade_out(1.6)
	_after(after, func() -> void:
		_muffle(false, true)
		if _last_village != "" and _village_at > 0.0:
			_cross_to(_last_village, 2.0, _village_at)
		else:
			_next_village())


# --- Settings ------------------------------------------------------------------

func toggle() -> void:
	set_muted(not muted)


func set_muted(on: bool) -> void:
	GameSettings.music_muted = on
	GameSettings.save()
	apply_volume()


func apply_volume() -> void:
	if _silent:
		return
	var bus := AudioServer.get_bus_index(BUS)
	AudioServer.set_bus_mute(bus, muted or GameSettings.music_volume <= 0.001)
	AudioServer.set_bus_volume_db(bus, float(_score.get("volume_db", 0)) + linear_to_db(maxf(0.001, GameSettings.music_volume)))


# --- Keeping time ----------------------------------------------------------------

func track(id: String) -> Dictionary:
	return _score.get("tracks", {}).get(id, {})


func cue_of(id: String) -> Dictionary:
	return _score.get("cues", {}).get(id, {})


static func bar_length(t: Dictionary) -> float:
	return 240.0 / float(t.get("bpm", 120))


static func to_bar_line(t: Dictionary, at: float) -> float:
	## Seconds from this point of the track to its next bar line.
	var bar := bar_length(t)
	return bar - fposmod(at - float(t.get("enter", 0.0)), bar)


static func pick_other(ids: Array, last: String, roll: int) -> String:
	## One of the ids, never the last one again when there are others.
	var left := ids.filter(func(id: String) -> bool: return id != last)
	if left.is_empty():
		left = ids
	return String(left[roll % left.size()]) if not left.is_empty() else ""


func _process(delta: float) -> void:
	if _silent:
		return
	for item: Array in _later.duplicate():
		item[0] = float(item[0]) - delta
		if float(item[0]) <= 0.0 and item in _later:
			_later.erase(item)
			(item[1] as Callable).call()
	for i in 2:
		_level[i] = move_toward(_level[i], _goal[i], _rate[i] * delta)
		_players[i].volume_db = linear_to_db(maxf(0.0001, _level[i])) + (_muffled_db() if i == _on else 0.0)
		if _players[i].playing and _level[i] <= 0.0 and _goal[i] <= 0.0:
			_players[i].stop()
	# Hertz are heard in ratios: slide the filter that way.
	_cutoff = _cutoff * pow(_cutoff_goal / _cutoff, clampf(delta * 6.0, 0.0, 1.0))
	_filter.cutoff_hz = _cutoff
	_hand_over()


func _hand_over() -> void:
	## The end of a track: the next combat track on the bar line, the theme again, or a village pause.
	if current == "":
		return
	var t := track(current)
	var at := _position()
	if t.has("next") and at >= float(t["leave"]):
		var late := at - float(t["leave"])
		_cross_to(String(t["next"]), bar_length(t) * float(t.get("fade_bars", 1)), late, true)
	elif not t.has("next") and not _players[_on].playing and _goal[_on] > 0.0:
		_goal[_on] = 0.0
		if mode == "village":
			var gap: Array = _score.get("village_silence", [30, 60])
			_village_at = 0.0
			current = ""
			_after(randf_range(float(gap[0]), float(gap[1])), _next_village)
		elif mode == "menu":
			current = ""
			_after(float(t.get("rest", 6.0)), func() -> void: _cross_to("menu_theme", 0.1))


func _next_village() -> void:
	_last_village = pick_other(_score.get("village", []), _last_village, randi())
	_cross_to(_last_village, 0.5)


func _enter(m: String) -> void:
	if mode == "village":
		_village_at = _position()
	mode = m
	_later.clear()


func _after(seconds: float, what: Callable) -> void:
	if not _silent:
		_later.append([seconds, what])


func _position() -> float:
	if _silent or current == "" or not _players[_on].playing:
		return 0.0
	return _players[_on].get_playback_position() + AudioServer.get_time_since_last_mix()


func _cross_to(id: String, fade: float, offset := 0.0, full_at_once := false) -> void:
	## Starts a track on the free player while the other fades out. offset: seconds past its start.
	var t := track(id)
	if t.is_empty():
		return
	current = id
	if t.has("next"):
		_last_combat = id
	if _silent:
		return
	var old := _on
	_on = 1 - _on
	_goal[old] = 0.0
	_rate[old] = 1.0 / maxf(0.02, fade)
	var s := load(DIR + String(t["file"])) as AudioStreamOggVorbis
	if s == null:
		return
	# A loop goes back by itself, to the sample: from its end to loop_from, where the two sound the same.
	s.loop = bool(t.get("loop", false))
	s.loop_offset = float(t.get("loop_from", 0.0))
	_players[_on].stream = s
	_goal[_on] = 1.0
	_level[_on] = 1.0 if full_at_once or fade < 0.1 else 0.0
	_rate[_on] = 1.0 / maxf(0.02, fade)
	_players[_on].play(float(t.get("enter", 0.0)) + offset)


func _fade_out(seconds: float) -> void:
	for i in 2:
		_goal[i] = 0.0
		_rate[i] = 1.0 / maxf(0.02, seconds)


func _play_cue(id: String) -> void:
	if _silent:
		return
	_sting.stream = load(DIR + String(cue_of(id)["file"]))
	_sting.play()


func _muffle(on: bool, at_once := false) -> void:
	_cutoff_goal = float(_score.get("muffled_hz", 600)) if on else OPEN_HZ
	if at_once:
		_cutoff = _cutoff_goal


func _muffled_db() -> float:
	return float(_score.get("muffled_db", 0)) if _cutoff_goal < OPEN_HZ else 0.0


func _exit_tree() -> void:
	for p in _players:
		p.stop()
		p.stream = null
	if _sting != null:
		_sting.stop()
		_sting.stream = null
