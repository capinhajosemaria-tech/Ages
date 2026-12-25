shader_type spatial;
render_mode skip_vertex_transform, cull_disabled, shadows_disabled, diffuse_lambert_wrap, specular_disabled;
// Leaves that come loose from the trees that have turned, and sway down to the ground again and again.
#include "air.gdshaderinc"
varying vec3 tone;

float hash(float n) { return fract(sin(n * 78.233) * 43758.5453); }

void vertex() {
	float h = hash(float(INSTANCE_ID)), h2 = hash(float(INSTANCE_ID) + 400.0);
	float t = TIME * (0.09 + 0.05 * h) + h2 * 9.0;
	float fall = fract(t);
	vec3 at = MODEL_MATRIX[3].xyz;
	float top = length(MODEL_MATRIX[1].xyz);
	float swing = TIME * (1.3 + h) + h2 * 40.0;
	at += vec3(sin(swing) * 0.55 + fall * 2.2 + (h - 0.5) * 3.0, top * (1.0 - fall), cos(swing * 0.8) * 0.45 + fall * 0.9 + (h2 - 0.5) * 3.0);
	// Rocks as it falls, like a boat.
	float a = sin(swing) * 1.1, b = TIME * 0.7 + h * 6.28;
	vec3 x = vec3(cos(b) * cos(a), sin(a), sin(b) * cos(a)), z = vec3(-sin(b), 0.25 * cos(swing), cos(b));
	float big = 0.13 * (0.7 + 0.6 * h) * smoothstep(0.0, 0.06, fall) * smoothstep(1.0, 0.94, fall) * known(at.xz);
	VERTEX = (VIEW_MATRIX * vec4(at + (x * VERTEX.x + z * VERTEX.z) * big, 1.0)).xyz;
	NORMAL = normalize((VIEW_MATRIX * vec4(cross(z, x), 0.0)).xyz);
	tone = h2 < 0.4 ? vec3(0.72, 0.30, 0.05) : h2 < 0.75 ? vec3(0.80, 0.45, 0.08) : vec3(0.45, 0.12, 0.03);
}

void fragment() {
	ALBEDO = tone;
	BACKLIGHT = tone * 0.5;
	ROUGHNESS = 1.0;
}
