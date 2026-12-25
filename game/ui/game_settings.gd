class_name GameSettings
extends RefCounted
## What the player chose on the Settings screen, kept in user://settings.cfg.

const FILE := "user://settings.cfg"

static var music_muted := false
static var music_volume := 0.8
static var sfx_volume := 0.8
## "low", "medium" or "high": how much is drawn (Graphics).
static var quality := "medium"
static var fullscreen := false
## Transitions, sliding panels and the living background of the menu (Motion).
static var motion := true
## Off: it is always afternoon, in the village and in battle.
static var day_cycle := true
## The advisor's cards, in the story's first battle and in a new village.
static var tips := true
## The Shaman has taught the first steps of a village once: a new one begins without them.
static var village_known := false
## How large the interface is drawn, over everything (1 = as designed).
static var ui_size := 1.0
## Panning and turning the camera, in village and battle.
static var camera_speed := 1.0
## The village's camera moves when the mouse touches the edge of the window.
static var edge_scroll := true
static var show_fps := true

const UI_SIZES := [0.9, 1.0, 1.1, 1.2]


static func load_saved(path := FILE) -> void:
	quality = Graphics.first_choice()
	var cfg := ConfigFile.new()
	if cfg.load(path) != OK:
		return
	music_muted = bool(cfg.get_value("audio", "music_muted", music_muted))
	music_volume = clampf(float(cfg.get_value("audio", "music_volume", music_volume)), 0.0, 1.0)
	sfx_volume = clampf(float(cfg.get_value("audio", "sfx_volume", sfx_volume)), 0.0, 1.0)
	motion = bool(cfg.get_value("graphics", "motion", motion))
	day_cycle = bool(cfg.get_value("graphics", "day_cycle", day_cycle))
	tips = bool(cfg.get_value("game", "tips", tips))
	village_known = bool(cfg.get_value("game", "village_known", village_known))
	show_fps = bool(cfg.get_value("graphics", "show_fps", show_fps))
	camera_speed = clampf(float(cfg.get_value("game", "camera_speed", camera_speed)), 0.5, 2.0)
	edge_scroll = bool(cfg.get_value("game", "edge_scroll", edge_scroll))
	var kept_size := float(cfg.get_value("game", "ui_size", ui_size))
	for step: float in UI_SIZES:
		if is_equal_approx(step, kept_size):
			ui_size = step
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
	cfg.set_value("audio", "sfx_volume", sfx_volume)
	cfg.set_value("graphics", "motion", motion)
	cfg.set_value("graphics", "day_cycle", day_cycle)
	cfg.set_value("game", "tips", tips)
	cfg.set_value("game", "village_known", village_known)
	cfg.set_value("graphics", "quality", quality)
	cfg.set_value("graphics", "show_fps", show_fps)
	cfg.set_value("game", "camera_speed", camera_speed)
	cfg.set_value("game", "edge_scroll", edge_scroll)
	cfg.set_value("game", "ui_size", ui_size)
	cfg.set_value("graphics", "fullscreen", fullscreen)
	cfg.save(path)


static func apply_graphics(window: Window) -> void:
	Graphics.apply(window)
	window.content_scale_factor = ui_size
	if DisplayServer.get_name() == "headless":
		return
	window.mode = Window.MODE_FULLSCREEN if fullscreen else (Window.MODE_WINDOWED if window.mode == Window.MODE_FULLSCREEN else window.mode)
