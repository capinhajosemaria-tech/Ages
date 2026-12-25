shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled;
// A cloth in the wind. UV.x runs across it, UV.y from where it is held to its loose end. A pale sun and
// a border are painted on it; COLOR is the dye the model was made with, "dye" the colour of an army.
#include "air.gdshaderinc"
uniform vec3 dye = vec3(1.0);
uniform float reach = 0.15;    // metres the loose end swings

varying float fold;

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	float wave = textureLod(cloud_map, (root.xz - TIME * vec2(5.5, 2.6)) / 85.0, 2.0).r;
	float gust = 0.55 + 1.1 * smoothstep(0.42, 0.66, wave);
	float t = TIME * (2.2 + gust) + root.x * 0.7 + root.z * 0.4;
	float free = UV.y * (0.35 + 0.65 * UV.y);
	fold = sin(t - UV.y * 5.5 + UV.x * 1.7) + 0.45 * sin(t * 1.7 - UV.y * 9.0 - UV.x * 3.0);
	VERTEX += NORMAL * reach * free * (fold * 0.8 + gust * 0.7);
	COLOR.rgb *= under_clouds(root.xz);
}

void fragment() {
	vec4 made = clamp(COLOR, 0.0, 1.0);
	vec3 c = made.rgb * 1.6 * dye;
	float thread = textureLod(cloud_map, UV * vec2(3.0, 5.0), 0.0).r;
	c *= 0.80 + 0.35 * thread + 0.08 * fold;
	vec2 p = (UV - vec2(0.5, 0.40)) * vec2(1.0, 1.2);
	float d = length(p), a = atan(p.y, p.x);
	float sun = 1.0 - smoothstep(0.105, 0.12, d);
	sun = max(sun, smoothstep(0.15, 0.16, d) * (1.0 - smoothstep(0.17, 0.18, d)));
	sun = max(sun, step(0.62, cos(a * 10.0)) * smoothstep(0.195, 0.205, d) * (1.0 - smoothstep(0.26, 0.275, d)));
	float hem = step(0.80, UV.y) * step(UV.y, 0.845);
	c = mix(c, vec3(0.80, 0.70, 0.48) * (0.75 + 0.4 * thread), max(sun, hem) * 0.92);
	ALBEDO = clamp(c, 0.0, 1.0) * mix(0.6, 1.0, made.a);
	vec3 f = cross(dFdx(VERTEX), dFdy(VERTEX));
	f = length(f) > 1e-12 ? normalize(f) : VIEW;
	if (dot(f, VIEW) < 0.0) f = -f;
	NORMAL = f;
	BACKLIGHT = c * 0.35;
	ROUGHNESS = 0.95;
	EMISSION = c * 0.07 * lamp;
}
