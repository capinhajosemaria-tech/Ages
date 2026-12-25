shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled;
// A soldier: his own colours, his army's colour on cloth and shield, limbs moved by man.gdshaderinc.
#include "man.gdshaderinc"
#include "air.gdshaderinc"
uniform vec3 army = vec3(0.2, 0.4, 0.85);
varying vec3 tone;
varying float struck;
varying float dead;

float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }

void vertex() {
	// Each man a little fairer or darker than the next.
	float own = hash(vec2(float(INSTANCE_ID), 3.7));
	tone = mix(mix(vec3(0.72, 0.70, 0.68), vec3(1.16, 1.12, 1.06), own), army * mix(0.88, 1.08, own), UV.y);
	tone *= under_clouds(MODEL_MATRIX[3].xz);
	struck = smoothstep(0.55, 1.0, abs(struck_by(INSTANCE_CUSTOM)));
	dead = max(-INSTANCE_CUSTOM.z, 0.0);
	vec3 made = VERTEX, made_n = NORMAL;
	move_man(VERTEX, NORMAL, UV, INSTANCE_CUSTOM);
	drop_arms(VERTEX, NORMAL, made, made_n, UV, INSTANCE_CUSTOM);
}

void fragment() {
	vec4 made = clamp(COLOR, 0.0, 1.0);
	vec3 c = min(made.rgb * 1.6 * tone, vec3(1.0)) * mix(0.55, 1.0, made.a);
	c = mix(c, vec3(dot(c, vec3(0.3, 0.5, 0.2))) * vec3(0.62, 0.56, 0.5), dead * 0.75);
	ALBEDO = c;
	vec3 n = length(NORMAL) > 0.001 ? normalize(NORMAL) : VIEW;
	vec3 f = cross(dFdx(VERTEX), dFdy(VERTEX));
	f = length(f) > 1e-12 ? normalize(f) : n;
	if (dot(f, VIEW) < 0.0) f = -f;
	if (dot(n, f) < 0.0) n = -n;
	NORMAL = normalize(mix(n, f, 0.45) + VIEW * 0.01);
	ROUGHNESS = 0.95;
	RIM = 0.25;
	// In the dark he stays easy to see.
	EMISSION = c * (0.06 + 0.13 * lamp) + vec3(1.0, 0.7, 0.4) * 0.1 * struck;
}
