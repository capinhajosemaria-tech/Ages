// What the hour of the day tells every shader (set by DayCycle), the shadows of the clouds, and the mist
// over what the player has not seen yet (CityFog, handed over by CityGround).
global uniform float lamp;          // 0 by day .. 1 when fires and windows light the dark
global uniform float cloud_shade;   // how much a cloud takes from the sun
global uniform sampler2D cloud_map : repeat_enable, filter_linear_mipmap;

global uniform sampler2D seen_map : repeat_disable, filter_linear;
global uniform float seen_size;     // metres across; 0 where everything is known (battles)

const vec3 MIST = vec3(0.40, 0.45, 0.46);

vec3 mist_colour() { return MIST * (1.0 - 0.5 * lamp); }

float known(vec2 p) {
	// 0 in the unknown .. 1 where the player has been, with a torn edge that drifts a little.
	if (seen_size <= 0.0) return 1.0;
	vec2 torn = textureLod(cloud_map, p / 90.0 + TIME * 0.003, 3.0).rg - 0.5;
	return smoothstep(0.35, 0.95, textureLod(seen_map, (p + torn * 34.0) / seen_size + 0.5, 0.0).r);
}

float under_clouds(vec2 p) {
	// 1 in the sun, less where the shadow of a cloud drifts over the land.
	vec2 drift = TIME * vec2(1.5, 0.7);
	float n = textureLod(cloud_map, (p + drift) / 310.0, 2.0).r * 0.7 + textureLod(cloud_map, (p.yx + drift * 1.3) / 120.0, 2.0).g * 0.3;
	return 1.0 - cloud_shade * smoothstep(0.50, 0.60, n);
}
