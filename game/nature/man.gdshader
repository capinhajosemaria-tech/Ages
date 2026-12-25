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
	// His size is his own and never changes, so it tells one man from the next.
	float own = fract(length(MODEL_MATRIX[1].xyz) * 791.37), other = fract(own * 57.31), third = fract(own * 311.7);
	int kind = int(UV.y + 0.5);
	tone = mix(vec3(0.72, 0.70, 0.68), vec3(1.16, 1.12, 1.06), own);
	if (kind == 1) tone = army * mix(0.80, 1.12, other);
	else if (kind == 2) tone = other < 0.55 ? mix(vec3(1.08, 1.10, 1.12), vec3(0.92, 0.86, 0.80), other / 0.55) : mix(vec3(0.88, 0.80, 0.72), vec3(0.50, 0.40, 0.33), (other - 0.55) / 0.45);
	else if (kind == 3) {
		// Black, dark, chestnut, red, fair and grey; the model says only which lock is darker than the next.
		vec3 dyes[6] = { vec3(0.016, 0.014, 0.015), vec3(0.045, 0.024, 0.014), vec3(0.11, 0.05, 0.024), vec3(0.22, 0.065, 0.02), vec3(0.38, 0.23, 0.09), vec3(0.26, 0.25, 0.235) };
		COLOR.rgb = dyes[int(pow(third, 1.4) * 5.99)] / 1.6 * clamp(sqrt(dot(COLOR.rgb, vec3(0.5, 0.35, 0.15)) * 1.6 / 0.035), 0.65, 1.5);
		tone = vec3(1.0);
	}
	else if (kind == 4) tone = third < 0.35 ? vec3(0.62, 0.58, 0.55) : third < 0.6 ? vec3(0.85, 0.95, 1.10) : third < 0.8 ? vec3(1.2, 1.12, 1.0) : vec3(0.95, 0.75, 0.58);
	else if (kind == 5) {
		// Wool and hide dyed with what the land gives: ochre, madder, moss, undyed, walnut, woad.
		vec3 wool[6] = { vec3(1.05, 0.62, 0.20), vec3(0.72, 0.24, 0.15), vec3(0.42, 0.48, 0.20), vec3(1.15, 1.02, 0.78), vec3(0.48, 0.32, 0.20), vec3(0.32, 0.42, 0.52) };
		tone = wool[int(fract(own * 97.3) * 5.99)] * mix(0.85, 1.1, other);
	}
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
