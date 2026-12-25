shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
// A place lit on the ground: a gold ring with dashes that turn slowly and ripples that close in on the
// middle, and over it a column of light that fades upwards (COLOR.r = 1 on the column).
uniform vec3 gold : source_color = vec3(1.0, 0.72, 0.22);
uniform float seen = 1.0;
global uniform vec3 sky_low;

void fragment() {
	float breath = 0.5 - 0.5 * cos(TIME * 4.7);
	float a;
	if (COLOR.r > 0.5) {
		float up = UV.y;
		a = pow(1.0 - up, 2.2) * (0.26 + 0.10 * breath);
	} else {
		float r = UV.y;
		float dash = smoothstep(0.10, 0.16, abs(fract(UV.x * 18.0 + TIME * 0.12) - 0.5));
		float line = smoothstep(0.885, 0.91, r) * (1.0 - smoothstep(0.975, 0.995, r)) * mix(0.35, 1.0, dash);
		float thin = smoothstep(0.80, 0.815, r) * (1.0 - smoothstep(0.83, 0.845, r)) * 0.55;
		float roll = fract(r + TIME * 0.35);
		float ripple = smoothstep(0.86, 0.97, roll) * (1.0 - smoothstep(0.97, 1.0, roll)) * r * 0.35;
		a = max(max(line * (0.8 + 0.2 * breath), thin), ripple) + 0.13 * r * r;
	}
	ALBEDO = gold * (1.05 + 0.25 * breath);
	ALPHA = clamp(a, 0.0, 1.0) * seen;
}
