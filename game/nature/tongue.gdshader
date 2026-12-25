shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
// One tongue of a big fire (Hearth.flames), painted on an upright card that faces the camera: broad and bright
// at its foot, thin and red at the tip, with an edge that licks upwards. INSTANCE_CUSTOM: y its age, z its own number.
varying flat float own;
varying flat float age;

float spot(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(spot(i), spot(i + vec2(1, 0)), f.x), mix(spot(i + vec2(0, 1)), spot(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	own = INSTANCE_CUSTOM.z;
	age = INSTANCE_CUSTOM.y;
	vec3 side = normalize(INV_VIEW_MATRIX[0].xyz);
	vec3 rise = normalize(vec3(0.0, 1.0, 0.0) + INV_VIEW_MATRIX[1].xyz * 0.35);
	float big = length(MODEL_MATRIX[1].xyz);
	mat4 stand = mat4(vec4(side * big, 0.0), vec4(rise * big, 0.0), vec4(normalize(cross(side, rise)), 0.0), MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = VIEW_MATRIX * stand;
}

void fragment() {
	float up = 1.0 - UV.y;
	float t = TIME * 1.9 + own * 37.0;
	float lick = noise(vec2(UV.x * 3.0 + own * 19.0, up * 3.2 - t)) - 0.5;
	float fine = noise(vec2(UV.x * 7.0 - own * 11.0, up * 6.5 - t * 1.7)) - 0.5;
	float x = (UV.x - 0.5) * 2.0 + (lick * 0.95 + fine * 0.35) * up * 1.1;
	// Wide a little over its foot, then drawn to a point.
	float wide = 0.62 * sqrt(clamp(up * 5.0, 0.0, 1.0)) * pow(1.0 - up, 0.75);
	float inside = wide - abs(x) + fine * 0.12;
	float edge = smoothstep(0.0, 0.10, inside);
	float heat = clamp(inside * 2.1 + (1.0 - up) * 0.42 - age * 0.35, 0.0, 1.0);
	vec3 col = mix(vec3(0.95, 0.10, 0.01), vec3(2.1, 0.62, 0.06), smoothstep(0.1, 0.5, heat));
	ALBEDO = mix(col, vec3(2.7, 1.9, 0.6), smoothstep(0.55, 0.95, heat));
	ALPHA = edge * COLOR.a;
}
