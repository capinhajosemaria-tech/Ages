shader_type canvas_item;
// Seven layers of earth, one for each age, slide over the screen from both sides and off again.
// t: 0 nothing, 1 all covered, 2 gone again.

uniform float t : hint_range(0.0, 2.0) = 0.0;
uniform float aspect = 1.7778;

const vec3 EARTH[7] = {
	vec3(0.165, 0.110, 0.075), vec3(0.420, 0.225, 0.110), vec3(0.300, 0.215, 0.160), vec3(0.440, 0.165, 0.095),
	vec3(0.255, 0.165, 0.120), vec3(0.330, 0.120, 0.085), vec3(0.110, 0.080, 0.085)
};
const float WHEN[7] = { 0.30, 0.05, 0.62, 0.0, 0.45, 0.18, 0.55 };

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float seam(int i, float x) {
	float k = float(i);
	return k / 7.0 + 0.024 * sin(x * (2.3 + k * 0.5) + k * 2.3) + 0.022 * (noise(vec2(x * 7.0, k * 9.0)) - 0.5);
}
float ease(float v) { v = clamp(v, 0.0, 1.0); return v * v * (3.0 - 2.0 * v); }

void fragment() {
	vec2 uv = vec2(UV.x * aspect, UV.y);
	int band = 0;
	float under = 1.0;
	for (int i = 1; i < 7; i++) {
		float s = seam(i, uv.x);
		if (UV.y > s) { band = i; under = UV.y - s; }
	}
	float x = (band % 2 == 0) ? UV.x : 1.0 - UV.x;
	float torn = 0.035 * noise(vec2(UV.y * 40.0, float(band) * 7.0)) + 0.012 * noise(vec2(UV.y * 160.0, float(band)));
	float wait = WHEN[band] * 0.4;
	float a = ease((min(t, 1.0) - wait) / (1.0 - 0.25)) * 1.06;
	float b = ease((max(t - 1.0, 0.0) - wait * 0.6) / 0.75) * 1.06;
	float edge_in = a - (x + torn);
	float edge_out = (x + torn) - b;
	float on = step(0.0, edge_in) * (t > 1.0 ? step(0.0, edge_out) : 1.0);
	if (t <= 0.0 || t >= 2.0) { on = 0.0; }
	if (t == 1.0) { on = 1.0; }
	vec3 col = EARTH[band];
	// Lumps and grit in the soil, a band or two of its own shade, and buried stones.
	float k = float(band) * 17.0;
	col *= 0.72 + 0.56 * (0.55 * noise(uv * vec2(9.0, 26.0) + k) + 0.3 * noise(uv * vec2(34.0, 60.0) + k) + 0.15 * noise(uv * 190.0));
	col *= 1.0 - 0.18 * smoothstep(0.45, 0.6, noise(vec2(uv.x * 2.5 + k, UV.y * 34.0)));
	float stone = noise(uv * vec2(26.0, 40.0) + k * 1.7);
	col = mix(col, col * 1.3 + 0.03, smoothstep(0.80, 0.83, stone));
	col *= 1.0 - 0.45 * smoothstep(0.75, 0.80, stone) * (1.0 - smoothstep(0.80, 0.83, stone));
	col += vec3(0.20, 0.12, 0.06) * smoothstep(0.007, 0.002, under);
	col *= 0.55 + 0.45 * smoothstep(0.0, 0.0022, under);
	// The leading edge catches the light.
	float lip = (t < 1.0) ? smoothstep(0.012, 0.0, edge_in) : (t > 1.0 ? smoothstep(0.012, 0.0, edge_out) : 0.0);
	col += vec3(0.42, 0.24, 0.10) * lip;
	col *= 1.0 - 0.45 * pow(distance(UV, vec2(0.5)) * 1.25, 2.0);
	COLOR = vec4(col, on);
}
