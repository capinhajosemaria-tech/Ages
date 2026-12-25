shader_type spatial;
render_mode world_vertex_coords, cull_disabled, shadows_disabled, depth_draw_never, diffuse_lambert_wrap, specular_disabled;
// Puffs of a battle (BattlePuffs): dust, blows, sparks, clods and splashes. Each lives by the clock of
// the battle, so they stand still when it is paused. INSTANCE_CUSTOM: born at, kind, size, own.
#include "air.gdshaderinc"
uniform float clock = 0.0;
varying float age;
varying flat int kind;
varying float own;

const float LIFE[5] = { 1.5, 0.26, 0.32, 0.6, 0.75 };

void vertex() {
	kind = int(INSTANCE_CUSTOM.y + 0.5);
	own = INSTANCE_CUSTOM.w;
	age = (clock - INSTANCE_CUSTOM.x) / LIFE[kind];
	vec3 at = MODEL_MATRIX[3].xyz;
	vec2 side = (UV - 0.5) * 2.0;
	float size = INSTANCE_CUSTOM.z * (kind == 0 ? 0.35 + 1.1 * sqrt(max(age, 0.0)) : 0.45 + 0.8 * sqrt(max(age, 0.0)));
	if (kind == 0) at += vec3(0.55, 0.55, 0.25) * age;
	if (age < 0.0 || age >= 1.0) size = 0.0;
	VERTEX = at + (INV_VIEW_MATRIX[0].xyz * side.x - INV_VIEW_MATRIX[1].xyz * side.y) * size;
	NORMAL = vec3(0.0, 1.0, 0.0);
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float d = length(p), a = atan(p.y, p.x);
	float n = textureLod(cloud_map, UV * 0.33 + own * 7.0, 0.0).r;
	float left = 1.0 - age;
	if (kind == 0) {
		ALBEDO = mix(vec3(0.42, 0.33, 0.21), vec3(0.60, 0.51, 0.37), n);
		ALPHA = smoothstep(1.0, 0.25, d + (n - 0.5) * 1.2) * left * 0.42;
	} else if (kind == 3 || kind == 4) {
		// A crown of clods or drops thrown up from the middle.
		float drops = smoothstep(0.35, 0.8, sin(a * 7.0 + own * 40.0) * 0.5 + 0.5) * smoothstep(0.28, 0.0, abs(d - 0.25 - age * 0.6)) * step(p.y, 0.25);
		float cloud = smoothstep(0.8, 0.1, d + (n - 0.5)) * 0.55;
		ALBEDO = kind == 4 ? vec3(0.78, 0.86, 0.86) : mix(vec3(0.17, 0.115, 0.06), vec3(0.45, 0.36, 0.24), cloud);
		ALPHA = max(drops, cloud * 0.8) * left;
	} else {
		// A star of strokes: pale for a blow that lands, sparks for one that a shield stops.
		float rays = pow(abs(cos(a * (kind == 1 ? 2.5 : 3.5) + own * 20.0)), 6.0);
		float star = smoothstep(0.12, 0.0, d - (0.18 + 0.75 * rays * sqrt(age + 0.1))) * smoothstep(age * 0.9 - 0.15, age * 0.9, d);
		ALBEDO = kind == 1 ? vec3(0.95, 0.88, 0.72) : vec3(1.0, 0.62, 0.22);
		EMISSION = ALBEDO * (kind == 1 ? 0.35 : 1.3);
		ALPHA = star * left;
	}
	ALPHA *= smoothstep(1.0, 0.8, d);   // never up to the straight edge of the picture
	ROUGHNESS = 1.0;
}
