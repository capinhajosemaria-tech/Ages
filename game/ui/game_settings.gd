class_name GameSettings
extends RefCounted
## What the player chose on the Settings screen, kept in user://settings.cfg.

const FILE := "user://settings.cfg"

static var music_muted := false
static var music_volume := 0.8
## Performance graphics: smaller, harder shadows and no smoothing of edges, for a slow PC.
static var performance := false
static var fullscreen := false
## Transitions, sliding panels and the living background of the menu (Motion).
static var motion := true
## Off: it is always afternoon, in the village and in battle.
static var day_cycle := true


static func load_saved() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(FILE) != OK:
		return
	music_muted = bool(cfg.get_value("audio", "music_muted", music_muted))
	music_volume = clampf(float(cfg.get_value("audio", "music_volume", music_volume)), 0.0, 1.0)
	motion = bool(cfg.get_value("graphics", "motion", motion))
	day_cycle = bool(cfg.get_value("graphics", "day_cycle", day_cycle))
	performance = bool(cfg.get_value("graphics", "performance", performance))
	fullscreen = bool(cfg.get_value("graphics", "fullscreen", fullscreen))


static func save() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var cfg := ConfigFile.new()
	cfg.set_value("audio", "music_muted", music_muted)
	cfg.set_value("audio", "music_volume", music_volume)
	cfg.set_value("graphics", "motion", motion)
	cfg.set_value("graphics", "day_cycle", day_cycle)
	cfg.set_value("graphics", "performance", performance)
	cfg.set_value("graphics", "fullscreen", fullscreen)
	cfg.save(FILE)


static func apply_graphics(window: Window) -> void:
	if DisplayServer.get_name() == "headless":
		return
	RenderingServer.directional_shadow_atlas_set_size(4096 if performance else 8192, true)
	RenderingServer.directional_soft_shadow_filter_set_quality(
		RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW if performance else RenderingServer.SHADOW_QUALITY_SOFT_HIGH)
	window.msaa_3d = Viewport.MSAA_DISABLED if performance else Viewport.MSAA_4X
	window.mode = Window.MODE_FULLSCREEN if fullscreen else (Window.MODE_WINDOWED if window.mode == Window.MODE_FULLSCREEN else window.mode)
