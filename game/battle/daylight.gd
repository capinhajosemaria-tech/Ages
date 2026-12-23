class_name Daylight
extends RefCounted
## The sky, the light and the way colours come out, the same in battle and in the village.


static func add_to(parent: Node3D) -> Dictionary:
	## Returns {"env", "sun"} for a scene that wants them a little different.
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.38, 0.55, 0.78)
	sky_mat.sky_horizon_color = Color(0.72, 0.78, 0.82)
	sky_mat.ground_horizon_color = Color(0.55, 0.58, 0.5)
	sky.sky_material = sky_mat
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.75
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	# Filmic with its white left at 1 burned the grass to mint green (0.1.28).
	env.tonemap_white = 5.0
	env.tonemap_exposure = 1.15
	var we := WorldEnvironment.new()
	we.environment = env
	parent.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.rotation_degrees = Vector3(-50, -35, 0)
	sun.light_energy = 1.55
	sun.light_color = Color(1.0, 0.96, 0.88)
	sun.shadow_enabled = true
	parent.add_child(sun)
	return {"env": env, "sun": sun}


static func golden(light: Dictionary) -> void:
	## The village's light: a lower, warmer sun, blue shade, deeper corners and fires that glow.
	var env: Environment = light["env"]
	var sun: DirectionalLight3D = light["sun"]
	sun.rotation_degrees = Vector3(-44, 32, 0)
	sun.light_color = Color(1.0, 0.91, 0.76)
	sun.light_energy = 1.75
	sun.light_angular_distance = 0.6
	sun.directional_shadow_blend_splits = true
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.62, 0.72, 0.86)
	env.ambient_light_energy = 0.72
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.08
	env.adjustment_contrast = 1.04
	env.glow_enabled = true
	env.glow_intensity = 0.5
	env.glow_bloom = 0.0
	env.glow_hdr_threshold = 1.3
	if not GameSettings.performance:
		env.ssao_enabled = true
		env.ssao_radius = 1.4
		env.ssao_intensity = 1.8
