class_name Graphics
extends RefCounted
## How much is drawn at each graphics quality (data/common/graphics.json, chosen on the Settings screen).
## Whatever a level changes can change in the middle of a game: a node that draws by it joins GROUP and has
## apply_quality(), which is called on every change.

const FILE := "res://data/common/graphics.json"
const GROUP := "graphics"
## Smoke and sparks, which have no script of their own.
const SMOKE := "smoke"
const LEVELS := ["low", "medium", "high"]
const MSAA := {0: Viewport.MSAA_DISABLED, 2: Viewport.MSAA_2X, 4: Viewport.MSAA_4X}
const ANISOTROPIC := {0: Viewport.ANISOTROPY_DISABLED, 2: Viewport.ANISOTROPY_2X, 4: Viewport.ANISOTROPY_4X}

static var _levels: Dictionary = {}


static func level(id: String) -> Dictionary:
	if _levels.is_empty():
		_levels = GameData.read_json(FILE)
	return _levels[id]


static func of(key: String) -> Variant:
	## A number of the quality now chosen.
	return level(GameSettings.quality)[key]


static func first_choice() -> String:
	## Before the player has chosen: light for graphics built into the processor, the middle for a card.
	return choice_for(RenderingServer.get_video_adapter_type())


static func choice_for(adapter: RenderingDevice.DeviceType) -> String:
	return "low" if adapter in [RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU, RenderingDevice.DEVICE_TYPE_CPU] else "medium"


static func follow(node: Node) -> void:
	## The node draws by the quality: now, and again whenever it changes.
	node.add_to_group(GROUP)
	node.call("apply_quality")


static func apply(window: Window) -> void:
	## The whole picture first, then every node that follows the quality.
	var q := level(GameSettings.quality)
	RenderingServer.global_shader_parameter_set("ground_detail", float(q["ground_detail"]))
	RenderingServer.directional_shadow_atlas_set_size(int(q["shadow_map"]), true)
	RenderingServer.directional_soft_shadow_filter_set_quality(int(q["shadow_soft"]) as RenderingServer.ShadowQuality)
	RenderingServer.environment_set_ssao_quality(int(q["ssao_quality"]) as RenderingServer.EnvironmentSSAOQuality, true, 0.5, 2, 50.0, 300.0)
	window.msaa_3d = MSAA[int(q["msaa"])]
	window.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if q["fxaa"] else Viewport.SCREEN_SPACE_AA_DISABLED
	window.anisotropic_filtering_level = ANISOTROPIC[int(q["anisotropic"])]
	# Only the land is drawn smaller; the interface over it stays sharp.
	window.scaling_3d_scale = float(q["render_scale"])
	window.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if float(q["render_scale"]) < 1.0 else Viewport.SCALING_3D_MODE_BILINEAR
	if window.is_inside_tree():
		window.get_tree().call_group(GROUP, "apply_quality")
		window.get_tree().set_group(SMOKE, "visibility_range_end", float(q["smoke_far"]))


static func thin(mm: MultiMesh, built: float) -> void:
	## Of the tufts made at the share built, shows as many as the quality wants (never more than there are).
	mm.visible_instance_count = int(mm.instance_count * minf(1.0, float(of("grass")) / built))


static func for_photo(window: Window) -> void:
	## The tools that photograph the game: at the full look, or at that of QUALITY=low|medium.
	var q := OS.get_environment("QUALITY")
	GameSettings.quality = q if q in LEVELS else "high"
	apply(window)
