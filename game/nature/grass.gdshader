shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled;
// A tuft takes the colour of the ground it stands on, so it grows out of it, and is lighter at the tips.
#include "air.gdshaderinc"
uniform sampler2D ground_color : filter_linear, repeat_disable;
uniform float ground_size = 540.0;
uniform sampler2D worn : filter_linear, repeat_disable;
uniform float worn_size = 360.0;
uniform float reach = 120.0;

varying vec3 tone;
varying float tip;

float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	vec4 g = texture(ground_color, root.xz / ground_size + 0.5);
	vec2 k = texture(worn, root.xz / worn_size + 0.5).rg;
	float h = hash(floor(root.xz * 20.0));
	float away = distance(root, CAMERA_POSITION_WORLD);
	float grown = smoothstep(0.35, 0.8, g.a) * (1.0 - smoothstep(0.05, 0.3, max(k.r, k.g))) * (1.0 - smoothstep(reach * 0.65, reach, away + h * 14.0));
	tip = UV.y;
	tone = pow(g.rgb, vec3(2.2)) * mix(vec3(0.85, 0.9, 0.9), vec3(1.18, 1.1, 0.95), h);
	tone *= under_clouds(root.xz);
	grown *= known(root.xz);
	if (grown < 0.05) {
		VERTEX = vec3(0.0, -2.0, 0.0);
	} else {
		VERTEX *= vec3(1.0, grown, 1.0);
		float up = VERTEX.y * VERTEX.y;
		// Gusts run over the meadow as waves: the grass bends, and shows its paler side.
		float wave = textureLod(cloud_map, (root.xz - TIME * vec2(5.5, 2.6)) / 85.0, 2.0).r;
		float gust = 0.35 + 1.5 * smoothstep(0.42, 0.66, wave);
		tone *= 0.93 + 0.20 * smoothstep(0.42, 0.66, wave);
		VERTEX.xz += (vec2(0.7, 0.35) * gust + 0.25 * vec2(sin(TIME * 3.1 + h * 20.0), cos(TIME * 2.7 + h * 17.0))) * up * 0.42;
	}
	NORMAL = normalize(vec3(0.0, 1.0, 0.0) + NORMAL * 0.25);
}

void fragment() {
	float t = clamp(tip, 0.0, 1.0);
	ALBEDO = clamp(tone, 0.0, 1.0) * mix(0.62, 1.55, t * t * 0.6 + t * 0.4);
	ROUGHNESS = 1.0;
	BACKLIGHT = tone * 0.35;
	if (!FRONT_FACING) NORMAL = -NORMAL;
}
