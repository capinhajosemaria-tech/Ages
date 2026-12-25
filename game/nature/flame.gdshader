shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
// Tongues of fire made by Kit.flame: UV.y runs from the embers (0) to the tip (1), UV.x tells them apart.
varying float up;
varying float kind;

void vertex() {
	up = UV.y;
	kind = UV.x;
	float t = TIME * 5.0 + UV.x * 40.0 + MODEL_MATRIX[3].x * 3.0;
	float lick = 0.72 + 0.3 * sin(t * 1.3) + 0.14 * sin(t * 2.9 + 1.0);
	VERTEX.y += up * 0.22 * (lick - 0.8);
	VERTEX.xz += vec2(sin(t + up * 3.0), cos(t * 0.83 + up * 3.4)) * 0.055 * up * up + vec2(0.05, 0.02) * up * up;
}

void fragment() {
	vec3 heart = vec3(2.6, 1.75, 0.55), body = vec3(2.2, 0.72, 0.09), tip = vec3(1.25, 0.16, 0.02);
	float u = clamp(up + (kind - 0.5) * 0.25, 0.0, 1.0);
	ALBEDO = mix(mix(heart, body, smoothstep(0.1, 0.5, u)), tip, smoothstep(0.5, 1.0, u));
}
