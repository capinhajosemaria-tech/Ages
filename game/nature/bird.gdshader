shader_type spatial;
render_mode cull_disabled, shadows_disabled, specular_disabled;
// Birds and butterflies: each goes round a wandering ring and beats its wings, gliding now and then.
uniform float round_ = 30.0;
uniform float beat = 9.0;
uniform float pace = 0.16;

vec3 way(float t, float h) {
	return vec3(cos(t) + 0.45 * cos(t * 2.3 + h), 0.09 * sin(t * 1.7 + h), sin(t) + 0.45 * sin(t * 1.9 + h * 2.0)) * round_;
}

void vertex() {
	float h = fract(sin(float(INSTANCE_ID) * 12.9898) * 43758.5453) * 6.283;
	// A flock keeps together: only a little apart in time.
	float flock = round_ > 10.0 ? floor(float(INSTANCE_ID) / 7.0) * 2.1 + h * 0.02 : h;
	float t = TIME * pace + flock * 3.0;
	float phase = round_ > 10.0 ? flock : h;
	vec3 at = way(t, phase), to = normalize(way(t + 0.02, phase) - at);
	vec3 side = normalize(cross(to, vec3(0.0, 1.0, 0.0))), up = cross(side, to);
	float glide = smoothstep(-0.2, 0.5, sin(TIME * 0.7 + h));
	float lift = sin(TIME * beat + h * 5.0) * 0.8 * (round_ > 10.0 ? glide : 1.0) + 0.15;
	vec3 v = VERTEX;
	v.y += abs(v.x) * lift;
	v.x *= 1.0 - 0.25 * abs(lift);
	VERTEX = side * v.x + up * v.y - to * v.z + at;
	NORMAL = up;
}

void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 1.0;
}
