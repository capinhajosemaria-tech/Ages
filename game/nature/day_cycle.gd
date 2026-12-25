class_name DayCycle
extends Node3D
## The hours of the day, the same in battle and in the village: where the sun or the moon stands, the
## colours of light, sky and mist, and when fires and windows light up. Only to look at: no rule reads it.

## hour: [light, its strength, shade, its strength, top of the sky, horizon, mist, exposure, saturation, lamp, stars]
const HOURS := [
	[0.0, Color(0.50, 0.68, 1.0), 0.66, Color(0.25, 0.38, 0.86), 0.56, Color(0.035, 0.06, 0.16), Color(0.10, 0.16, 0.29), Color(0.11, 0.17, 0.30), 1.2, 0.84, 1.0, 1.0],
	[4.6, Color(0.50, 0.68, 1.0), 0.55, Color(0.28, 0.40, 0.84), 0.56, Color(0.05, 0.08, 0.20), Color(0.18, 0.22, 0.36), Color(0.17, 0.21, 0.34), 1.2, 0.84, 1.0, 0.9],
	[5.6, Color(1.0, 0.62, 0.45), 0.0, Color(0.56, 0.54, 0.78), 0.66, Color(0.20, 0.27, 0.48), Color(0.86, 0.58, 0.50), Color(0.52, 0.46, 0.54), 1.18, 1.02, 0.85, 0.25],
	[6.6, Color(1.0, 0.72, 0.48), 1.50, Color(0.60, 0.62, 0.82), 0.55, Color(0.33, 0.46, 0.70), Color(0.98, 0.78, 0.60), Color(0.80, 0.70, 0.66), 1.14, 1.03, 0.3, 0.0],
	[8.5, Color(1.0, 0.87, 0.68), 2.34, Color(0.60, 0.70, 0.88), 0.55, Color(0.30, 0.50, 0.78), Color(0.78, 0.84, 0.86), Color(0.72, 0.79, 0.82), 1.12, 1.01, 0.0, 0.0],
	[12.5, Color(1.0, 0.94, 0.82), 2.40, Color(0.60, 0.72, 0.90), 0.55, Color(0.24, 0.47, 0.78), Color(0.70, 0.81, 0.88), Color(0.68, 0.77, 0.83), 1.1, 0.99, 0.0, 0.0],
	[16.5, Color(1.0, 0.87, 0.67), 2.52, Color(0.60, 0.69, 0.87), 0.54, Color(0.27, 0.47, 0.75), Color(0.82, 0.84, 0.82), Color(0.74, 0.78, 0.79), 1.12, 1.02, 0.0, 0.0],
	[18.6, Color(1.0, 0.75, 0.48), 2.34, Color(0.60, 0.61, 0.82), 0.50, Color(0.30, 0.41, 0.66), Color(1.0, 0.76, 0.50), Color(0.82, 0.71, 0.60), 1.14, 1.06, 0.25, 0.0],
	[19.8, Color(1.0, 0.58, 0.36), 1.02, Color(0.60, 0.55, 0.80), 0.66, Color(0.24, 0.27, 0.52), Color(1.0, 0.55, 0.36), Color(0.58, 0.49, 0.52), 1.18, 1.04, 0.75, 0.1],
	[20.6, Color(0.62, 0.70, 1.0), 0.0, Color(0.44, 0.48, 0.86), 0.76, Color(0.12, 0.16, 0.36), Color(0.56, 0.38, 0.46), Color(0.34, 0.32, 0.45), 1.2, 1.0, 0.95, 0.4],
	[21.8, Color(0.50, 0.68, 1.0), 0.62, Color(0.25, 0.38, 0.86), 0.57, Color(0.04, 0.07, 0.18), Color(0.13, 0.19, 0.33), Color(0.13, 0.19, 0.32), 1.2, 0.84, 1.0, 1.0],
	[24.0, Color(0.50, 0.68, 1.0), 0.66, Color(0.25, 0.38, 0.86), 0.56, Color(0.035, 0.06, 0.16), Color(0.10, 0.16, 0.29), Color(0.11, 0.17, 0.30), 1.2, 0.84, 1.0, 1.0],
]
const AFTERNOON := 16.5
const DAWN := 5.6
const DUSK := 20.6
## The sun never throws longer shadows than from this height (sine), or they would run off the map.
const LOWEST := 0.2

