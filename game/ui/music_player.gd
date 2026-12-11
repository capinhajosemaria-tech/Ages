class_name MusicPlayer
extends AudioStreamPlayer
## zé's theme (Ages_01), looped: the title-screen music (zé, 2026-12-09). Autoloaded as Music, so it
## keeps playing from the main menu into the simulator. Mute is kept in user://settings.cfg.
## Battles (0.1.27, zé): his three combat tracks take turns, one per battle, never the same twice in
## a row; a change waits for the end of the bar (all at 125 bpm), so the music never cuts mid-bar.

const TRACK := "res://assets/audio/music/strata_theme.ogg"
const COMBAT := ["res://assets/audio/music/strata_theme.ogg", "res://assets/audio/music/combat_02.ogg",
	"res://assets/audio/music/combat_03.ogg"]
const BPM := 125.0

var current := ""
var _last_combat := -1
var _pending := ""
const SETTINGS := "user://settings.cfg"

var muted := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# No sound device in headless runs (tests, exports): don't hold the track open there.
	if DisplayServer.get_name() == "headless":
		return
	volume_db = -6.0
	if not _set_track(TRACK):
		return
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS) == OK:
		muted = bool(cfg.get_value("audio", "music_muted", false))
	stream_paused = false
	if not muted:
		play()


func _set_track(path: String) -> bool:
	var s := load(path) as AudioStreamOggVorbis
	if s == null:
		return false
	s.loop = true
	stream = s
	current = path
	return true


func play_theme() -> void:
	## The theme on the main menu (switching from a combat track at the end of its bar).
	if DisplayServer.get_name() == "headless":
		return
	if current != TRACK and playing:
		_switch(TRACK)
		return
	if current != TRACK:
		_set_track(TRACK)
	if stream != null and not muted and not playing:
		play()


func next_combat() -> void:
	## A new battle: the next combat track, picked at random but never the last one again.
	if DisplayServer.get_name() == "headless":
		return
	var i := randi() % COMBAT.size()
	if COMBAT.size() > 1:
		while i == _last_combat:
			i = randi() % COMBAT.size()
	_last_combat = i
	_switch(COMBAT[i])


func _switch(path: String) -> void:
	if muted or not playing:
		_set_track(path)
		if not muted:
			play()
		return
	# Wait for the end of the bar playing now, then start the new track from its beginning.
	_pending = path
	var bar := 4.0 * 60.0 / BPM
	var wait := bar - fmod(get_playback_position(), bar)
	await get_tree().create_timer(wait, true, false, true).timeout
	if _pending != path:
		return
	_pending = ""
	_set_track(path)
	if not muted:
		play()


func toggle() -> void:
	set_muted(not muted)


func set_muted(on: bool) -> void:
	muted = on
	if muted:
		stop()
	elif stream != null and not playing:
		play()
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS)
	cfg.set_value("audio", "music_muted", muted)
	cfg.save(SETTINGS)


func _exit_tree() -> void:
	stop()
	stream = null
