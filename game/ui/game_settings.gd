class_name GameSettings
extends RefCounted
## What the player chose on the Settings screen, kept in user://settings.cfg.

const FILE := "user://settings.cfg"

static var music_muted := false
static var music_volume := 0.8
## "low", "medium" or "high": how much is drawn (Graphics).
static var quality := "medium"
static var fullscreen := false
## Transitions, sliding panels and the living background of the menu (Motion).
static var motion := true
## Off: it is always afternoon, in the village and in battle.
static var day_cycle := true
## The advisor's cards, in the story's first battle and in a new village.
static var tips := true


static func load_saved(path := FILE) -> void:
	quality = Graphics.first_choice()
	var cfg := ConfigFile.new()
	if cfg.load(path) != OK:
		return
	music_muted = bool(cfg.get_value("audio", "music_muted", music_muted))
	music_volume = clampf(float(cfg.get_value("audio", "music_volume", music_volume)), 0.0, 1.0)
	motion = bool(cfg.get_value("graphics", "motion", motion))
	day_cycle = bool(cfg.get_value("graphics", "day_cycle", day_cycle))
	tips = bool(cfg.get_value("game", "tips", tips))
	var kept := String(cfg.get_value("graphics", "quality", ""))
	if kept in Graphics.LEVELS:
		quality = kept
	elif bool(cfg.get_value("graphics", "performance", false)):
		# The switch of the versions before 0.2.5.2.
		quality = "low"
	fullscreen = bool(cfg.get_value("graphics", "fullscreen", fullscreen))


static func save(path := FILE) -> void:
	if path == FILE and DisplayServer.get_name() == "headless":
		return
	var cfg := ConfigFile.new()
	cfg.set_value("audio", "music_muted", music_muted)
	cfg.set_value("audio", "music_volume", music_volume)
	cfg.set_value("graphics", "motion", motion)
	cfg.set_value("graphics", "day_cycle", day_cycle)
	cfg.set_value("game", "tips", tips)
	cfg.set_value("graphics", "quality", quality)
	cfg.set_value("graphics", "fullscreen", fullscreen)
	cfg.save(path)


static func apply_graphics(window: Window) -> void:
	Graphics.apply(window)
	if DisplayServer.get_name() == "headless":
		return
	window.mode = Window.MODE_FULLSCREEN if fullscreen else (Window.MODE_WINDOWED if window.mode == Window.MODE_FULLSCREEN else window.mode)