var env: Environment
var sun: DirectionalLight3D
var hour := -1.0
## The hour asked for, which is not the one shown while Day and night is off.
var asked := AFTERNOON
## How much brighter the night is than it looks best: a battle must be easy to read.
var night_help := 0.0
## 0 a fair day .. 1 pouring (Weather): the sun behind clouds, all colours greyer.
var overcast := 0.0
var _overcast := 0.0
## "battle" or "village": how far the shadows reach differs.
var _place := ""
var _sky: ShaderMaterial


func _init(place := "battle") -> void:
	name = "Day"
	_place = place
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	_sky = ShaderMaterial.new()
	_sky.shader = preload("res://nature/sky.gdshader")
	_sky.set_shader_parameter("noise", Painted.picture("noise.png"))
	var sky := Sky.new()
	sky.sky_material = _sky
	# Nothing reads its mirror image (the water works its own out from sky_low and sky_high): the smallest there is.
	sky.radiance_size = Sky.RADIANCE_SIZE_32
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	# Filmic with its white left at 1 burned the grass to mint green (0.1.28).
	env.tonemap_white = 5.0
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.05
	env.adjustment_color_correction = _print()
	env.glow_intensity = 0.55
	env.glow_bloom = 0.0
	env.glow_hdr_threshold = 1.25
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_sky_affect = 0.35
	# Warm towards the sun, cool away from it: distance is told by colour, not by grey haze.
	env.fog_sun_scatter = 0.28
	# Light that bounces from what is lit onto what is near it.
	env.ssil_radius = 4.0
	env.ssil_intensity = 0.8
	# Air that the sun, the moon and the fires can be seen in, with the shadows of the trees across it.
	env.volumetric_fog_length = 150.0
	env.volumetric_fog_detail_spread = 1.6
	env.volumetric_fog_anisotropy = 0.55
	env.volumetric_fog_ambient_inject = 0.12
	env.volumetric_fog_sky_affect = 0.0
	env.ssao_radius = 1.6
	env.ssao_intensity = 2.2
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)
	sun = DirectionalLight3D.new()
	sun.name = "Sun"
	sun.shadow_enabled = true
	sun.light_angular_distance = 0.6
	sun.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	add_child(sun)
	mist(90.0, 520.0)
	set_hour(AFTERNOON)


static func _print() -> GradientTexture1D:
	## The colours of the whole picture, as a painter mixes them: cool in the shade, warm in the light.
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.25, 0.7, 1.0])
	g.colors = PackedColorArray([Color(0.0, 0.004, 0.016), Color(0.232, 0.245, 0.262), Color(0.715, 0.70, 0.668), Color(1.0, 0.985, 0.94)])
	var t := GradientTexture1D.new()
	t.gradient = g
	return t


static func thickness(h: float) -> float:
	## How much of the light the air catches: most when the sun is low, little at noon.
	var low := 1.0 - smoothstep(0.1, 0.75, sun_at(h).y)
	return lerpf(0.0004, 0.0016, low) if is_day(h) else 0.0022


func _ready() -> void:
	Graphics.follow(self)


func apply_quality() -> void:
	env.ssao_enabled = Graphics.of("ssao")
	env.ssil_enabled = Graphics.of("bounce")
	env.volumetric_fog_enabled = Graphics.of("sun_rays")
	env.glow_enabled = Graphics.of("glow")
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if int(Graphics.of("shadow_splits")) == 4 else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_blend_splits = Graphics.of("shadow_blend")
	sun.directional_shadow_max_distance = float(Graphics.of("shadow_" + _place))
	set_hour(asked)


func mist(from: float, to: float) -> void:
	env.fog_depth_begin = from
	env.fog_depth_end = to


static func rules() -> Dictionary:
	return GameData.read_json("res://data/common/day.json")


static func village_hour(seconds: float, r: Dictionary) -> float:
	## The hour in a village that has lived so many seconds. r: rules()["village"]. Nights go by faster.
	var night := fposmod(float(r["night_to"]) - float(r["night_from"]), 24.0)
	var whole := float(r["minutes"]) * 60.0
	var dark := whole * float(r["night_share"])
	var by_day := (24.0 - night) / (whole - dark)
	var t := fposmod(seconds + fposmod(float(r["start"]) - float(r["night_to"]), 24.0) / by_day, whole)
	if t < whole - dark:
		return fposmod(float(r["night_to"]) + t * by_day, 24.0)
	return fposmod(float(r["night_from"]) + (t - whole + dark) * night / dark, 24.0)


