class_name MusicPlayer
extends AudioStreamPlayer
## zé's theme (Ages_01), looped. Mute is kept between sessions in user://settings.cfg.

const TRACK := "res://assets/audio/music/strata_theme.ogg"
const SETTINGS := "user://settings.cfg"

var muted := false


func _ready() -> void:
	# No sound device in headless runs (tests, exports): don't hold the track open there.
	if DisplayServer.get_name() == "headless":
		return
	var s := load(TRACK) as AudioStreamOggVorbis
	if s == null:
		return
	s.loop = true
	stream = s
	volume_db = -6.0
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS) == OK:
		muted = bool(cfg.get_value("audio", "music_muted", false))
	stream_paused = false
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
