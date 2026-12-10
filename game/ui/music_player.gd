class_name MusicPlayer
extends AudioStreamPlayer
## zé's theme (Ages_01), looped: the title-screen music (zé, 2026-12-09). Autoloaded as Music, so it
## keeps playing from the main menu into the simulator. Mute is kept in user://settings.cfg.

const TRACK := "res://assets/audio/music/strata_theme.ogg"
const SETTINGS := "user://settings.cfg"

var muted := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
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


func play_theme() -> void:
	## Start the theme unless it is muted or already playing.
	if stream != null and not muted and not playing:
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