static func look(h: float) -> Array:
	## The row of HOURS for any hour, blended from the two beside it.
	h = fposmod(h, 24.0)
	var i := 0
	while float(HOURS[i + 1][0]) <= h and i < HOURS.size() - 2:
		i += 1
	var a: Array = HOURS[i]
	var b: Array = HOURS[i + 1]
	var t := (h - float(a[0])) / (float(b[0]) - float(a[0]))
	var out: Array = [h]
	for k in range(1, a.size()):
		out.append(lerp(a[k], b[k], t))
	return out


static func is_day(h: float) -> bool:
	return h >= DAWN and h < DUSK


static func sun_at(h: float) -> Vector3:
	## Up in the east (+x), over the south (+z), down in the west; the moon goes the same way by night.
	var way := (h - DAWN) / (DUSK - DAWN) if is_day(h) else fposmod(h - DUSK, 24.0) / (24.0 - DUSK + DAWN)
	var a := way * PI
	return Vector3(cos(a), sin(a) * 0.95, 0.55 + 0.1 * sin(a)).normalized()


func set_hour(h: float) -> void:
	asked = h
	if not GameSettings.day_cycle:
		h = AFTERNOON
	if absf(h - hour) < 0.0005 and absf(overcast - _overcast) < 0.005:
		return
	hour = h
	_overcast = overcast
	var l := look(h)
	for k in [5, 6, 7]:
		var c: Color = l[k]
		var grey := c.get_luminance()
		l[k] = c.lerp(Color(grey * 0.80, grey * 0.86, grey * 0.94), 0.75 * overcast)
	var at := sun_at(h)
	var low := Vector3(at.x, maxf(at.y, LOWEST), at.z).normalized()
	sun.basis = Basis.looking_at(-low, Vector3.UP)
	sun.light_color = l[1]
	sun.light_energy = (1.0 - 0.72 * overcast) * float(l[2]) * (1.0 + night_help * float(l[10]))
	sun.visible = float(l[2]) > 0.01
	env.ambient_light_color = l[3]
	env.ambient_light_energy = (1.0 + 0.25 * overcast) * float(l[4]) * (1.0 + night_help * float(l[10]))
	env.fog_light_color = l[7]
	env.volumetric_fog_density = thickness(h)
	env.volumetric_fog_albedo = (l[7] as Color).lerp(Color.WHITE, 0.5)
	env.tonemap_exposure = l[8]
	env.adjustment_saturation = float(l[9]) - 0.10 * overcast
	var lamp: float = l[10]
	var stars: float = l[11]
	var day := is_day(h)
	var warm: Color = l[1]
	_sky.set_shader_parameter("cover", 0.5 + 0.7 * overcast)
	_sky.set_shader_parameter("top", l[5])
	_sky.set_shader_parameter("horizon", l[6])
	_sky.set_shader_parameter("cloud_lit", (l[6] as Color).lerp(Color.WHITE, 0.75 * (1.0 - lamp)).lerp(warm, 0.2 if day else 0.0))
	_sky.set_shader_parameter("cloud_dark", (l[6] as Color).lerp(l[5], 0.45))
	_sky.set_shader_parameter("sun_at", at if day else Vector3(0, -1, 0))
	_sky.set_shader_parameter("moon_at", Vector3(0, -1, 0) if day else at)
	_sky.set_shader_parameter("sun_color", warm)
	_sky.set_shader_parameter("stars", stars)
	RenderingServer.global_shader_parameter_set("lamp", lamp)
	Hearth.lamp = lamp
	var low_sky := (l[6] as Color).srgb_to_linear()
	var high_sky := (l[5] as Color).srgb_to_linear()
	RenderingServer.global_shader_parameter_set("sky_low", Vector3(low_sky.r, low_sky.g, low_sky.b))
	RenderingServer.global_shader_parameter_set("sky_high", Vector3(high_sky.r, high_sky.g, high_sky.b))
	RenderingServer.global_shader_parameter_set("cloud_shade", 0.34 * (1.0 - lamp) * (1.0 - overcast))
	# Smoke is not lit by lamps or sun: it takes the light of the hour as its colour.
	Hearth.smoke_material().albedo_color = (l[3] as Color).lerp(warm, 0.55) * lerpf(1.0, 0.4, lamp)
