class_name SfxPlayer
extends Node
## Sound effects (autoload Sfx). The game asks for an event ("hit", "bow", "gate_hit"...) and a click on any
## button asks for "click". What plays is data (data/common/sfx.json): the event names one or more kinds, a
## kind picks a file at random, with a little random pitch, and has a limit of voices at once. Sounds that go
## on (rain, a fire, birds, the river) are held: hold() again and again while they last; left alone they fade.
## The Sound effects volume (settings) applies; the voices pause with the game and no sound runs headless.

const DIR := "res://assets/audio/sfx/"
const BUS := "Effects"
const POOL := 28
## How fast a held sound comes and goes, per second, and how long it lives without being asked for again (s).
const EASE := 0.7
const FORGET := 0.8

var _score: Dictionary = {}
var _files: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _playing: Dictionary = {}
## Kind -> when (ms) it may be heard again, for those that need a rest ("rest", seconds).
var _rests: Dictionary = {}
## Name -> {"voice", "level", "goal", "left"}.
var _held: Dictionary = {}
var _silent := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_silent = DisplayServer.get_name() == "headless"
	_score = GameData.read_json(GameData.DATA_DIR + "/common/sfx.json")
	if _silent:
		return
	AudioServer.add_bus()
	AudioServer.set_bus_name(AudioServer.bus_count - 1, BUS)
	# Many blows at once add up: the last stop before the loudspeaker never lets them crackle.
	var guard := AudioEffectHardLimiter.new()
	guard.ceiling_db = -1.0
	AudioServer.add_bus_effect(0, guard)
	apply_volume()
	for i in POOL:
		var p := AudioStreamPlayer.new()
		p.bus = BUS
		p.process_mode = Node.PROCESS_MODE_PAUSABLE
		add_child(p)
		p.finished.connect(_on_finished.bind(p))
		_players.append(p)
	get_tree().node_added.connect(_on_node_added)


func apply_volume() -> void:
	var bus := AudioServer.get_bus_index(BUS)
	if bus >= 0:
		AudioServer.set_bus_mute(bus, GameSettings.sfx_volume <= 0.001)
		AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(0.001, GameSettings.sfx_volume)))


## An event of the game: one sound of each of its kinds. extra_db: a level change for this one time.
func play(event: String, extra_db := 0.0) -> void:
	if _silent:
		return
	for kind: String in _score.get("events", {}).get(event, []):
		play_kind(kind, extra_db)


## One sound of a kind (steps ask for it directly).
func play_kind(kind: String, extra_db := 0.0) -> void:
	if _silent or GameSettings.sfx_volume <= 0.001 or extra_db < -30.0:
		return
	var k: Dictionary = _score.get("kinds", {}).get(kind, {})
	if k.is_empty() or int(_playing.get(kind, 0)) >= int(k.get("max_at_once", 4)):
		return
	if Time.get_ticks_msec() < int(_rests.get(kind, 0)):
		return
	var list := _files_of(kind)
	var free := _free_player()
	if list.is_empty() or free == null:
		return
	free.stream = list[randi() % list.size()]
	var pitch: Array = k.get("pitch", _score.get("pitch", [1.0, 1.0]))
	free.pitch_scale = randf_range(float(pitch[0]), float(pitch[1]))
	free.volume_db = float(k.get("db", -12.0)) + extra_db
	free.set_meta("kind", kind)
	_playing[kind] = int(_playing.get(kind, 0)) + 1
	if k.has("rest"):
		_rests[kind] = Time.get_ticks_msec() + int(float(k["rest"]) * 1000.0)
	free.play()


func hold(id: String, level: float) -> void:
	## A sound that goes on ("rain", "fire"...), this loud (0..1). Ask again at least twice a second.
	if _silent:
		return
	if not _held.has(id):
		var h: Dictionary = _score.get("held", {}).get(id, {})
		if level <= 0.01 or h.is_empty():
			return
		var voice := AudioStreamPlayer.new()
		voice.bus = BUS
		var s := (load(DIR + "loops/" + String(h["file"])) as AudioStreamOggVorbis)
		s.loop = true
		voice.stream = s
		voice.volume_db = -80.0
		add_child(voice)
		voice.play(randf() * s.get_length())
		_held[id] = {"voice": voice, "level": 0.0, "goal": 0.0, "left": 0.0, "db": float(h["db"])}
	_held[id]["goal"] = clampf(level, 0.0, 1.0)
	_held[id]["left"] = FORGET


func _process(delta: float) -> void:
	for id: String in _held.keys():
		var h: Dictionary = _held[id]
		h["left"] = float(h["left"]) - delta
		h["level"] = move_toward(float(h["level"]), float(h["goal"]) if float(h["left"]) > 0.0 else 0.0, delta * EASE)
		var voice := h["voice"] as AudioStreamPlayer
		voice.volume_db = float(h["db"]) + linear_to_db(maxf(0.0001, float(h["level"])))
		if float(h["level"]) <= 0.0 and float(h["left"]) <= 0.0:
			voice.queue_free()
			_held.erase(id)


static func far(distance: float, near := 20.0, reach := 100.0, most := 14.0) -> float:
	## How much quieter (dB) something is at this distance from the camera.
	return -most * clampf((distance - near) / (reach - near), 0.0, 1.0)


func _on_node_added(n: Node) -> void:
	## Every button makes the same soft click when pressed (leather and cloth, not metal).
	if n is BaseButton and not n.pressed.is_connected(_click):
		n.pressed.connect(_click)


func _click() -> void:
	play("click")


func _files_of(kind: String) -> Array:
	if not _files.has(kind):
		var list: Array = []
		for f in files_in(String(_score["kinds"][kind]["folder"])):
			var s := load(f) as AudioStream
			if s != null:
				list.append(s)
		_files[kind] = list
	return _files[kind]


static func files_in(folder: String) -> PackedStringArray:
	## The recordings of a folder. ResourceLoader lists them in the finished game too; DirAccess only sees
	## what Godot made of them there, so up to 0.2.9 the .exe played no effect at all.
	var out := PackedStringArray()
	for f in ResourceLoader.list_directory(DIR + folder):
		if f.ends_with(".ogg"):
			out.append(DIR + folder + "/" + f)
	return out


func _free_player() -> AudioStreamPlayer:
	for p in _players:
		if not p.playing:
			return p
	return null


func _on_finished(p: AudioStreamPlayer) -> void:
	var kind := String(p.get_meta("kind", ""))
	if kind != "":
		_playing[kind] = maxi(0, int(_playing.get(kind, 1)) - 1)
