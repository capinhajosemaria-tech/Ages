class_name SfxPlayer
extends Node
## Sound effects (autoload Sfx). The battle asks for an event ("hit", "block", "gate_hit"...) and a click
## on any button asks for "click". What plays is data (data/common/sfx.json): the event picks a kind, the
## kind picks a file at random, with a little random pitch, and a kind has a limit of voices at once.
## The Sound effects volume (settings) applies; the voices pause with the game and no sound runs headless.

const DIR := "res://assets/audio/sfx/"
const POOL := 16

var _score: Dictionary = {}
var _files: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _playing: Dictionary = {}
var _silent := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_silent = DisplayServer.get_name() == "headless"
	_score = GameData.read_json(GameData.DATA_DIR + "/common/sfx.json")
	if _silent:
		return
	for i in POOL:
		var p := AudioStreamPlayer.new()
		p.bus = "Master"
		p.process_mode = Node.PROCESS_MODE_PAUSABLE
		add_child(p)
		p.finished.connect(_on_finished.bind(p))
		_players.append(p)
	get_tree().node_added.connect(_on_node_added)


## An event of the game: one sound of one of its kinds.
func play(event: String) -> void:
	if _silent or GameSettings.sfx_volume <= 0.0 or not _score.has("events"):
		return
	var kinds: Array = _score["events"].get(event, [])
	if kinds.is_empty():
		return
	play_kind(String(kinds[randi() % kinds.size()]))


## One sound of a kind (steps ask for it directly). extra_db: a level change for this one sound.
func play_kind(kind: String, extra_db := 0.0) -> void:
	if _silent or GameSettings.sfx_volume <= 0.0 or not _score.has("kinds"):
		return
	var k: Dictionary = _score["kinds"].get(kind, {})
	if k.is_empty() or int(_playing.get(kind, 0)) >= int(k.get("max_at_once", 4)):
		return
	var list: Array = _files_of(kind)
	var free := _free_player()
	if list.is_empty() or free == null:
		return
	free.stream = list[randi() % list.size()]
	var pitch: Array = _score.get("pitch", [1.0, 1.0])
	free.pitch_scale = randf_range(float(pitch[0]), float(pitch[1]))
	free.volume_db = float(k.get("db", -12.0)) + extra_db + linear_to_db(maxf(0.0001, GameSettings.sfx_volume))
	free.set_meta("kind", kind)
	_playing[kind] = int(_playing.get(kind, 0)) + 1
	free.play()


func _on_node_added(n: Node) -> void:
	## Every button makes the same soft click when pressed (leather and cloth, not metal).
	if n is BaseButton and not n.pressed.is_connected(_click):
		n.pressed.connect(_click)


func _click() -> void:
	play("click")


func _files_of(kind: String) -> Array:
	if not _files.has(kind):
		var list: Array = []
		var folder := DIR + String(_score["kinds"][kind]["folder"]) + "/"
		for f: String in DirAccess.get_files_at(folder):
			if f.ends_with(".ogg"):
				var s := load(folder + f) as AudioStreamOggVorbis
				if s != null:
					list.append(s)
		_files[kind] = list
	return _files[kind]


func _free_player() -> AudioStreamPlayer:
	for p in _players:
		if not p.playing:
			return p
	return null


func _on_finished(p: AudioStreamPlayer) -> void:
	var kind := String(p.get_meta("kind", ""))
	if kind != "":
		_playing[kind] = maxi(0, int(_playing.get(kind, 1)) - 1)
