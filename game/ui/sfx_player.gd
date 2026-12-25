class_name SfxPlayer
extends Node
## Battle sound effects (made by the battle scene, one per battle). What plays is data (data/common/sfx.json):
## an event picks a kind at random, then a file of that kind, with a little random pitch. A kind is
## limited to max_at_once voices, so a big battle cannot pile them up. No sound in headless runs.

const DIR := "res://assets/audio/sfx/"
const POOL := 16

var _score: Dictionary = {}
var _files: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _playing: Dictionary = {}
var _silent := false


func _ready() -> void:
	_silent = DisplayServer.get_name() == "headless"
	_score = GameData.read_json(GameData.DATA_DIR + "/common/sfx.json")
	if _silent:
		return
	for i in POOL:
		var p := AudioStreamPlayer.new()
		p.bus = "Master"
		add_child(p)
		p.finished.connect(_on_finished.bind(p))
		_players.append(p)


## An event of the battle ("hit", "death", "block"): one sound of one of its kinds.
func play(event: String) -> void:
	if _silent or not _score.has("events"):
		return
	var kinds: Array = _score["events"].get(event, [])
	if kinds.is_empty():
		return
	var kind := String(kinds[randi() % kinds.size()])
	var k: Dictionary = _score["kinds"].get(kind, {})
	if k.is_empty() or int(_playing.get(kind, 0)) >= int(k.get("max_at_once", 4)):
		return
	var list: Array = _files_of(kind)
	if list.is_empty():
		return
	var free := _free_player()
	if free == null:
		return
	free.stream = list[randi() % list.size()]
	var pitch: Array = _score.get("pitch", [1.0, 1.0])
	free.pitch_scale = randf_range(float(pitch[0]), float(pitch[1]))
	free.volume_db = float(k.get("db", -12.0))
	free.set_meta("kind", kind)
	_playing[kind] = int(_playing.get(kind, 0)) + 1
	free.play()


func _files_of(kind: String) -> Array:
	if not _files.has(kind):
		var list: Array = []
		var folder := DIR + String(_score["kinds"][kind]["folder"]) + "/"
		for f: String in DirAccess.get_files_at(folder):
			if f.ends_with(".ogg.import") or not f.ends_with(".ogg"):
				continue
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
